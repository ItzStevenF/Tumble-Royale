--[[
	Mushroom Grove (Freeze Tag)
	===========================
	The third Freeze Tag map (GameModes/Freeze.luau): a round forest
	clearing full of giant mushrooms. Snowdrift Yard is open and slippery,
	Hedge Hollow is corners; this one is about height and a tunnel. A
	hollow log runs through the middle (duck in one end, out the other),
	three stepped mushrooms let a Runner climb out of reach for a moment,
	and two puffball pads throw you up to spot who needs thawing. Mud
	slows down anyone, Froster or Runner, who cuts across it.

	Layout (relative to the map origin, the clearing's centre):
	  floor      mossy disc 74 across, top at y 0, inside a round wall 8
	             high (24 pieces at radius 36)
	  log        a hollow log along x from -11 to 11: two side walls 6.5
	             high at z +-3.5 and a roof, so the inside is 6 wide and
	             6.5 high
	  giants     three tall mushrooms at radius 22, angles 60, 180 and 300:
	             a stem 3 across and 8 high with a cap 10 across on top
	             (cover only; you can't reach the caps)
	  steps      three stepped mushrooms at radius 20, angles 0, 120 and
	             240: tiers 9, 6 and 3.5 across with tops at 1.5, 3 and 4.5
	             (each tier is one hop)
	  mud        two Sticky puddles 8 across (SpeedFactor 0.5) at (0, +-14)
	  puffballs  two bounce pads at radius 26, angles 90 and 270, power 55
	  spawns     a ring of 24, radius 31, facing in (everything above
	             keeps at least 3 studs clear of it)
	  pit        y -20 (Hazard), only reached if something goes wrong

	Bots wander the whole clearing (botArea) and keep moving; they read
	FreezeRole like players do (BotBrain._freeze). The log's walls can
	block a chasing bot for a moment, like the hedges in Hedge Hollow.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tags = require(ReplicatedStorage.Shared.Tags)

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local MOSS = Color3.fromRGB(95, 140, 70)
local WALL = Color3.fromRGB(85, 65, 45)
local BARK = Color3.fromRGB(110, 80, 50)
local STEM = Color3.fromRGB(235, 225, 200)
local CAP_RED = Color3.fromRGB(205, 60, 55)
local CAP_TAN = Color3.fromRGB(200, 150, 90)
local MUD = Color3.fromRGB(90, 65, 40)
local PIT = Color3.fromRGB(30, 35, 25)

local FLOOR = 74
local WALL_RADIUS = 36
local WALL_HEIGHT = 8
local SPAWN_RADIUS = 31
local LOG_HALF = 11
local GIANT_ANGLES = { 60, 180, 300 }
local STEP_ANGLES = { 0, 120, 240 }
local STEP_TIERS = { { diameter = 9, top = 1.5 }, { diameter = 6, top = 3 }, { diameter = 3.5, top = 4.5 } }
local TIER_HEIGHT = 1.5

local function polar(angleDeg: number, distance: number): (number, number)
	local a = math.rad(angleDeg)
	return math.cos(a) * distance, math.sin(a) * distance
end

local function build(model: Model, origin: Vector3)
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z)
	end

	local floor = Build.disc(model, "Floor", at(0, -1, 0), FLOOR, 2, MOSS)
	floor.Material = Enum.Material.Grass

	-- The ring of tree trunks round the clearing: 24 wall pieces.
	for i = 0, 23 do
		local angle = i * 15
		local x, z = polar(angle, WALL_RADIUS)
		local piece = Build.box(model, "Wall", at(x, WALL_HEIGHT / 2, z), Vector3.new(2, WALL_HEIGHT, 9.8), WALL)
		piece.CFrame = CFrame.new(piece.Position) * CFrame.Angles(0, -math.rad(angle), 0)
		piece.Material = Enum.Material.Wood
	end

	-- The hollow log through the middle: two sides and a roof.
	local logLength = LOG_HALF * 2
	for i, side in { 1, -1 } do
		local wall = Build.box(model, "LogSide" .. i, at(0, 3.25, side * 3.5), Vector3.new(logLength, 6.5, 1), BARK)
		wall.Material = Enum.Material.Wood
	end
	local roof = Build.box(model, "LogRoof", at(0, 7, 0), Vector3.new(logLength, 1, 8), BARK)
	roof.Material = Enum.Material.Wood

	-- Giant mushrooms: cover you can hide behind.
	for i, angle in GIANT_ANGLES do
		local x, z = polar(angle, 22)
		Build.disc(model, "GiantStem" .. i, at(x, 4, z), 3, 8, STEM)
		local cap = Build.disc(model, "GiantCap" .. i, at(x, 8.75, z), 10, 1.5, CAP_RED)
		cap.Material = Enum.Material.SmoothPlastic
	end

	-- Stepped mushrooms: three tiers, one hop each.
	for i, angle in STEP_ANGLES do
		local x, z = polar(angle, 20)
		for t, tier in STEP_TIERS do
			local disc = Build.disc(
				model,
				string.format("Step%d_%d", i, t),
				at(x, tier.top - TIER_HEIGHT / 2, z),
				tier.diameter,
				TIER_HEIGHT,
				if t % 2 == 1 then CAP_TAN else STEM
			)
			disc.Material = Enum.Material.SmoothPlastic
		end
	end

	-- Mud: sticky puddles flush with the floor.
	for i, z in { 14, -14 } do
		local puddle = Build.disc(model, "Mud" .. i, at(0, 0.05, z), 8, 0.1, MUD)
		puddle.Material = Enum.Material.Mud
		puddle:AddTag(Tags.Sticky)
		puddle:SetAttribute("SpeedFactor", 0.5)
	end

	-- Puffballs: bounce pads that throw you up for a look round.
	for i, angle in { 90, 270 } do
		local x, z = polar(angle, 26)
		local pad = Obstacles.bouncePad(model, at(x, 0.3, z), 4.5, 55)
		pad.Name = "Puffball" .. i
	end

	Build.spawnRing(model, origin, SPAWN_RADIUS, 24)
	Build.sign(model, "MUSHROOM GROVE", at(0, WALL_HEIGHT + 5, WALL_RADIUS), at(0, WALL_HEIGHT + 5, 0), Vector2.new(30, 6))

	Obstacles.hazardFloor(model, at(0, -20, 0), Vector2.new(160, 160), PIT)
end

return {
	id = "MushroomGrove",
	displayName = "Mushroom Grove",
	mode = "Freeze",
	description = "Freeze Tag in a mushroom forest! Duck through the log, climb the mushrooms, keep out of the mud.",
	rounds = true,
	final = false,
	minPlayers = 3,
	weight = 1,
	timeLimit = 80,
	-- Freeze Tag tuning (see GameModes/Freeze.luau).
	freezeShare = 0.2,
	freezeRange = 4,
	thawRange = 5,
	thawTime = 2.2,
	-- AI contestants: anywhere in the clearing, always on the move.
	botArea = { x = 0, z = 0, radius = 30, margin = 3 },
	botKeepMoving = true,
	build = build,
}
