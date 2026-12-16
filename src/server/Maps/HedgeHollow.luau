--[[
	Hedge Hollow (Freeze Tag)
	=========================
	The second Freeze Tag map (GameModes/Freeze.luau): a walled garden
	with tall hedges you can't see or jump over. Where Snowdrift Yard is
	open and slippery, this one is about corners: duck behind a hedge,
	double back, and listen for the Frosters. Four garden sprinklers in
	the corners throw you up high, to escape over a hedge or to spot who
	needs thawing.

	Layout (relative to the map origin, the lawn's centre):
	  lawn      76 x 76 (x and z -38..38), top at y 0, with a wall 8 high
	            all round
	  fountain  in the middle: a round basin 12 across and 1.5 high (hop
	            up) with a column in the centre
	  hedges    6 high, 3 thick, so you can't jump them. An inner ring of
	            four 16-long hedges at distance 18 from the centre, four
	            short 8-long hedges between the fountain and that ring, and
	            two corner hedges in each corner. Every hedge keeps clear
	            of the spawn ring (radius 31, plus 3 either side), so the
	            ring doubles as an open running track round the garden.
	  sprinklers four bounce pads at (+-29, +-29), power 65 (about 10 studs up)
	  spawns    a ring of 24, radius 31, facing in
	  pit       y -20 (Hazard), only reached if something goes wrong

	Bots wander the whole garden (botArea) and keep moving. They see
	roles the way players do (BotBrain._freeze); hedges can block a chasing
	bot for a moment, but a wander target lasts only a second or two and a
	blocked bot hops and tries another line, as on the other maps.
]]

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local LAWN = Color3.fromRGB(110, 175, 85)
local HEDGE = Color3.fromRGB(45, 110, 55)
local WALL = Color3.fromRGB(175, 150, 120)
local STONE = Color3.fromRGB(200, 200, 195)
local WATER = Color3.fromRGB(90, 170, 230)
local PIT = Color3.fromRGB(35, 45, 35)

local HALF = 38
local WALL_HEIGHT = 8
local HEDGE_HEIGHT = 6
local HEDGE_THICK = 3
local SPAWN_RADIUS = 31

-- Hedges: centre x, centre z, length, and which way they run ("x" or "z").
local HEDGES = {
	-- inner ring
	{ 0, 18, 16, "x" },
	{ 0, -18, 16, "x" },
	{ 18, 0, 16, "z" },
	{ -18, 0, 16, "z" },
	-- short hedges between the fountain and the ring
	{ 10, 9, 8, "x" },
	{ -10, -9, 8, "x" },
	{ 9, -10, 8, "z" },
	{ -9, 10, 8, "z" },
}
-- Each corner gets two hedges, one along x and one along z.
for _, sx in { -1, 1 } do
	for _, sz in { -1, 1 } do
		table.insert(HEDGES, { sx * 34, sz * 24, 8, "z" })
		table.insert(HEDGES, { sx * 24, sz * 34, 8, "x" })
	end
end
local SPRINKLERS = { { -29, -29 }, { 29, -29 }, { -29, 29 }, { 29, 29 } }

local function build(model: Model, origin: Vector3)
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z)
	end

	local lawn = Build.box(model, "Lawn", at(0, -1, 0), Vector3.new(HALF * 2, 2, HALF * 2), LAWN)
	lawn.Material = Enum.Material.Grass

	for _, side in { -1, 1 } do
		Build.box(model, "Wall", at(0, WALL_HEIGHT / 2, side * (HALF + 1)), Vector3.new(HALF * 2 + 4, WALL_HEIGHT, 2), WALL)
		Build.box(model, "Wall", at(side * (HALF + 1), WALL_HEIGHT / 2, 0), Vector3.new(2, WALL_HEIGHT, HALF * 2), WALL)
	end

	-- The fountain: a basin you can hop onto, a pool and a column.
	Build.disc(model, "Basin", at(0, 0.75, 0), 12, 1.5, STONE)
	local pool = Build.disc(model, "Pool", at(0, 1.55, 0), 10, 0.1, WATER)
	pool.CanCollide = false
	pool.Material = Enum.Material.Glass
	pool.Transparency = 0.3
	Build.disc(model, "Column", at(0, 3.5, 0), 2.5, 4, STONE)

	for i, hedge in HEDGES do
		local x, z, length, along = hedge[1], hedge[2], hedge[3], hedge[4]
		local size = if along == "x"
			then Vector3.new(length, HEDGE_HEIGHT, HEDGE_THICK)
			else Vector3.new(HEDGE_THICK, HEDGE_HEIGHT, length)
		local part = Build.box(model, "Hedge" .. i, at(x, HEDGE_HEIGHT / 2, z), size, HEDGE)
		part.Material = Enum.Material.Grass
	end

	for i, spot in SPRINKLERS do
		local pad = Obstacles.bouncePad(model, at(spot[1], 0.3, spot[2]), 5, 65)
		pad.Name = "Sprinkler" .. i
	end

	Build.spawnRing(model, origin, SPAWN_RADIUS, 24)
	Build.sign(model, "HEDGE HOLLOW", at(0, WALL_HEIGHT + 4, HALF + 1), at(0, WALL_HEIGHT + 4, 0), Vector2.new(30, 6))

	Obstacles.hazardFloor(model, at(0, -20, 0), Vector2.new(160, 160), PIT)
end

return {
	id = "HedgeHollow",
	displayName = "Hedge Hollow",
	mode = "Freeze",
	description = "Freeze Tag in a hedge garden! Duck round corners; sprinklers throw you over the hedges.",
	rounds = true,
	final = false,
	minPlayers = 3,
	weight = 1,
	timeLimit = 80,
	-- Freeze Tag tuning (see GameModes/Freeze.luau). Corners make it
	-- easier to hide, so thawing takes a little longer than in the yard.
	freezeShare = 0.2,
	freezeRange = 4,
	thawRange = 5,
	thawTime = 2.5,
	-- AI contestants: anywhere in the garden, always on the move.
	botArea = { x = 0, z = 0, radius = 33, margin = 3 },
	botKeepMoving = true,
	build = build,
}
