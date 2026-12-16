--[[
	Grand Clock (Pad Grab)
	======================
	The fifth Pad Grab map (GameModes/Pads.luau): the face of a giant
	clock. Twelve grab pads sit on the hour marks round the rim and twelve
	more on an inner ring, and the clock's two hands sweep round the
	middle: a fast, low minute hand you jump over and a slow, high hour
	hand you have to get out of the way of.

	What makes it different from the other Pad Grab maps: the danger turns
	round, so the quickest way to a lit pad on the far side is to cut
	across the middle between the hands, or play it safe round the rim.

	Layout (relative to the map origin, the clock face's centre):
	  face     a disc 84 across, top at y 0, with a rim wall 3 high (24
	           pieces at radius 43)
	  pads     12 at radius 34 (the hour marks, every 30 degrees) and 12
	           at radius 22 (half-way between)
	  hands    minute hand: sweeper 52 long at 1.6 up (jump it), speed 0.8
	           hour hand: sweeper 36 long at 4.6 up (too high to jump),
	           speed 0.3. The two bars never touch: one is 0.8..2.4 up,
	           the other 3.8..5.4.
	  spawns   a ring of 24, radius 28, between the pad rings and outside
	           both hands' reach
	  pit      y -20 (Hazard), only reached if something goes wrong; a fall
	           respawns you (Pad Grab does)

	Bots wander the face and run for a pad once they notice the pads light
	up (BotBrain._pads); they jump the minute hand with their usual
	reflexes and get knocked by the hands like players.
]]

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local FACE = Color3.fromRGB(245, 240, 225)
local RIM = Color3.fromRGB(190, 150, 70)
local MARK = Color3.fromRGB(60, 55, 70)
local MINUTE = Color3.fromRGB(40, 40, 50)
local HOUR = Color3.fromRGB(170, 40, 50)
local PIT = Color3.fromRGB(40, 35, 30)

local FACE_DIAMETER = 84
local RIM_RADIUS = 43
local OUTER = 34
local INNER = 22

local function polar(angleDeg: number, distance: number): (number, number)
	local a = math.rad(angleDeg)
	return math.cos(a) * distance, math.sin(a) * distance
end

local function padSpots(): { { x: number, y: number, z: number } }
	local spots = {}
	for i = 0, 11 do
		local x, z = polar(i * 30, OUTER)
		table.insert(spots, { x = x, y = 0, z = z })
	end
	for i = 0, 11 do
		local x, z = polar(i * 30 + 15, INNER)
		table.insert(spots, { x = x, y = 0, z = z })
	end
	return spots
end

local function build(model: Model, origin: Vector3)
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z)
	end

	local face = Build.disc(model, "ClockFace", at(0, -1, 0), FACE_DIAMETER, 2, FACE)
	face.Material = Enum.Material.Marble

	for i = 0, 23 do
		local angle = i * 15
		local x, z = polar(angle, RIM_RADIUS)
		local piece = Build.box(model, "Rim", at(x, 1.5, z), Vector3.new(2, 3, 11.4), RIM)
		piece.CFrame = CFrame.new(piece.Position) * CFrame.Angles(0, -math.rad(angle), 0)
		piece.Material = Enum.Material.Metal
	end

	-- Hour marks painted just outside each outer pad (flush scenery).
	for i = 0, 11 do
		local angle = i * 30
		local x, z = polar(angle, OUTER + 5.5)
		local mark = Build.box(model, "HourMark" .. (i + 1), at(x, 0.02, z), Vector3.new(3, 0.04, 1), MARK)
		mark.CFrame = CFrame.new(mark.Position) * CFrame.Angles(0, -math.rad(angle), 0)
		mark.CanCollide = false
		mark.CanQuery = false
	end

	local minute = Obstacles.sweeper(model, at(0, 1.6, 0), 52, 0.8, MINUTE)
	minute.Name = "MinuteHand"
	local hour = Obstacles.sweeper(model, at(0, 4.6, 0), 36, 0.3, HOUR)
	hour.Name = "HourHand"

	Build.spawnRing(model, origin, 28, 24)
	Build.sign(model, "GRAND CLOCK", at(0, 14, RIM_RADIUS + 2), at(0, 14, 0), Vector2.new(26, 6))

	Obstacles.hazardFloor(model, at(0, -20, 0), Vector2.new(160, 160), PIT)
end

return {
	id = "GrandClock",
	displayName = "Grand Clock",
	mode = "Pads",
	description = "Dodge the clock's hands! When the pads light up, grab one. No pad, you're out.",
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
	-- AI contestants wander the clock face and run for a pad once they
	-- notice the pads light up.
	botArea = { x = 0, z = 0, radius = 36, margin = 3 },
	botKeepMoving = true,
	build = build,
}
