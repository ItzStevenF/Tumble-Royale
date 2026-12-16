--[[
	Party Plaza (Pad Grab)
	======================
	A round dance plaza under party lights. Twenty-four pads are set into
	the floor in three rings. Everyone roams while the pads flicker through
	soft colours, then some light up bright: grab one before time runs
	out. A long, low bar sweeps slowly round the whole plaza, so anyone
	standing on a pad has to hop it when it comes past (and can be knocked
	off, freeing the pad for someone else).

	Layout (relative to the map origin, the plaza's centre):
	  plaza    disc 84 across, top at y 0, with a trim ring
	  pads     6 at radius 13, 8 at radius 24, 10 at radius 34 (24 total,
	           each 7 across; GameModes/Pads builds them from padSpots)
	  sweeper  74 long through the centre, slow (0.45 rad/s)
	  spawns   ring of 24 at radius 18
	  lights   12 posts round the edge at radius 46 (scenery)
	  DJ booth outside the plaza at z +52 (scenery)
	  hazard   y -20 (falling off just respawns you in this mode)
]]

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local C = Build.Colors

local FLOOR = Color3.fromRGB(52, 44, 78)
local TRIM = Color3.fromRGB(255, 120, 200)
local BAR = Color3.fromRGB(255, 220, 90)
local LIGHT_COLORS = {
	Color3.fromRGB(255, 90, 140),
	Color3.fromRGB(90, 200, 255),
	Color3.fromRGB(255, 210, 70),
	Color3.fromRGB(140, 255, 140),
}

-- Pad rings: radius, how many pads, starting angle (degrees).
local PAD_RINGS = {
	{ radius = 13, count = 6, start = 0 },
	{ radius = 24, count = 8, start = 22.5 },
	{ radius = 34, count = 10, start = 18 },
}

local function padSpots(): { { x: number, y: number, z: number } }
	local spots = {}
	for _, ring in PAD_RINGS do
		for i = 0, ring.count - 1 do
			local angle = math.rad(ring.start + i * 360 / ring.count)
			table.insert(spots, { x = math.cos(angle) * ring.radius, y = 0, z = math.sin(angle) * ring.radius })
		end
	end
	return spots
end

local function build(model: Model, origin: Vector3)
	Build.disc(model, "PlazaTrim", origin + Vector3.new(0, -1.05, 0), 86, 1.9, TRIM)
	Build.disc(model, "Plaza", origin + Vector3.new(0, -1, 0), 84, 2, FLOOR)

	local bar = Obstacles.sweeper(model, origin + Vector3.new(0, 1.6, 0), 74, 0.45, BAR)
	bar.Name = "DanceBar"

	Build.spawnRing(model, origin, 18, 24)

	-- Party light posts round the edge (no collisions with the lamps).
	for i = 0, 11 do
		local angle = math.rad(i * 30 + 15)
		local base = origin + Vector3.new(math.cos(angle) * 46, 0, math.sin(angle) * 46)
		Build.box(model, "LightPost", base + Vector3.new(0, 5, 0), Vector3.new(1.2, 10, 1.2), C.sign)
		Build.part(model, {
			Name = "PartyLight",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(3, 3, 3),
			Position = base + Vector3.new(0, 11, 0),
			Color = LIGHT_COLORS[i % #LIGHT_COLORS + 1],
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
		})
	end

	-- DJ booth (scenery, outside the plaza).
	local booth = origin + Vector3.new(0, 0, 52)
	Build.box(model, "DJStage", booth + Vector3.new(0, -1, 0), Vector3.new(24, 2, 10), C.edge)
	Build.box(model, "DJDesk", booth + Vector3.new(0, 2, -2), Vector3.new(10, 4, 3), C.sign)
	for _, side in { -1, 1 } do
		Build.box(model, "Speaker", booth + Vector3.new(side * 9, 4, 1), Vector3.new(4, 8, 4), Color3.fromRGB(30, 28, 40))
	end
	Build.sign(model, "PARTY PLAZA", origin + Vector3.new(0, 18, 54), origin, Vector2.new(30, 6))
	Build.sign(model, "When the pads light up, GRAB ONE!", origin + Vector3.new(0, 12.5, 54), origin, Vector2.new(34, 3))

	Obstacles.hazardFloor(model, origin + Vector3.new(0, -20, 0), Vector2.new(180, 180))
end

return {
	id = "PartyPlaza",
	displayName = "Party Plaza",
	mode = "Pads",
	description = "Dance around until the pads light up, then grab one! No pad, you're out.",
	rounds = true,
	final = true,
	minPlayers = 1,
	weight = 1,
	timeLimit = 150,
	padSpots = padSpots(),
	padSize = 7,
	padCut = 0.25,
	padRoam = { 5, 8 },
	padGrab = 5,
	-- AI contestants wander the plaza (hopping the bar) and run for a pad
	-- once they notice the pads light up.
	botArea = { x = 0, z = 0, radius = 34, margin = 4 },
	botKeepMoving = true,
	build = build,
}
