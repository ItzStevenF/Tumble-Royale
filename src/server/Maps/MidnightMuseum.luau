--[[
	Midnight Museum (race)
	======================
	A race down a museum hall at night, watched by the Night Watchman, a
	big round robot standing behind the finish. Its eye is the light:

	  green   it's looking away: run
	  amber   it's about to look (0.9 s): stop!
	  red     it's looking: anyone still moving is caught and sent back
	          to their last checkpoint

	The rules (timings, how fast counts as moving) are in
	Shared/StatueLogic.luau and unit-tested. Lamps on the side walls show
	the same colour, so you can see it without looking up.

	It's a classic playground game ("freeze when it looks") in an original
	setting: the Watchman, the hall and the course are all new.

	Course (relative to the map origin; the course runs toward +Z), the
	hall is 40 wide (x -20..20) with walls 10 high:
	  z -10..10   start area (a 5 x 5 spawn grid, z 8 down to -8)
	  z 14..44    sculpture hall: three rows of plinths with statues to weave
	              round (rows at z 16, 28 and 40)
	  z 50        checkpoint 1
	  z 60..84    gallery: three display walls 7 high (too high to jump)
	              that leave a gap at alternate ends, so you zigzag
	  z 100       checkpoint 2
	  z 104..138  the restoration pit: three narrow planks over a drop, with
	              a cross plank at z 121. Stopping on a plank is the test.
	              Falling respawns you at checkpoint 2.
	  z 150       finish arch
	  z 160       the Night Watchman on its stage (scenery, out of reach)

	Bots follow `botRoute` and obey the eye (`botLight`, read in
	BotBrain._obeyLight) after their reaction time; weaker bots sometimes
	miss the amber and get caught, as players do.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchState = require(ReplicatedStorage.Shared.MatchState)
local StatueLogic = require(ReplicatedStorage.Shared.StatueLogic)

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)
local RespawnService = require(script.Parent.Parent.Services.RespawnService)

local Status = MatchState.Status

local FLOOR = Color3.fromRGB(150, 95, 70) -- polished wood
local WALL = Color3.fromRGB(70, 60, 90)
local PLINTH = Color3.fromRGB(225, 220, 210)
local STATUE = Color3.fromRGB(185, 185, 180)
local DISPLAY = Color3.fromRGB(110, 40, 55)
local FRAME = Color3.fromRGB(215, 175, 70)
local PLANK = Color3.fromRGB(170, 130, 80)
local ROBOT = Color3.fromRGB(95, 110, 135)
local PIT = Color3.fromRGB(25, 20, 35)

local LIGHT_COLORS = {
	go = Color3.fromRGB(70, 235, 110),
	warn = Color3.fromRGB(255, 185, 40),
	stop = Color3.fromRGB(255, 50, 50),
}

local HALF_WIDTH = 20
local WALL_HEIGHT = 10
local PIT_START, PIT_END = 104, 138
local PLINTH_ROWS = {
	{ z = 16, xs = { -12, 0, 12 } },
	{ z = 28, xs = { -6, 6 } },
	{ z = 40, xs = { -12, 0, 12 } },
}
-- Display walls: centre x and length (each leaves a 12-wide gap at one end).
local DISPLAYS = {
	{ z = 60, x = -6, length = 28 }, -- gap on the right (x 8..20)
	{ z = 72, x = 6, length = 28 }, -- gap on the left (x -20..-8)
	{ z = 84, x = -6, length = 28 },
}
local PLANKS = { -12, 0, 12 }

local function build(model: Model, origin: Vector3)
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z)
	end

	-- Floors either side of the pit.
	local floorA = Build.box(model, "Floor", at(0, -1, (-10 + PIT_START) / 2), Vector3.new(HALF_WIDTH * 2, 2, PIT_START + 10), FLOOR)
	floorA.Material = Enum.Material.WoodPlanks
	local floorB = Build.box(model, "Floor", at(0, -1, (PIT_END + 170) / 2), Vector3.new(HALF_WIDTH * 2, 2, 170 - PIT_END), FLOOR)
	floorB.Material = Enum.Material.WoodPlanks

	-- Walls round the whole hall.
	local length = 182
	local midZ = 80
	for _, side in { -1, 1 } do
		Build.box(model, "Wall", at(side * (HALF_WIDTH + 1), WALL_HEIGHT / 2 - 10, midZ), Vector3.new(2, WALL_HEIGHT + 20, length), WALL)
	end
	Build.box(model, "Wall", at(0, WALL_HEIGHT / 2, -11), Vector3.new(HALF_WIDTH * 2 + 4, WALL_HEIGHT, 2), WALL)
	Build.box(model, "Wall", at(0, WALL_HEIGHT + 4, 171), Vector3.new(HALF_WIDTH * 2 + 4, WALL_HEIGHT * 2 + 8, 2), WALL)

	-- Sculpture hall: plinths (solid) with statues on top (scenery).
	for r, row in PLINTH_ROWS do
		for i, x in row.xs do
			Build.box(model, "Plinth" .. r .. "_" .. i, at(x, 1.5, row.z), Vector3.new(4, 3, 4), PLINTH)
			local statue = Build.box(model, "Statue", at(x, 5, row.z), Vector3.new(1.6, 4, 1.2), STATUE)
			statue.CanCollide = false
			statue.Material = Enum.Material.Marble
			local head = Build.part(model, {
				Name = "StatueHead",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(1.6, 1.6, 1.6),
				Position = at(x, 7.8, row.z),
				Color = STATUE,
				CanCollide = false,
			})
			head.Material = Enum.Material.Marble
		end
	end
	Obstacles.checkpoint(model, at(0, 0, 50), HALF_WIDTH * 2 - 2, 1)

	-- Gallery: tall display walls with a gold frame on each face.
	for i, wall in DISPLAYS do
		Build.box(model, "Display" .. i, at(wall.x, 3.5, wall.z), Vector3.new(wall.length, 7, 1), DISPLAY)
		for _, face in { -1, 1 } do
			local frame = Build.box(model, "Painting", at(wall.x, 4, wall.z + face * 0.6), Vector3.new(8, 4, 0.2), FRAME)
			frame.CanCollide = false
		end
	end
	Obstacles.checkpoint(model, at(0, 0, 100), HALF_WIDTH * 2 - 2, 2)

	-- The restoration pit: planks over a drop.
	local plankLength = PIT_END - PIT_START
	for i, x in PLANKS do
		Build.box(model, "Plank" .. i, at(x, -0.5, (PIT_START + PIT_END) / 2), Vector3.new(3, 1, plankLength), PLANK)
	end
	Build.box(model, "CrossPlank", at(0, -0.5, 121), Vector3.new(27, 1, 3), PLANK)

	Obstacles.finishArch(model, at(0, 0, 150), HALF_WIDTH * 2 - 2)

	-- The Night Watchman: a round robot on a stage behind the finish. Its
	-- eye is the light everyone (bots included) goes by.
	Build.box(model, "Stage", at(0, 1.5, 164), Vector3.new(24, 3, 10), WALL)
	Build.disc(model, "WatchmanBody", at(0, 9, 164), 10, 12, ROBOT)
	local head = Build.part(model, {
		Name = "WatchmanHead",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(11, 11, 11),
		Position = at(0, 20, 164),
		Color = ROBOT,
	})
	head.Material = Enum.Material.Metal
	Build.part(model, {
		Name = "WatchLamp",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(5, 5, 5),
		Position = at(0, 20, 159),
		Color = LIGHT_COLORS.go,
		Material = Enum.Material.Neon,
		CanCollide = false,
		Attributes = { Light = "go" },
	})
	-- Wall lamps that repeat the eye's colour along the hall.
	for _, z in { 20, 50, 80, 110, 140 } do
		for _, side in { -1, 1 } do
			Build.part(model, {
				Name = "Lamp",
				Size = Vector3.new(0.6, 2, 4),
				Position = at(side * (HALF_WIDTH - 0.3), 8, z),
				Color = LIGHT_COLORS.go,
				Material = Enum.Material.Neon,
				CanCollide = false,
			})
		end
	end

	Build.spawnGrid(model, at(0, 0, 8), Vector3.zAxis, 24, 4)
	Build.sign(model, "FREEZE WHEN THE EYE IS RED", at(0, WALL_HEIGHT + 2, -11), at(0, WALL_HEIGHT + 2, 50), Vector2.new(36, 4))

	Obstacles.hazardFloor(model, at(0, -20, 80), Vector2.new(120, 240), PIT)
