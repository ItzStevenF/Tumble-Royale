--[[
	Lily Lagoon (Pad Grab)
	======================
	The third Pad Grab map (GameModes/Pads.luau): a pond of lily pads.
	Every lily pad holds one grab pad, so when the pads light up you're
	racing to claim a whole lily pad, and getting there means hopping
	across open water. Fall in and you climb out back on a lily pad (the
	mode respawns falls), which costs time you may not have.

	What makes it different from Party Plaza and Pinball Palace: the floor
	is in pieces. Every move between pads is a jump, and a big crowd on one
	lily pad is easy to knock into the water.

	Layout (relative to the map origin, the pond's centre):
	  centre    a big lily pad 20 across with a reed (sweeper) turning on it
	  ring 1    8 lily pads 9 across at radius 18
	  ring 2    16 lily pads 9 across at radius 32
	            Gaps between neighbours are 3.5 to 5 studs: an easy jump,
	            but not one you can walk.
	  pads      24 grab pads, one in the middle of each ring lily pad
	  spawns    one per ring lily pad, facing the middle
	  water     y -4 (Hazard): a fall respawns you

	Bots wander the pond and jump the gaps (`botHopGaps`), and run for a
	free pad once they notice the pads light up (BotBrain._pads).
]]

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local LILY = Color3.fromRGB(80, 170, 80)
local LILY_EDGE = Color3.fromRGB(55, 130, 60)
local REED = Color3.fromRGB(150, 120, 70)
local FLOWER = Color3.fromRGB(245, 160, 200)
local WATER = Color3.fromRGB(50, 120, 170)

local CENTRE_DIAMETER = 20
local LILY_DIAMETER = 9
local RINGS = {
	{ radius = 18, count = 8, offset = 22.5 },
	{ radius = 32, count = 16, offset = 0 },
}

-- Ring lily pad centres (local x, z), ring 1 first.
local function lilySpots(): { Vector3 }
	local spots = {}
	for _, ring in RINGS do
		for i = 0, ring.count - 1 do
			local angle = math.rad(ring.offset + i * 360 / ring.count)
			table.insert(spots, Vector3.new(math.cos(angle) * ring.radius, 0, math.sin(angle) * ring.radius))
		end
	end
	return spots
end

local function padSpots(): { { x: number, y: number, z: number } }
	local out = {}
	for _, spot in lilySpots() do
		table.insert(out, { x = spot.X, y = 0, z = spot.Z })
	end
	return out
end

local function build(model: Model, origin: Vector3)
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z)
	end

	-- The middle lily pad, with a flower and the turning reed.
	Build.disc(model, "CentreLily", at(0, -0.5, 0), CENTRE_DIAMETER, 1, LILY)
	Build.disc(model, "CentreRim", at(0, -0.9, 0), CENTRE_DIAMETER + 1, 0.6, LILY_EDGE)
	local flower = Build.part(model, {
		Name = "Flower",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(3, 3, 3),
		Position = at(0, 1, 0),
		Color = FLOWER,
		CanCollide = false, -- the reed turns through it
	})
	flower.Material = Enum.Material.SmoothPlastic
	local reed = Obstacles.sweeper(model, at(0, 1.6, 0), CENTRE_DIAMETER - 2, 0.5, REED)
	reed.Name = "Reed"

	-- Ring lily pads, each with a darker rim just below.
	for i, spot in lilySpots() do
		Build.disc(model, "Lily" .. i, at(spot.X, -0.5, spot.Z), LILY_DIAMETER, 1, LILY)
		Build.disc(model, "LilyRim" .. i, at(spot.X, -0.9, spot.Z), LILY_DIAMETER + 1, 0.6, LILY_EDGE)
	end

	-- Spawns: one per ring lily pad, facing the middle.
	local spawns = Instance.new("Folder")
	spawns.Name = "Spawns"
	for i, spot in lilySpots() do
		local position = at(spot.X, 0, spot.Z)
		local marker = Instance.new("Part")
		marker.Name = string.format("Spawn%02d", i)
		marker.Anchored = true
		marker.CanCollide = false
		marker.CanQuery = false
		marker.CanTouch = false
		marker.Transparency = 1
		marker.Size = Vector3.new(2, 1, 2)
		marker.CFrame = CFrame.lookAt(position, Vector3.new(origin.X, position.Y, origin.Z))
		marker.Parent = spawns
	end
	spawns.Parent = model

	Build.sign(model, "LILY LAGOON", at(0, 16, 44), at(0, 16, 0), Vector2.new(26, 6))

	-- The pond: falling in respawns you.
	Obstacles.hazardFloor(model, at(0, -4, 0), Vector2.new(110, 110), WATER)
end

return {
	id = "LilyLagoon",
	displayName = "Lily Lagoon",
	mode = "Pads",
	description = "Hop the lily pads! When the pads light up, claim one. No pad, you're out.",
	rounds = true,
	final = true,
	minPlayers = 1,
	weight = 1,
	timeLimit = 150,
	padSpots = padSpots(),
	padSize = 7,
	padCut = 0.25,
	padRoam = { 5, 8 },
	padGrab = 6, -- a second longer than on flat maps: every move is a jump
	-- AI contestants: anywhere on the pond, jumping between lily pads.
	botArea = { x = 0, z = 0, radius = 34, margin = 3 },
	botKeepMoving = true,
	botHopGaps = true,
	build = build,
}
