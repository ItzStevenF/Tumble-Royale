--[[
	Volcano Run (race, falls knock you out)
	=======================================
	A lava flow pours down the course behind you. Keep running: dodge the
	geysers, the falling rocks and the crumbling crust. Anyone the lava
	catches, or who falls, is out of the round.

	Layout (relative to the map origin, players run toward +Z):
	  z -16..18    start plaza
	  Ash Fields   z 18..82: a basalt floor with low rails and nine vents.
	               A vent glows, then erupts in a burst of fire that throws
	               you up and away
	  z  82..88    ledge
	  Rock Fall    z 88..150: a 20-wide rail-less bridge. Red circles show
	               where volcanic rocks are about to land
	  z 150..156   ledge
	  Crust        z 156..210: crust tiles that crack and drop a moment after
	               you step on them (they don't come back)
	  z 210..224   finish plaza, finish line at z 216
	  Lava (Hazard) at y -14 under everything.

	The lava flow is one Hazard part that start() stretches forward along
	the course (VolcanoLogic.front). start() also checks every contestant's
	position, so nobody behind the front survives a missed Touched event.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchState = require(ReplicatedStorage.Shared.MatchState)
local Tags = require(ReplicatedStorage.Shared.Tags)
local VolcanoLogic = require(ReplicatedStorage.Shared.VolcanoLogic)

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)
local CharacterService = require(script.Parent.Parent.Services.CharacterService)
local Contestants = require(script.Parent.Parent.Match.Contestants)

local BASALT = Color3.fromRGB(60, 55, 60)
local BASALT_ALT = Color3.fromRGB(80, 72, 75)
local CRUST = Color3.fromRGB(95, 70, 60)
local LAVA = Color3.fromRGB(255, 95, 30)
local EMBER = Color3.fromRGB(255, 170, 60)
local VENT_IDLE = Color3.fromRGB(120, 35, 25)
local WARNING = Color3.fromRGB(255, 60, 50)

-- The lava flow (see VolcanoLogic.front).
local FLOW = { delay = 12, startZ = -24, v0 = 3, v1 = 7, ramp = 50, maxZ = 206 }
local FLOW_TOP = 1.2 -- the flow's top surface, just over the floors (y 0)
local FLOW_WIDTH = 70

-- Ash Fields vents.
local VENT_XS = { -12, 0, 12 }
local VENT_ZS = { 30, 48, 66 }
local VENT_PERIOD = 5
local VENT_WARN = 1.2
local VENT_BURST = 1.1
local HIDDEN_Y = -40 -- where an idle fire column waits, out of sight

-- Rock Fall.
local ROCK_EVERY = 0.9 -- seconds between rocks
local ROCK_WARNING = 1.4 -- the red circle shows this long before impact
local ROCK_DROP = 0.6 -- a rock spawned 30 studs up lands about this much later
local ROCK_DIAMETER = 4

local function ghost(parent: Instance, props: { [string]: any }): BasePart
	props.CanCollide = false
	props.CanQuery = false
	props.CanTouch = false
	props.CastShadow = false
	return Build.part(parent, props)
end

local function build(model: Model, origin: Vector3)
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z)
	end

	Build.box(model, "StartPlaza", at(0, -1, 1), Vector3.new(50, 2, 34), BASALT_ALT)
	Build.spawnGrid(model, at(0, 0, 0), Vector3.zAxis, 24, 5)
	Build.sign(model, "VOLCANO RUN", at(0, 14, 20), at(0, 14, -20), Vector2.new(32, 6))

	-- Ash Fields.
	Build.box(model, "AshFloor", at(0, -1, 50), Vector3.new(40, 2, 64), BASALT)
	for _, side in { -1, 1 } do
		Build.box(model, "AshRail", at(side * 20.5, 1, 50), Vector3.new(1, 2, 64), BASALT_ALT)
	end
	local vents = Instance.new("Folder")
	vents.Name = "Vents"
	vents.Parent = model
	local index = 0
	for _, z in VENT_ZS do
		for _, x in VENT_XS do
			index += 1
			local vent = ghost(vents, {
				Name = "Vent" .. index,
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.1, 5, 5),
				CFrame = CFrame.new(at(x, 0.06, z)) * CFrame.Angles(0, 0, math.rad(90)),
				Color = VENT_IDLE,
				Material = Enum.Material.Neon,
			})
			vent:SetAttribute("Phase", (index * 0.37) % 1)
			-- The fire column: a Knockback part that waits underground.
			local column = Build.part(vents, {
				Name = "Fire" .. index,
				Size = Vector3.new(4.5, 16, 4.5),
				Position = at(x, HIDDEN_Y, z),
				Color = EMBER,
				Material = Enum.Material.Neon,
				Transparency = 0.25,
				CanCollide = false,
				CanTouch = false,
				CastShadow = false,
				Tags = { Tags.Knockback },
				Attributes = { Force = 18, Up = 75, HomeX = x, HomeZ = z },
			})
			column:SetAttribute("Vent", index)
		end
	end

	Build.box(model, "Ledge1", at(0, -1, 85), Vector3.new(30, 2, 6), BASALT_ALT)
	Build.box(model, "RockBridge", at(0, -1, 119), Vector3.new(20, 2, 62), BASALT)
	Build.box(model, "Ledge2", at(0, -1, 153), Vector3.new(30, 2, 6), BASALT_ALT)

	-- Crust: 4 x 6 tiles of 9 x 9.
	for row = 0, 5 do
		for col = 0, 3 do
			Build.part(model, {
				Name = "CrustTile",
				Size = Vector3.new(8.9, 1.5, 8.9),
				Position = at(-13.5 + col * 9, -0.75, 160.5 + row * 9),
				Color = if (row + col) % 2 == 0 then CRUST else BASALT_ALT,
				Material = Enum.Material.Basalt,
				Tags = { Tags.Crumble },
				Attributes = { Delay = 0.9, Respawn = 0 },
			})
		end
	end

	Build.box(model, "FinishPlaza", at(0, -1, 217), Vector3.new(50, 2, 14), Build.Colors.finish)
	Obstacles.finishArch(model, at(0, 0, 216), 40)

	-- The lava flow: starts as a thin strip behind the start plaza.
	Build.part(model, {
		Name = "LavaFlow",
		Size = Vector3.new(FLOW_WIDTH, 4, 2),
		Position = at(0, FLOW_TOP - 2, FLOW.startZ - 1),
		Color = LAVA,
		Material = Enum.Material.Neon,
		CanCollide = false,
		Tags = { Tags.Hazard },
	})

	Obstacles.hazardFloor(model, at(0, -14, 100), Vector2.new(150, 270), LAVA)
	-- The volcano itself, far behind the start (scenery).
	ghost(model, {
		Name = "Volcano",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(120, 120, 120),
		Position = at(0, -20, -110),
		Color = BASALT,
		Material = Enum.Material.Basalt,
	})