end

-- Run the Watchman's light, and send anyone moving in the red back.
local function start(loaded, ctx)
	local lamps: { BasePart } = {}
	local eye: BasePart? = nil
	for _, d in loaded.model:GetDescendants() do
		if d:IsA("BasePart") then
			if d.Name == "WatchLamp" then
				eye = d
				table.insert(lamps, d)
			elseif d.Name == "Lamp" then
				table.insert(lamps, d)
			end
		end
	end
	local rng = Random.new()
	local function rand(): number
		return rng:NextNumber()
	end
	local phase: StatueLogic.Phase = "go"
	local left = StatueLogic.firstGo(rand)
	local sinceStop = 0
	local immuneUntil: { [any]: number } = {}

	local function show(p: StatueLogic.Phase)
		if eye then
			eye:SetAttribute("Light", p)
		end
		for _, lamp in lamps do
			lamp.Color = LIGHT_COLORS[p]
		end
	end
	show(phase)

	return {
		update = function(dt: number)
			left -= dt
			if left <= 0 then
				phase, left = StatueLogic.nextPhase(phase, rand)
				sinceStop = 0
				show(phase)
			end
			if phase ~= "stop" then
				return
			end
			sinceStop += dt
			local now = ctx.now()
			for _, player in ctx.contestants do
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root and MatchState.getStatus(player) == Status.Contestant then
					local v = root.AssemblyLinearVelocity
					local speed = Vector3.new(v.X, 0, v.Z).Magnitude
					if StatueLogic.isCaught(speed, sinceStop, now < (immuneUntil[player] or 0)) then
						immuneUntil[player] = now + StatueLogic.IMMUNE
						local back = RespawnService.getCheckpoint(player)
						if back then
							RespawnService.teleport(player, back)
						end
					end
				end
			end
		end,
		cleanup = function()
			show("go")
		end,
	}
end

return {
	id = "MidnightMuseum",
	displayName = "Midnight Museum",
	mode = "Race",
	description = "Run while the Watchman looks away. When its eye turns red, freeze!",
	rounds = true,
	final = false,
	minPlayers = 1,
	weight = 1,
	timeLimit = 150,
	-- AI contestants: weave the plinths, zigzag the gallery, take the
	-- middle plank, and obey the eye.
	botLight = "WatchLamp",
	botRoute = {
		{ x = 6, z = 16, spread = 5 },
		{ x = 0, z = 28, spread = 5 },
		{ x = 6, z = 40, spread = 5 },
		{ x = 14, z = 57, spread = 6 },
		{ x = 14, z = 63, spread = 6 },
		{ x = -14, z = 69, spread = 6 },
		{ x = -14, z = 75, spread = 6 },
		{ x = 14, z = 81, spread = 6 },
		{ x = 14, z = 87, spread = 6 },
		{ x = 0, z = 102, spread = 2 },
		{ x = 0, z = 121, spread = 1 },
		{ x = 0, z = 138, spread = 2 },
		{ x = 0, z = 152, spread = 20 },
	},
	build = build,
	start = start,
}
