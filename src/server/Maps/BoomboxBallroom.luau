--[[
	Boombox Ballroom (Hot Bomb)
	===========================
	The fourth Hot Bomb map (GameModes/Bomb.luau): a round dance hall.
	Pass the ticking bomb before the fuse runs out.

	What makes it different: the middle of the floor is a big turntable
	that spins you round, so chasing someone across it is harder than it
	looks; four bass pads around it bounce you up and away from a bomb
	holder; and four speaker stacks near the wall knock back anyone who
	runs into them.

	Layout (relative to the map origin, the floor's centre):
	  floor       disc 70 across, top at y 0, with a dance-floor ring
	              (scenery) and a wall 7 high all round (24 pieces at
	              radius 35), so nobody falls out
	  turntable   a spinning disc 22 across in the middle (Spinner), top
	              at y 1.6 (one small hop up)
	  bass pads   four bounce pads (power 45) at radius 17, angles 0, 90,
	              180 and 270
	  speakers    four bumpers (Force 45) at radius 26, angles 45, 135,
	              225 and 315
	  spawns      a ring of 24, radius 30
	  pit         y -20 (Hazard), only reached if something goes wrong

	Bots chase or flee as in every Hot Bomb arena (BotBrain._bomb), using
	only who has a bomb over their head.
]]

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local FLOOR = Color3.fromRGB(45, 35, 70)
local DANCE = Color3.fromRGB(200, 70, 220)
local WALL = Color3.fromRGB(70, 50, 110)
local TURNTABLE = Color3.fromRGB(25, 25, 30)
local PIT = Color3.fromRGB(20, 15, 30)

local FLOOR_DIAMETER = 70
local WALL_RADIUS = 35

local function polar(angleDeg: number, distance: number): (number, number)
	local a = math.rad(angleDeg)
	return math.cos(a) * distance, math.sin(a) * distance
end

local function build(model: Model, origin: Vector3)
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z)
	end

	Build.disc(model, "Floor", at(0, -1, 0), FLOOR_DIAMETER, 2, FLOOR)
	-- A glowing ring painted round the dance floor (flush, scenery).
	local ring = Build.disc(model, "DanceRing", at(0, 0.02, 0), 46, 0.04, DANCE)
	ring.Material = Enum.Material.Neon
	ring.CanCollide = false
	ring.CanQuery = false
	local inner = Build.disc(model, "DanceRingInner", at(0, 0.03, 0), 43, 0.04, FLOOR)
	inner.CanCollide = false
	inner.CanQuery = false

	for i = 0, 23 do
		local angle = i * 15
		local x, z = polar(angle, WALL_RADIUS)
		local piece = Build.box(model, "Wall", at(x, 3.5, z), Vector3.new(2, 7, 9.8), WALL)
		piece.CFrame = CFrame.new(piece.Position) * CFrame.Angles(0, -math.rad(angle), 0)
	end

	-- The turntable: its top is 1.6 up (one small hop) and its underside
	-- just clears the floor, so the spinning part never rubs on anything.
	local turntable = Obstacles.spinningDisc(model, at(0, 1.6, 0), 22, 0.55, TURNTABLE)
	turntable.Name = "Turntable"
	turntable.Material = Enum.Material.SmoothPlastic

	for i, angle in { 0, 90, 180, 270 } do
		local x, z = polar(angle, 17)
		local pad = Obstacles.bouncePad(model, at(x, 0.3, z), 4.5, 45)
		pad.Name = "BassPad" .. i
	end

	for i, angle in { 45, 135, 225, 315 } do
		local x, z = polar(angle, 26)
		local speaker = Obstacles.bumper(model, at(x, 0, z), 5, 7, 45)
		speaker.Name = "Speaker" .. i
		speaker.Color = WALL
	end

	Build.spawnRing(model, origin, 30, 24)
	Build.sign(model, "BOOMBOX BALLROOM", at(0, 13, WALL_RADIUS), at(0, 13, 0), Vector2.new(30, 6))

	Obstacles.hazardFloor(model, at(0, -20, 0), Vector2.new(160, 160), PIT)
end

return {
	id = "BoomboxBallroom",
	displayName = "Boombox Ballroom",
	mode = "Bomb",
	description = "Pass the bomb on the dance floor! The turntable spins you; bass pads bounce you away.",
	rounds = true,
	final = false,
	minPlayers = 4,
	weight = 0.9,
	timeLimit = 60,
	botArea = { x = 0, z = 0, radius = 30, margin = 4 },
	build = build,
}
