--[[
	Bakery Bustle (Race)
	====================
	A race through a giant bakery, start to finish along +z.

	  1. Dough belt: a conveyor that runs backward, with three rolling
	     pins sliding across it. Keep running or it carries you back.
	  2. Cake stairs: three tiers, one hop each, under a baker's paddle
	     (sweeper) turning over the top tiers.
	  3. Oven wall: three doorways to pick from.
	  4. Cooling slide: a downhill conveyor that speeds you up.
	  5. Dessert table: donut bumpers, then the finish arch.

	Layout (relative to the map origin, the start plaza's centre):
	  plaza     z -20..20, 40 wide, top at y 0; spawn grid at z 2
	  belt      z 20..60, 30 wide, Conveyor Speed 6 toward -z; rolling pins
	            (no-collide Knockback) slide along x at z 30, 42 and 54
	  landing   z 60..64, checkpoint 1 at z 62
	  tiers     tops at 2 (z 64..74), 4 (z 74..84) and 6 (z 84..112)
	  paddle    sweeper 24 long at z 92, 1.6 above the top tier
	  oven      wall 7 high at z 105..107 with doorways 5 wide at x -10,
	            0 and 10; checkpoint 2 at z 110
	  slide     z 112..142, from y 6 down to 0, Conveyor Speed 10 downhill
	  table     z 142..172 with three donut bumpers; finish at z 168
	  floor     y -20 (Hazard): a fall respawns you at your checkpoint

	Bots follow `botRoute`: up the middle of the belt (they get knocked
	by the pins like anyone), up the tiers, through a doorway (the route
	point has a small spread so bots pick a spot in the middle doorway),
	down the slide and round the donuts.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tags = require(ReplicatedStorage.Shared.Tags)

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local TILE = Color3.fromRGB(240, 230, 215)
local BELT = Color3.fromRGB(70, 70, 80)
local PIN = Color3.fromRGB(205, 160, 110)
local CAKE = { Color3.fromRGB(250, 200, 215), Color3.fromRGB(255, 240, 200), Color3.fromRGB(200, 150, 110) }
local OVEN = Color3.fromRGB(90, 90, 100)
local GLOW = Color3.fromRGB(255, 140, 50)
local PADDLE = Color3.fromRGB(180, 130, 80)
local SLIDE = Color3.fromRGB(150, 205, 235)
local DONUT = Color3.fromRGB(240, 130, 170)
local PIT = Color3.fromRGB(60, 45, 40)

local W = 30
local TOP = 6 -- height of the top tier and oven deck

local function build(model: Model, origin: Vector3)
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z)
	end

	-- 1. Start plaza and the dough belt ---------------------------------------
	Build.box(model, "StartPlaza", at(0, -1, 0), Vector3.new(40, 2, 40), TILE)
	Build.spawnGrid(model, at(0, 0, 2), Vector3.zAxis, 24, 5)
	Build.sign(model, "BAKERY BUSTLE", at(0, 12, 22), at(0, 12, 0), Vector2.new(30, 7))

	Build.part(model, {
		Name = "DoughBelt",
		Size = Vector3.new(W, 2, 40),
		-- LookVector points back toward the start: the belt pushes you back.
		CFrame = CFrame.lookAlong(at(0, -1, 40), -Vector3.zAxis),
		Color = BELT,
		Material = Enum.Material.Fabric,
		Tags = { Tags.Conveyor },
		Attributes = { Speed = 6 },
	})
	for i, info in { { z = 30, period = 3.2, phase = 0 }, { z = 42, period = 2.8, phase = 0.4 }, { z = 54, period = 3.6, phase = 0.7 } } do
		local pin = Obstacles.movingWall(model, at(0, 1.4, info.z), Vector3.new(6, 2.5, 2.5), 22, info.period, info.phase)
		pin.Name = "RollingPin" .. i
		pin.Color = PIN
		pin.Material = Enum.Material.Wood
		pin.CanCollide = false -- knockback is an overlap check
		pin:AddTag(Tags.Knockback)
		pin:SetAttribute("Force", 45)
		pin:SetAttribute("Up", 18)
	end

	Build.box(model, "Landing", at(0, -1, 62), Vector3.new(W, 2, 4), TILE)
	Obstacles.checkpoint(model, at(0, 0, 62), W, 1)

	-- 2. Cake stairs and the baker's paddle ----------------------------------
	Build.box(model, "Tier1", at(0, 0, 69), Vector3.new(W, 4, 10), CAKE[1])
	Build.box(model, "Tier2", at(0, 1, 79), Vector3.new(W, 6, 10), CAKE[2])
	Build.box(model, "Tier3", at(0, 2, 98), Vector3.new(W, 8, 28), CAKE[3])
	local paddle = Obstacles.sweeper(model, at(0, TOP + 1.6, 92), 24, 0.9, PADDLE)
	paddle.Name = "BakersPaddle"

	-- 3. Oven wall with three doorways ----------------------------------------
	for i, span in { { -15, -12.5 }, { -7.5, -2.5 }, { 2.5, 7.5 }, { 12.5, 15 } } do
		local width = span[2] - span[1]
		local piece = Build.box(model, "Oven" .. i, at((span[1] + span[2]) / 2, TOP + 3.5, 106), Vector3.new(width, 7, 2), OVEN)
		piece.Material = Enum.Material.Metal
	end
	Build.box(model, "OvenTop", at(0, TOP + 7.5, 106), Vector3.new(W, 1, 2), OVEN)
	for i, x in { -10, 0, 10 } do
		local glow = Build.box(model, "OvenGlow" .. i, at(x, TOP + 6.6, 106), Vector3.new(5, 0.6, 2), GLOW)
		glow.Material = Enum.Material.Neon
		glow.CanCollide = false
	end
	Obstacles.checkpoint(model, at(0, TOP, 110), W, 2)

	-- 4. Cooling slide (downhill conveyor) ------------------------------------
	local rise, run = TOP, 30
	local angle = math.atan2(rise, run)
	Build.part(model, {
		Name = "CoolingSlide",
		Size = Vector3.new(W, 2, math.sqrt(rise * rise + run * run)),
		-- LookVector points downhill (+z and down): conveyors push along it.
		CFrame = CFrame.lookAlong(at(0, rise / 2 - 1, 127), Vector3.new(0, -math.sin(angle), math.cos(angle))),
		Color = SLIDE,
		Tags = { Tags.Conveyor },
		Attributes = { Speed = 10 },
	})

	-- 5. Dessert table and finish ---------------------------------------------
	Build.box(model, "DessertTable", at(0, -1, 157), Vector3.new(W, 2, 30), TILE)
	for i, pos in { Vector3.new(-8, 0, 150), Vector3.new(8, 0, 155), Vector3.new(0, 0, 161) } do
		local donut = Obstacles.bumper(model, at(pos.X, pos.Y, pos.Z), 5, 3, 50)
		donut.Name = "Donut" .. i
		donut.Color = DONUT
	end
	Obstacles.finishArch(model, at(0, 0, 168), W)

	Obstacles.hazardFloor(model, at(0, -20, 85), Vector2.new(120, 260), PIT)
end

return {
	id = "BakeryBustle",
	displayName = "Bakery Bustle",
	mode = "Race",
	description = "Race through a giant bakery! Beat the backward belt, climb the cake and dodge the paddle.",
	rounds = true,
	final = false,
	minPlayers = 1,
	weight = 1,
	timeLimit = 130,
	-- AI contestants: up the belt, up the tiers, through a doorway, down
	-- the slide and round the donuts.
	botRoute = {
		{ x = 0, z = 30, spread = 8 },
		{ x = 0, z = 52, spread = 8 },
		{ x = 0, z = 62, spread = 10 },
		{ x = 0, z = 69, spread = 8 },
		{ x = 0, z = 79, spread = 8 },
		{ x = 0, z = 98, spread = 6 },
		{ x = 0, z = 106, spread = 1.5 },
		{ x = 0, z = 110, spread = 8 },
		{ x = 0, z = 127, spread = 8 },
		{ x = 0, z = 145, spread = 6 },
		{ x = -3, z = 158, spread = 4 },
		{ x = 0, z = 170, spread = 12 },
	},
	build = build,
}
