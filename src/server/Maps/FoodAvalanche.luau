--[[
	Food Avalanche (race)
	=====================
	Run up a long hill while enormous food rolls down at you. Melons,
	oranges, meatballs, tomatoes and cheese wheels drop from the summit
	and roll down the slope; touching one knocks you flying (tag
	`Knockback`). Hide behind the crates, pick your moment, and reach the
	finish at the top. Food comes faster as the round goes on.

	Layout (relative to the map origin, players run toward +Z):
	  z -20..20   start plaza, top at y 0 (spawn grid for 24)
	  z  20..200  the hill: rises 30 studs, 40 wide, low side rails
	              crate rows at z 75 and z 145 to shelter behind
	              checkpoint 1 at z 110
	  z 200..240  summit, top at y 30; food drops at z 204
	              finish arch at z 226
	  Slime (Hazard) under everything: a fall sends you to your checkpoint.

	The food is spawned by this map's start() hook (see GameModes/init):
	each piece is an unanchored, server-owned ball or wheel that rolls
	under normal gravity and is removed once it reaches the bottom.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tags = require(ReplicatedStorage.Shared.Tags)

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local C = Build.Colors

local W = 40 -- hill width
local HILL_START, HILL_END = 20, 200
local RISE = 30
local DROP_Z = 204
local LANES = { -14, -5, 5, 14 }

-- Food spawning
local FIRST_DROP = 3 -- seconds after GO
local START_INTERVAL = 2.2 -- seconds between drops at the start
local MIN_INTERVAL = 0.8 -- fastest drop rate (reached after RAMP_TIME)
local RAMP_TIME = 70
local MAX_FOOD = 14 -- pieces rolling at once
local MAX_AGE = 25 -- seconds before a piece is removed anyway
local PUSH_SPEED = 18 -- initial downhill speed

type Food = { name: string, shape: Enum.PartType, size: Vector3, color: Color3, material: Enum.Material }

-- All original simple shapes. Cylinders roll on their round side.
local FOODS: { Food } = {
	{ name = "Melon", shape = Enum.PartType.Ball, size = Vector3.new(11, 11, 11), color = Color3.fromRGB(90, 170, 70), material = Enum.Material.SmoothPlastic },
	{ name = "Orange", shape = Enum.PartType.Ball, size = Vector3.new(8, 8, 8), color = Color3.fromRGB(255, 150, 40), material = Enum.Material.Pebble },
	{ name = "Meatball", shape = Enum.PartType.Ball, size = Vector3.new(9, 9, 9), color = Color3.fromRGB(140, 80, 55), material = Enum.Material.Slate },
	{ name = "Tomato", shape = Enum.PartType.Ball, size = Vector3.new(7, 7, 7), color = Color3.fromRGB(235, 60, 50), material = Enum.Material.SmoothPlastic },
	{ name = "CheeseWheel", shape = Enum.PartType.Cylinder, size = Vector3.new(4, 12, 12), color = Color3.fromRGB(255, 210, 80), material = Enum.Material.SmoothPlastic },
}

local function hillHeight(z: number): number
	return math.clamp((z - HILL_START) / (HILL_END - HILL_START), 0, 1) * RISE
end

local function build(model: Model, origin: Vector3)
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z)
	end

	-- Start plaza ---------------------------------------------------------------
	Build.box(model, "StartPlaza", at(0, -1, 0), Vector3.new(48, 2, 40), C.floorAlt)
	Build.spawnGrid(model, at(0, 0, 4), Vector3.zAxis, 24, 5)
	Build.sign(model, "FOOD AVALANCHE", at(0, 14, -18), at(0, 14, 40), Vector2.new(34, 7))

	-- The hill --------------------------------------------------------------------
	local run = HILL_END - HILL_START
	local length = math.sqrt(run * run + RISE * RISE)
	local angle = math.atan2(RISE, run)
	local mid = (HILL_START + HILL_END) / 2
	local tilt = CFrame.Angles(-angle, 0, 0)
	Build.part(model, {
		Name = "Hill",
		Size = Vector3.new(W, 2, length),
		CFrame = CFrame.new(at(0, RISE / 2 - 1, mid)) * tilt,
		Color = C.floor,
	})
	for _, side in { -1, 1 } do
		Build.part(model, {
			Name = "Rail",
			Size = Vector3.new(1.5, 4, length),
			CFrame = CFrame.new(at(side * (W / 2 + 0.75), RISE / 2 + 1, mid)) * tilt,
			Color = C.edge,
		})
	end

	-- Crate rows to shelter behind (staggered so there is always a path).
	for row, z in { 75, 145 } do
		local xs = if row == 1 then { -12, 4 } else { -4, 12 }
		for _, x in xs do
			Build.part(model, {
				Name = "Crate",
				Size = Vector3.new(7, 5, 4),
				CFrame = CFrame.new(at(x, hillHeight(z) + 2.5, z)) * tilt,
				Color = C.peach,
				Material = Enum.Material.WoodPlanks,
			})
		end
	end
	Obstacles.checkpoint(model, at(0, hillHeight(110), 110), W, 1)

	-- Summit --------------------------------------------------------------------------
	Build.box(model, "Summit", at(0, RISE - 1, 220), Vector3.new(W + 8, 2, 40), C.finish)
	Build.box(model, "Fridge", at(0, RISE + 9, 238), Vector3.new(26, 18, 4), C.white)
	Build.box(model, "FridgeHandle", at(9, RISE + 9, 235.8), Vector3.new(1, 8, 0.6), C.edge)
	Obstacles.finishArch(model, at(0, RISE, 226), W - 4)

	Obstacles.hazardFloor(model, at(0, -14, 110), Vector2.new(160, 320))
end

-- Called at GO: drops food at the top of the hill until the round ends.
local function start(loaded, _ctx)
	local origin = loaded.origin
	local folder = Instance.new("Folder")
	folder.Name = "Food"
	folder.Parent = loaded.model

	local elapsed = 0
	local nextDrop = FIRST_DROP
	local alive: { { part: BasePart, born: number } } = {}

	local function drop()
		local food = FOODS[math.random(#FOODS)]
		local lane = LANES[math.random(#LANES)] + (math.random() - 0.5) * 4
		local radius = math.max(food.size.Y, food.size.Z) / 2
		-- A cylinder's axis is its X, so an unrotated wheel rolls along Z.
		local cframe = CFrame.new(origin + Vector3.new(lane, RISE + radius + 1, DROP_Z))
		local part = Build.part(folder, {
			Name = food.name,
			Shape = food.shape,
			Size = food.size,
			CFrame = cframe,
			Color = food.color,
			Material = food.material,
			Anchored = false,
			CustomPhysicalProperties = PhysicalProperties.new(1.2, 0.4, 0.2),
			Tags = { Tags.Knockback },
			Attributes = { Force = 70, Up = 26 },
		})
		pcall(function()
			part:SetNetworkOwner(nil)
		end)
		part.AssemblyLinearVelocity = Vector3.new(0, 0, -PUSH_SPEED)
		table.insert(alive, { part = part, born = elapsed })
	end

	return {
		update = function(dt: number)
			elapsed += dt
			-- Clear food that reached the bottom, fell off, or is too old.
			for i = #alive, 1, -1 do
				local entry = alive[i]
				local part = entry.part
				local gone = not part.Parent
				if not gone then
					local here = part.Position - origin
					gone = here.Z < HILL_START - 5 or here.Y < -10 or elapsed - entry.born > MAX_AGE
				end
				if gone then
					part:Destroy()
					table.remove(alive, i)
				end
			end
			if elapsed >= nextDrop then
				if #alive < MAX_FOOD then
					drop()
				end
				local ramp = math.clamp(elapsed / RAMP_TIME, 0, 1)
				nextDrop = elapsed + START_INTERVAL + (MIN_INTERVAL - START_INTERVAL) * ramp
			end
		end,
		cleanup = function()
			folder:Destroy()
		end,
	}
end

return {
	id = "FoodAvalanche",
	displayName = "Food Avalanche",
	mode = "Race",
	description = "Giant food is rolling down the hill. Dodge it and climb to the top!",
	rounds = true,
	final = true,
	minPlayers = 1,
	weight = 1,
	timeLimit = 120,
	-- AI contestants: straight up the hill, sheltering lanes past the
	-- crate rows. Bots dodge moving Knockback parts with their reflexes.
	botRoute = {
		{ x = 0, z = 18, spread = 16 },
		{ x = 0, z = 68, spread = 14 },
		{ x = 12, z = 78, spread = 3 },
		{ x = 0, z = 110, spread = 14 },
		{ x = -12, z = 148, spread = 3 },
		{ x = 0, z = 180, spread = 14 },
		{ x = 0, z = 210, spread = 12 },
		{ x = 0, z = 230, spread = 10 },
	},
	build = build,
	start = start,
}
