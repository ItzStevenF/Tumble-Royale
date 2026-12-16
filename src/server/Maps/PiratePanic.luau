--[[
	Pirate Panic (race)
	===================
	Hop across sailing ships, dodge cannonballs on a rolling deck, then
	balance along the planks to the treasure island.

	Layout (relative to the map origin, players run toward +Z):
	  z -16..22    harbour dock (start)
	  Ship Hop     z 22..88: four little ships sailing side to side across
	               the course (rows at z 30, 46, 62, 78). Jump from deck to
	               deck as they line up; each has a mast in the middle
	  z  88..98    pier, checkpoint 1 at z 93
	  Cannon Deck  z 98..150: a big ship's deck that rolls slowly side to
	               side. Three cannons on its +X side fire cannonballs
	               across it; a cannon's mouth glows just before it fires
	  z 150..164   pier, checkpoint 2 at z 157
	  Plank Run    z 164..198: three rocking planks over the sea, with a
	               swinging anchor over the middle one
	  z 198..214   treasure island, finish line at z 206
	  Sea (Hazard) at y -12 under everything.

	Moving pieces use the standard tags: ships are `MovingPlatform` models
	(hull is the PrimaryPart, decoration welded to it), the big deck and
	the planks are `Tilter`, the anchor is a `Swinger` hammer, cannonballs
	are `Knockback` balls made by start().
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tags = require(ReplicatedStorage.Shared.Tags)

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local C = Build.Colors

local WOOD = Color3.fromRGB(150, 100, 60)
local WOOD_DARK = Color3.fromRGB(110, 70, 40)
local SAIL = Color3.fromRGB(245, 240, 225)
local SEA = Color3.fromRGB(40, 120, 200)
local SAND = Color3.fromRGB(240, 215, 150)
local IRON = Color3.fromRGB(55, 55, 65)
local FUSE = Color3.fromRGB(255, 150, 50)

-- Ship Hop rows: z, sailing period (s) and phase (0..1).
local SHIPS = {
	{ z = 30, period = 5.6, phase = 0 },
	{ z = 46, period = 4.8, phase = 0.35 },
	{ z = 62, period = 6.2, phase = 0.7 },
	{ z = 78, period = 5.2, phase = 0.15 },
}
local SHIP_LENGTH = 22 -- along X
local SHIP_BEAM = 12 -- along Z
local SAIL_TRAVEL = 28 -- the ship's centre swings +-14 around x = 0

-- Cannon Deck.
local DECK_Z = 124
local CANNON_ZS = { 110, 124, 138 }
local CANNON_X = 19
local BALL_DIAMETER = 3
local BALL_SPEED = 34
local FIRST_SHOT = 4
local SLOW_GAP = 3.2 -- seconds between shots per cannon at the start
local FAST_GAP = 1.8 -- ... after RAMP seconds
local RAMP = 60
local WARN = 0.8 -- the mouth glows this long before a shot
local MAX_BALLS = 12

local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = a
end

-- A little sailing ship. Deck top at y = center.Y. Returns the model.
local function ship(parent: Instance, center: Vector3, period: number, phase: number): Model
	local model = Instance.new("Model")
	model.Name = "Ship"
	local hull = Build.part(model, {
		Name = "Hull",
		Anchored = false,
		Size = Vector3.new(SHIP_LENGTH, 3, SHIP_BEAM),
		Position = center - Vector3.new(0, 1.5, 0),
		Color = WOOD,
		Material = Enum.Material.WoodPlanks,
	})
	-- Pointed bow and stern (lower, so they don't trip anyone).
	for _, side in { -1, 1 } do
		local tip = Build.part(model, {
			Name = "Bow",
			Anchored = false,
			Massless = true,
			Size = Vector3.new(4, 2.6, SHIP_BEAM * 0.7),
			CFrame = CFrame.new(center + Vector3.new(side * (SHIP_LENGTH / 2 + 1.6), -1.6, 0)) * CFrame.Angles(0, math.rad(45), 0),
			Color = WOOD_DARK,
			Material = Enum.Material.WoodPlanks,
		})
		weld(hull, tip)
	end
	-- Mast in the middle: something to run around, not through.
	local mast = Build.part(model, {
		Name = "Mast",
		Anchored = false,
		Massless = true,
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(14, 1.4, 1.4),
		CFrame = CFrame.new(center + Vector3.new(0, 7, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = WOOD_DARK,
		Material = Enum.Material.Wood,
	})
	weld(hull, mast)
	local sail = Build.part(model, {
		Name = "Sail",
		Anchored = false,
		Massless = true,
		Size = Vector3.new(12, 8, 0.3),
		Position = center + Vector3.new(0, 9, 0.9),
		Color = SAIL,
		Material = Enum.Material.Fabric,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
	weld(hull, sail)
	model.PrimaryPart = hull
	model:SetAttribute("Axis", "X")
	model:SetAttribute("Travel", SAIL_TRAVEL)
	model:SetAttribute("Period", period)
	model:SetAttribute("Phase", phase)
	model.Parent = parent
	model:AddTag(Tags.MovingPlatform)
	return model
end

-- A rocking platform whose top is at y = center.Y when level.
local function rocker(parent: Instance, name: string, center: Vector3, size: Vector3, amplitude: number, period: number, phase: number, color: Color3): BasePart
	return Build.part(parent, {
		Name = name,
		Anchored = false,
		Size = size,
		Position = center - Vector3.new(0, size.Y / 2, 0),
		Color = color,
		Material = Enum.Material.WoodPlanks,
		Tags = { Tags.Tilter },
		-- Axis Z: the hinge runs along the course, so it rolls side to side.
		Attributes = { Axis = "Z", Amplitude = amplitude, Period = period, Phase = phase },
	})
end

local function build(model: Model, origin: Vector3)
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z)
	end

	-- Harbour dock.
	Build.box(model, "Dock", at(0, -1, 3), Vector3.new(50, 2, 38), WOOD)
	Build.spawnGrid(model, at(0, 0, 0), Vector3.zAxis, 24, 5)
	Build.sign(model, "PIRATE PANIC", at(0, 14, 22), at(0, 14, -20), Vector2.new(32, 6))
	for _, x in { -20, 20 } do
		Build.box(model, "Bollard", at(x, 1, 20), Vector3.new(2, 2, 2), WOOD_DARK)
	end

	-- Ship Hop.
	for _, row in SHIPS do
		ship(model, at(0, 0, row.z), row.period, row.phase)
	end
	Build.box(model, "Pier1", at(0, -1, 93), Vector3.new(34, 2, 10), WOOD)
	Obstacles.checkpoint(model, at(0, 0, 93), 34, 1)

	-- Cannon Deck: one big rolling deck (48 long, 32 wide).
	rocker(model, "BigDeck", at(0, 0, DECK_Z), Vector3.new(32, 3, 48), 5, 6, 0, WOOD)
	for i, z in CANNON_ZS do
		-- Cannon on a platform off the +X side, aimed at -X.
		Build.box(model, "CannonStand", at(CANNON_X + 3, -1, z), Vector3.new(6, 6, 6), WOOD_DARK)
		Build.part(model, {
			Name = "Cannon" .. i,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(5, 3, 3),
			Position = at(CANNON_X + 3, 3.5, z),
			Color = IRON,
			Material = Enum.Material.Metal,
		})
		Build.part(model, {
			Name = "Mouth" .. i,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.3, 2.4, 2.4),
			Position = at(CANNON_X + 0.4, 3.5, z),
			Color = IRON,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
		})
	end
	Build.box(model, "Pier2", at(0, -1, 157), Vector3.new(34, 2, 14), WOOD)
	Obstacles.checkpoint(model, at(0, 0, 157), 34, 2)

	-- Plank Run: three rocking planks, an anchor swinging over the middle one.
	for i, x in { -9, 0, 9 } do
		local width = if x == 0 then 4 else 3
		rocker(model, "Plank" .. i, at(x, 0, 181), Vector3.new(width, 1.5, 34), 7, 3.4, i * 0.3, if x == 0 then WOOD else WOOD_DARK)
	end
	local anchor = Obstacles.hammer(model, at(0, 14, 181), 9, {
		amplitude = 60,
		period = 3,
		axis = "Z",
		headSize = Vector3.new(5, 3, 3),
		gantryWidth = 24,
		floorY = -12,
		color = IRON,
	})
	anchor.Name = "Anchor"

	-- Treasure island.
	Build.box(model, "Island", at(0, -1, 206), Vector3.new(50, 2, 16), SAND)
	Obstacles.finishArch(model, at(0, 0, 206), 40)

	Obstacles.hazardFloor(model, at(0, -12, 100), Vector2.new(150, 260), SEA)
end

--------------------------------------------------------------------------
-- Cannons (server)
--------------------------------------------------------------------------
local function start(loaded, _ctx)
	local origin: Vector3 = loaded.origin
	local folder = Instance.new("Folder")
	folder.Name = "Cannonballs"
	folder.Parent = loaded.model

	local mouths: { BasePart } = {}
	local nextShot: { number } = {}
	for i = 1, #CANNON_ZS do
		mouths[i] = loaded.model:FindFirstChild("Mouth" .. i)
		-- Stagger the three cannons so they don't all fire together.
		nextShot[i] = FIRST_SHOT + (i - 1) * 1.1
	end

	local elapsed = 0
	local alive: { { part: BasePart, born: number } } = {}

	local function fire(i: number)
		if #alive >= MAX_BALLS then
			return
		end
		local z = CANNON_ZS[i] + (math.random() - 0.5) * 6
		local ball = Build.part(folder, {
			Name = "Cannonball",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * BALL_DIAMETER,
			-- Fired from just above the deck edge, so a raised edge never blocks it.
			Position = origin + Vector3.new(CANNON_X - 2.5, BALL_DIAMETER / 2 + 1.8, z),
			Color = IRON,
			Material = Enum.Material.Metal,
			Anchored = false,
			CustomPhysicalProperties = PhysicalProperties.new(2, 0.3, 0.3),
			Tags = { Tags.Knockback },
			Attributes = { Force = 55, Up = 25 },
		})
		pcall(function()
			ball:SetNetworkOwner(nil)
		end)
		ball.AssemblyLinearVelocity = Vector3.new(-BALL_SPEED, 0, 0)
		table.insert(alive, { part = ball, born = elapsed })
	end

	return {
		update = function(dt: number)
			elapsed += dt
			for i = #alive, 1, -1 do
				local entry = alive[i]
				local part = entry.part
				local here = part.Position - origin
				if not part.Parent or here.X < -30 or here.Y < -10 or elapsed - entry.born > 6 then
					part:Destroy()
					table.remove(alive, i)
				end
			end
			local ramp = math.clamp(elapsed / RAMP, 0, 1)
			local gap = SLOW_GAP + (FAST_GAP - SLOW_GAP) * ramp
			for i, mouth in mouths do
				local due = nextShot[i]
				if mouth then
					local glowing = elapsed >= due - WARN
					mouth.Color = if glowing then FUSE else IRON
				end
				if elapsed >= due then
					fire(i)
					-- A little randomness so players can't count beats forever.
					nextShot[i] = elapsed + gap * (0.85 + math.random() * 0.3)
				end
			end
		end,
		cleanup = function()
			folder:Destroy()
		end,
	}
end

return {
	id = "PiratePanic",
	displayName = "Pirate Panic",
	mode = "Race",
	description = "Hop the sailing ships, dodge the cannonballs and cross the planks to the treasure!",
	rounds = true,
	final = false,
	minPlayers = 1,
	weight = 1,
	timeLimit = 140,
	-- AI contestants aim down the middle; at each gap they wait until they
	-- can see a deck to land on (patient ones, anyway), jump the rolling
	-- cannonballs, and pick a plank (the middle one is wider but has the
	-- anchor).
	botRoute = {
		{ x = 0, z = 18, spread = 24 },
		{ x = 0, z = 30, spread = 6 },
		{ x = 0, z = 46, spread = 6 },
		{ x = 0, z = 62, spread = 6 },
		{ x = 0, z = 78, spread = 6 },
		{ x = 0, z = 92, spread = 16 },
		{ x = 0, z = 124, spread = 16 },
		{ x = 0, z = 155, spread = 16 },
		{
			branch = {
				{ risk = 0.3, points = { { x = -9, z = 166, spread = 1 }, { x = -9, z = 196, spread = 1 } } },
				{ risk = 0.6, points = { { x = 0, z = 166, spread = 1.5 }, { x = 0, z = 196, spread = 1.5 } } },
				{ risk = 0.3, points = { { x = 9, z = 166, spread = 1 }, { x = 9, z = 196, spread = 1 } } },
			},
		},
		{ x = 0, z = 207, spread = 20 },
	},
	build = build,
	start = start,
}
