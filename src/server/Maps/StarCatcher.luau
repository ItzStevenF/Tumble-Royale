--[[
	Star Catcher (Collection mode)
	==============================
	Floating islands in the evening sky with stars popping up all over
	them. Grab 8 stars to qualify (GameModes/Collect.luau).

	Layout (relative to the map origin):
	  * centre island: a disc 40 across, top at y 0, with a sweeper bar
	    turning slowly round its middle; spawns in a ring (radius 13)
	  * four outer islands (north, east, south, west), discs 22 across at
	    distance 40, each joined to the centre by a 6-wide bridge
	  * the east and west islands each have a high ledge (top at y 8)
	    reached by a bounce pad; stars up there are worth the detour
	    (bots only go for stars they could walk to)
	  * sky (Hazard) at y -14 under everything: falls respawn you on the
	    centre island and you keep your stars

	`botVia` sends bots along the bridges: from one island to another they
	first head for the bridge end on their own island, then the far end.
]]

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local C = Build.Colors
local GRASS = Color3.fromRGB(120, 190, 150)
local GRASS_ALT = Color3.fromRGB(150, 205, 120)
local BRIDGE = Color3.fromRGB(200, 170, 130)
local SKY = Color3.fromRGB(70, 60, 120)

local CENTER_RADIUS = 20
local OUTER_DISTANCE = 40
local OUTER_RADIUS = 11
local LEDGE_TOP = 8

-- Outer islands: direction (unit x, z) and whether it has a high ledge.
local OUTER = {
	{ name = "North", dir = Vector3.new(0, 0, 1), ledge = false },
	{ name = "East", dir = Vector3.new(1, 0, 0), ledge = true },
	{ name = "South", dir = Vector3.new(0, 0, -1), ledge = false },
	{ name = "West", dir = Vector3.new(-1, 0, 0), ledge = true },
}

-- Star spots: centre ring, four per outer island, two per high ledge.
local function makeSpots(): { { number } }
	local spots = {}
	for i = 0, 5 do
		local a = math.rad(i * 60 + 30)
		local r = if i % 2 == 0 then 9 else 16
		table.insert(spots, { math.cos(a) * r, 0, math.sin(a) * r })
	end
	for _, o in OUTER do
		local c = o.dir * OUTER_DISTANCE
		local side = Vector3.new(-o.dir.Z, 0, o.dir.X)
		-- On a ledge island the ledge fills the outer half, so use the near side.
		local offsets = if o.ledge then { side * 6, side * -6, o.dir * -8 } else { side * 6, side * -6, o.dir * 6, Vector3.zero }
		for _, offset in offsets do
			local p = c + offset
			table.insert(spots, { p.X, 0, p.Z })
		end
		if o.ledge then
			local top = c + o.dir * 2
			table.insert(spots, { top.X + side.X * 2, LEDGE_TOP, top.Z + side.Z * 2 })
			table.insert(spots, { top.X - side.X * 2, LEDGE_TOP, top.Z - side.Z * 2 })
		end
	end
	return spots
end

-- Which island a local position is on: 0 = centre, else index into OUTER.
local function islandOf(p: Vector3): number
	local flat = Vector3.new(p.X, 0, p.Z)
	if flat.Magnitude <= CENTER_RADIUS + 3 then
		return 0
	end
	local best, bestDot = 0, -math.huge
	for i, o in OUTER do
		local d = flat.Unit:Dot(o.dir)
		if d > bestDot then
			best, bestDot = i, d
		end
	end
	return best
end

-- Bots: go by the bridges. Returns a local waypoint, or nil to go straight.
local function botVia(from: Vector3, to: Vector3): Vector3?
	local a, b = islandOf(from), islandOf(to)
	if a == b then
		return nil
	end
	local function bridgeEnd(island: number, onCentre: boolean): Vector3
		local dir = OUTER[island].dir
		local r = if onCentre then CENTER_RADIUS - 2 else OUTER_DISTANCE - OUTER_RADIUS + 2
		return dir * r
	end
	local function near(p: Vector3, q: Vector3): boolean
		return Vector3.new(p.X - q.X, 0, p.Z - q.Z).Magnitude < 3
	end
	if a == 0 then
		-- Centre -> outer: reach the bridge foot, then walk along it.
		local foot = bridgeEnd(b, true)
		if near(from, foot) or Vector3.new(from.X, 0, from.Z):Dot(OUTER[b].dir) > CENTER_RADIUS - 3 then
			return bridgeEnd(b, false)
		end
		return foot
	end
	-- Outer -> anywhere else: back to our bridge, then to the centre.
	local foot = bridgeEnd(a, false)
	local alongBridge = Vector3.new(from.X, 0, from.Z):Dot(OUTER[a].dir)
	if alongBridge > OUTER_DISTANCE - OUTER_RADIUS + 1 and not near(from, foot) then
		return foot
	end
	return bridgeEnd(a, true) * 0.5
end

local function build(model: Model, origin: Vector3)
	Build.disc(model, "CentreIsland", origin + Vector3.new(0, -1, 0), CENTER_RADIUS * 2, 2, GRASS)
	Build.disc(model, "CentreRock", origin + Vector3.new(0, -5, 0), CENTER_RADIUS * 2 - 6, 6, C.edge)
	Build.spawnRing(model, origin, 13, 24)
	Build.sign(model, "STAR CATCHER", origin + Vector3.new(0, 20, -CENTER_RADIUS - 4), origin + Vector3.new(0, 20, 0), Vector2.new(30, 6))
	-- Sweeper reaches 11 out; spawns are at 13, so nobody starts in its path.
	Obstacles.sweeper(model, origin + Vector3.new(0, 1.6, 0), 22, 0.6)

	for _, o in OUTER do
		local c = origin + o.dir * OUTER_DISTANCE
		Build.disc(model, o.name .. "Island", c + Vector3.new(0, -1, 0), OUTER_RADIUS * 2, 2, GRASS_ALT)
		Build.disc(model, o.name .. "Rock", c + Vector3.new(0, -4, 0), OUTER_RADIUS * 2 - 4, 4, C.edge)
		-- Bridge from the centre's edge to the island's edge (overlapping both).
		local inner = CENTER_RADIUS - 1
		local outer = OUTER_DISTANCE - OUTER_RADIUS + 1
		local mid = origin + o.dir * ((inner + outer) / 2) + Vector3.new(0, -0.5, 0)
		local length = outer - inner
		local size = if o.dir.X ~= 0 then Vector3.new(length, 1, 6) else Vector3.new(6, 1, length)
		Build.box(model, o.name .. "Bridge", mid, size, BRIDGE)
		if o.ledge then
			local ledge = c + o.dir * 2
			Build.box(model, o.name .. "Ledge", ledge + Vector3.new(0, LEDGE_TOP / 2, 0), Vector3.new(8, LEDGE_TOP, 8), C.edge)
			Obstacles.bouncePad(model, c - o.dir * 5, 4, 62)
		end
	end

	Obstacles.hazardFloor(model, origin + Vector3.new(0, -14, 0), Vector2.new(160, 160), SKY)
end

return {
	id = "StarCatcher",
	displayName = "Star Catcher",
	mode = "Collect",
	description = "Grab the glowing stars all over the floating islands!",
	rounds = true,
	final = false,
	minPlayers = 2,
	weight = 1,
	timeLimit = 90,
	collectSpots = makeSpots(),
	collectGoal = 8,
	collectAtOnce = 10,
	collectRespawn = 2,
	botArea = { x = 0, z = 0, radius = CENTER_RADIUS, margin = 3 },
	botVia = botVia,
	build = build,
}