end

--------------------------------------------------------------------------
-- Lava, vents and rocks (server)
--------------------------------------------------------------------------
local function start(loaded, _ctx)
	local model: Model = loaded.model
	local origin: Vector3 = loaded.origin
	local flow = model:FindFirstChild("LavaFlow") :: BasePart
	local backZ = FLOW.startZ - 30 -- the flow's back edge stays well behind the start

	local ventFolder = model:FindFirstChild("Vents")
	local vents: { [number]: BasePart } = {}
	local fires: { [number]: BasePart } = {}
	if ventFolder then
		for _, part in ventFolder:GetChildren() do
			local n = tonumber(part.Name:match("%d+"))
			if n and part:IsA("BasePart") then
				if part.Name:match("^Vent") then
					vents[n] = part
				else
					fires[n] = part
				end
			end
		end
	end

	local rocks = Instance.new("Folder")
	rocks.Name = "Rocks"
	rocks.Parent = model
	-- Pending rocks: where, when the circle went up, whether the rock exists.
	local pending: { { spot: Vector3, at: number, marker: BasePart, rock: BasePart? } } = {}
	local nextRock = 3

	local rng = Random.new()
	local elapsed = 0
	return {
		update = function(dt: number)
			elapsed += dt

			-- Lava flow.
			local front = VolcanoLogic.front(elapsed, FLOW)
			local length = front - backZ
			flow.Size = Vector3.new(FLOW_WIDTH, 4, length)
			flow.Position = origin + Vector3.new(0, FLOW_TOP - 2, backZ + length / 2)
			for _, player in Contestants.all() do
				if MatchState.getStatus(player) == MatchState.Status.Contestant then
					local character = player.Character
					local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
					if root and root.Position.Z - origin.Z < front - 0.5 then
						CharacterService.reportFall(player, "Hazard")
					end
				end
			end

			-- Vents.
			for n, vent in vents do
				local state = VolcanoLogic.geyser(elapsed, VENT_PERIOD, vent:GetAttribute("Phase") or 0, VENT_WARN, VENT_BURST)
				vent.Color = if state == "idle" then VENT_IDLE elseif state == "warn" then WARNING else EMBER
				local fire = fires[n]
				if fire then
					local x = fire:GetAttribute("HomeX") or 0
					local z = fire:GetAttribute("HomeZ") or 0
					local y = if state == "erupt" then 8 else HIDDEN_Y
					local target = origin + Vector3.new(x, y, z)
					if (fire.Position - target).Magnitude > 0.1 then
						fire.Position = target
					end
				end
			end

			-- Rock Fall: put up a circle, drop the rock, clear up.
			if elapsed >= nextRock then
				nextRock = elapsed + ROCK_EVERY * (0.8 + rng:NextNumber() * 0.4)
				local spot = origin + Vector3.new(rng:NextNumber(-8, 8), 0, rng:NextNumber(92, 146))
				local marker = ghost(rocks, {
					Name = "RockShadow",
					Shape = Enum.PartType.Cylinder,
					Size = Vector3.new(0.1, ROCK_DIAMETER + 1, ROCK_DIAMETER + 1),
					CFrame = CFrame.new(spot + Vector3.new(0, 0.07, 0)) * CFrame.Angles(0, 0, math.rad(90)),
					Color = WARNING,
					Material = Enum.Material.Neon,
					Transparency = 0.3,
				})
				table.insert(pending, { spot = spot, at = elapsed, marker = marker, rock = nil })
			end
			for i = #pending, 1, -1 do
				local p = pending[i]
				local age = elapsed - p.at
				if not p.rock and age >= ROCK_WARNING - ROCK_DROP then
					local rock = Build.part(rocks, {
						Name = "VolcanicRock",
						Shape = Enum.PartType.Ball,
						Size = Vector3.one * ROCK_DIAMETER,
						Position = p.spot + Vector3.new(0, 30, 0),
						Color = BASALT,
						Material = Enum.Material.Basalt,
						Anchored = false,
						CustomPhysicalProperties = PhysicalProperties.new(2.5, 0.5, 0.1),
						Tags = { Tags.Knockback },
						Attributes = { Force = 50, Up = 30 },
					})
					pcall(function()
						rock:SetNetworkOwner(nil)
					end)
					rock.AssemblyLinearVelocity = Vector3.new(0, -20, 0)
					p.rock = rock
				end
				if age >= ROCK_WARNING + 0.2 and p.marker.Parent then
					p.marker:Destroy()
				end
				if age >= ROCK_WARNING + 2.5 then
					if p.rock then
						p.rock:Destroy()
					end
					table.remove(pending, i)
				end
			end
		end,
		cleanup = function()
			rocks:Destroy()
		end,
	}
end

return {
	id = "VolcanoRun",
	displayName = "Volcano Run",
	mode = "Race",
	fallEliminates = true,
	description = "The lava is coming! Outrun it past the geysers, falling rocks and crumbling crust.",
	rounds = true,
	final = false,
	minPlayers = 1,
	weight = 1,
	timeLimit = 100,
	-- AI contestants run straight for the finish. They don't read the vent
	-- glow or the rock circles (that's what catches the weaker ones), but
	-- good bots still sidestep a rock they see falling at them.
	botRoute = {
		{ x = 0, z = 16, spread = 30 },
		{ x = 0, z = 50, spread = 28 },
		{ x = 0, z = 85, spread = 16 },
		{ x = 0, z = 119, spread = 12 },
		{ x = 0, z = 153, spread = 16 },
		{ x = 0, z = 183, spread = 24 },
		{ x = 0, z = 217, spread = 20 },
	},
	build = build,
	start = start,
}
