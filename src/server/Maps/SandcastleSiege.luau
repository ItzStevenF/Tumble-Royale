--[[
	Sandcastle Siege (Crown)
	========================
	The sixth Crown map (GameModes/Crown.luau): a giant sandcastle on a
	beach. The gold circle hops between the castle's keep, two of its
	towers and spots on the sand, while crabs scuttle along the beach.

	What makes it different from the other Crown maps: height and a moat.
	The keep and towers are the best seats, but you reach them by wading
	through a slow moat and climbing the castle, so the circle on the sand
	is often the quicker grab.

	Layout (relative to the map origin, the beach's centre):
	  beach    80 x 80, top at y 0, inside a dune wall 8 high
	  castle   base 24 x 24, top at y 3; keep 8 x 8 in the middle, top at
	           y 6; four towers 8 across at (+-8, +-8), top at y 7.5
	  moat     a ring 4 wide round the base (|x| or |z| 12..16), Sticky
	           (SpeedFactor 0.5), flush with the sand
	  crabs    four no-collide Knockback movers (Force 40, Up 16): two on
	           x = +-22 going along Z, two on z = +-22 going along X,
	           travel 24 each (they stay within 14 studs of the lane's
	           middle)
	  circle   radius 4. Spots: keep, NE tower, sand (-26, 20), SW tower,
	           sand (28, -18), and (0, -20) just past the moat, on the
	           south crab's lane (on purpose: grab points under fire)
	  spawns   a ring of 24, radius 34, facing in
	  sea      a Hazard floor at y -20, past the dunes

	Heights: ground to base is a 3-stud hop, base to keep 3 and base to a
	tower 4.5, all inside the 7.6 jump.

	Bots follow the gold circle (crown plan) and climb with normal jumps.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tags = require(ReplicatedStorage.Shared.Tags)

local Build = require(script.Parent.Parent.Util.Build)
local CrownZone = require(script.Parent.Parent.Util.CrownZone)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local SAND = Color3.fromRGB(235, 210, 150)
local DUNE = Color3.fromRGB(215, 185, 120)
local CASTLE = Color3.fromRGB(225, 195, 135)
local TOWER = Color3.fromRGB(205, 175, 115)
local MOAT = Color3.fromRGB(80, 170, 220)
local CRAB = Color3.fromRGB(230, 80, 60)
local FLAG = Color3.fromRGB(80, 200, 255)
local GOLD = Color3.fromRGB(255, 205, 60)
local SEA = Color3.fromRGB(40, 110, 170)

local HALF = 40
local RADIUS = 4

-- Crown spots as { x, y, z }, y = the ground's top there. The first is
-- where the circle starts.
local SPOTS = {
	{ 0, 6, 0 },
	{ 8, 7.5, 8 },
	{ -26, 0, 20 },
	{ -8, 7.5, -8 },
	{ 28, 0, -18 },
	{ 0, 0, -20 },
}

-- Crab lanes: { x or z offset, axis, period, phase }.
local CRABS = {
	{ pos = Vector3.new(22, 0, 0), axis = "Z", period = 5, phase = 0 },
	{ pos = Vector3.new(-22, 0, 0), axis = "Z", period = 6, phase = 0.5 },
	{ pos = Vector3.new(0, 0, 22), axis = "X", period = 5.5, phase = 0.25 },
	{ pos = Vector3.new(0, 0, -22), axis = "X", period = 4.5, phase = 0.75 },
}

local function build(model: Model, origin: Vector3)
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z)
	end

	local beach = Build.box(model, "Beach", at(0, -1, 0), Vector3.new(HALF * 2, 2, HALF * 2), SAND)
	beach.Material = Enum.Material.Sand
	for i, side in { 1, -1 } do
		local a = Build.box(model, "DuneX" .. i, at(0, 4, side * (HALF + 1)), Vector3.new(HALF * 2 + 4, 8, 2), DUNE)
		local b = Build.box(model, "DuneZ" .. i, at(side * (HALF + 1), 4, 0), Vector3.new(2, 8, HALF * 2), DUNE)
		a.Material = Enum.Material.Sand
		b.Material = Enum.Material.Sand
	end

	-- The moat: four strips round the castle base, flush with the sand.
	local moatStrips = {
		{ at(0, 0.05, 14), Vector3.new(32, 0.1, 4) },
		{ at(0, 0.05, -14), Vector3.new(32, 0.1, 4) },
		{ at(14, 0.05, 0), Vector3.new(4, 0.1, 24) },
		{ at(-14, 0.05, 0), Vector3.new(4, 0.1, 24) },
	}
	for i, strip in moatStrips do
		local water = Build.box(model, "Moat" .. i, strip[1], strip[2], MOAT)
		water.Material = Enum.Material.Glass
		water.Transparency = 0.3
		water:AddTag(Tags.Sticky)
		water:SetAttribute("SpeedFactor", 0.5)
	end

	-- The castle.
	local base = Build.box(model, "CastleBase", at(0, 1.5, 0), Vector3.new(24, 3, 24), CASTLE)
	base.Material = Enum.Material.Sand
	local keep = Build.box(model, "Keep", at(0, 4.5, 0), Vector3.new(8, 3, 8), CASTLE)
	keep.Material = Enum.Material.Sand
	for i, corner in { { 8, 8 }, { -8, 8 }, { 8, -8 }, { -8, -8 } } do
		local tower = Build.disc(model, "Tower" .. i, at(corner[1], 3 + 2.25, corner[2]), 8, 4.5, TOWER)
		tower.Material = Enum.Material.Sand
		-- A little flag on the outer edge (scenery, no collision).
		local fx, fz = corner[1] * 1.4, corner[2] * 1.4
		local pole = Build.box(model, "FlagPole" .. i, at(fx, 9.5, fz), Vector3.new(0.3, 4, 0.3), Color3.fromRGB(240, 240, 240))
		pole.CanCollide = false
		local flag = Build.box(model, "Flag" .. i, at(fx + 0.9, 10.8, fz), Vector3.new(1.6, 1, 0.1), FLAG)
		flag.CanCollide = false
	end

	-- Crabs: no-collide movers that knock you back (no jamming).
	for i, crab in CRABS do
		local mover = Obstacles.movingWall(model, at(crab.pos.X, 1, crab.pos.Z), Vector3.new(4, 2, 3), 24, crab.period, crab.phase)
		mover.Name = "Crab" .. i
		mover.Color = CRAB
		mover.CanCollide = false
		mover:SetAttribute("Axis", crab.axis)
		mover:AddTag(Tags.Knockback)
		mover:SetAttribute("Force", 40)
		mover:SetAttribute("Up", 16)
	end

	local first = SPOTS[1]
	CrownZone.build(model, origin + Vector3.new(first[1], first[2], first[3]), RADIUS, GOLD)

	Build.spawnRing(model, origin, 34, 24)
	Build.sign(model, "SANDCASTLE SIEGE", at(0, 12, HALF + 2), at(0, 12, 0), Vector2.new(28, 6))

	Obstacles.hazardFloor(model, at(0, -20, 0), Vector2.new(200, 200), SEA)
end

return {
	id = "SandcastleSiege",
	displayName = "Sandcastle Siege",
	mode = "Crown",
	description = "Hold the gold circle on a giant sandcastle! Wade the moat, climb the towers and dodge the crabs.",
	rounds = true,
	final = false,
	minPlayers = 2,
	weight = 0.9,
	timeLimit = 120,
	crownSpots = SPOTS,
	crownRadius = RADIUS,
	crownMoveEvery = 12,
	crownGoal = 15,
	-- AI contestants follow the gold circle (crown plan) and climb the
	-- castle with their usual jumps.
	botArea = { x = 0, z = 0, radius = 30, margin = 3 },
	build = build,
}
