--[[
	Bomb Bowl (Hot Bomb mode)
	=========================
	A round walled arena for Hot Bomb (GameModes/Bomb.luau). Some players
	start with a ticking bomb over their head; touch someone to pass it on,
	and don't be holding one when the timer runs out.

	Layout (relative to the map origin):
	  * floor: a disc 76 across, top at y 0, with a 3-tall rim wall
	  * four crates to dodge around (radius 16) and four bumpers (radius 27)
	    that bounce chasers away
	  * a slowly turning dais in the middle (top 1.6 up)
	  * two bounce pads near the wall for a quick escape
	  * spawns in a ring (radius 24); slime under everything in case someone
	    is launched over the wall (falls respawn you, bomb and all)

	Bots wander inside botArea; the bomb plan (BotService) makes holders
	chase and everyone else run from holders that come close.
]]

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local C = Build.Colors
local FLOOR = Color3.fromRGB(240, 200, 120)
local WALL = Color3.fromRGB(230, 110, 70)
local CRATE = Color3.fromRGB(150, 105, 65)

local RADIUS = 38
local WALL_SEGMENTS = 28

local function build(model: Model, origin: Vector3)
	Build.disc(model, "BowlFloor", origin + Vector3.new(0, -1, 0), RADIUS * 2, 2, FLOOR)
	Build.disc(model, "BowlTrim", origin + Vector3.new(0, -1.6, 0), RADIUS * 2 + 3, 1.6, C.edge)

	-- Rim wall: short straight segments around the edge.
	local segment = 2 * math.pi * (RADIUS + 0.75) / WALL_SEGMENTS + 0.6
	for i = 1, WALL_SEGMENTS do
		local angle = (i - 0.5) / WALL_SEGMENTS * math.pi * 2
		local at = origin + Vector3.new(math.cos(angle) * (RADIUS + 0.75), 1.5, math.sin(angle) * (RADIUS + 0.75))
		Build.part(model, {
			Name = "RimWall",
			Size = Vector3.new(1.5, 3, segment),
			CFrame = CFrame.lookAt(at, Vector3.new(origin.X, at.Y, origin.Z)) * CFrame.Angles(0, math.rad(90), 0),
			Color = WALL,
		})
	end

	Build.spawnRing(model, origin, 24, 24)
	Build.sign(model, "BOMB BOWL", origin + Vector3.new(0, 18, RADIUS + 6), origin + Vector3.new(0, 18, 0), Vector2.new(26, 6))

	-- Crates (cover) and bumpers, between the spawn ring and the middle.
	for i = 0, 3 do
		local angle = math.rad(45 + i * 90)
		Build.box(model, "Crate", origin + Vector3.new(math.cos(angle) * 16, 2.5, math.sin(angle) * 16), Vector3.new(6, 5, 6), CRATE)
		local bumperAngle = math.rad(i * 90)
		Obstacles.bumper(model, origin + Vector3.new(math.cos(bumperAngle) * 31, 0, math.sin(bumperAngle) * 31), 3, 3, 45)
	end

	-- Turning dais in the middle (bottom sits 0.1 above the floor).
	local dais = Obstacles.spinningDisc(model, origin + Vector3.new(0, 1.6, 0), 14, 0.5, WALL)
	dais.Name = "Dais"

	-- Escape bounce pads near the wall.
	Obstacles.bouncePad(model, origin + Vector3.new(0, 0.3, 33), 5, 70)
	Obstacles.bouncePad(model, origin + Vector3.new(0, 0.3, -33), 5, 70)

	Obstacles.hazardFloor(model, origin + Vector3.new(0, -12, 0), Vector2.new(140, 140))
end

return {
	id = "BombBowl",
	displayName = "Bomb Bowl",
	mode = "Bomb",
	description = "Pass the ticking bomb before time runs out!",
	rounds = true,
	final = false,
	minPlayers = 4,
	weight = 1,
	timeLimit = 60,
	botArea = { x = 0, z = 0, radius = RADIUS - 2, margin = 4 },
	build = build,
}
