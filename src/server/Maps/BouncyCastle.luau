--[[
	Bouncy Castle (Freeze Tag)
	==========================
	The fourth Freeze Tag map (GameModes/Freeze.luau): inside a giant
	inflatable castle. The floor is dotted with springy patches that pop
	you up whenever you run over them, the inflatable walls bounce you
	back into play, and a soft hump sits in the middle.

	What makes it different from the other Freeze maps: nobody moves in a
	straight line for long. A Runner can hop a pad to get over a Froster's
	reach, but a mistimed bounce lands you right next to one.

	Layout (relative to the map origin, the castle floor's centre):
	  floor    64 x 64 (x and z -32..32), top at y 0
	  walls    inflatable walls 6 high all round, in pieces 4 long; they're
	           Knockback parts (Force 30, Up 8), so running into one
	           bounces you back
	  towers   four corner towers 8 across and 12 high (scenery, solid)
	  hump     a soft disc 12 across, top at y 2, in the middle
	  pads     eight bounce pads 6 across (power 35, a small pop): at
	           (+-16, 0), (0, +-16) and (+-14, +-14)
	  spawns   a ring of 24, radius 26, facing in
	  pit      y -20 (Hazard), only reached if something goes wrong

	Bots wander the castle and keep moving; they read FreezeRole like
	players do (BotBrain._freeze) and get popped by the pads like anyone.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tags = require(ReplicatedStorage.Shared.Tags)

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local FLOOR = Color3.fromRGB(90, 160, 240)
local WALL_COLORS = { Color3.fromRGB(240, 80, 90), Color3.fromRGB(255, 210, 70) }
local TOWER = Color3.fromRGB(150, 100, 230)
local HUMP = Color3.fromRGB(120, 220, 140)
local PIT = Color3.fromRGB(30, 30, 50)

local HALF = 32
local WALL_HEIGHT = 6
local PAD_SPOTS = {
	{ 16, 0 },
	{ -16, 0 },
	{ 0, 16 },
	{ 0, -16 },
	{ 14, 14 },
	{ -14, 14 },
	{ 14, -14 },
	{ -14, -14 },
}

local function build(model: Model, origin: Vector3)
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z)
	end

	local floor = Build.box(model, "Floor", at(0, -1, 0), Vector3.new(HALF * 2, 2, HALF * 2), FLOOR)
	floor.Material = Enum.Material.SmoothPlastic

	-- Inflatable walls: each side in sixteen short striped pieces, all
	-- bouncy. Knockback pushes you away from a piece's centre, so short
	-- pieces push you back into the castle rather than along the wall.
	local piece = 0
	for _, side in { 1, -1 } do
		for k = 0, 15 do
			local along = -HALF + 2 + k * 4
			for _, axis in { "x", "z" } do
				piece += 1
				local center = if axis == "x"
					then at(along, WALL_HEIGHT / 2, side * (HALF + 1))
					else at(side * (HALF + 1), WALL_HEIGHT / 2, along)
				local size = if axis == "x" then Vector3.new(4, WALL_HEIGHT, 2) else Vector3.new(2, WALL_HEIGHT, 4)
				local wall = Build.box(model, "Wall" .. piece, center, size, WALL_COLORS[k % 2 + 1])
				wall.Material = Enum.Material.SmoothPlastic
				wall:AddTag(Tags.Knockback)
				wall:SetAttribute("Force", 30)
				wall:SetAttribute("Up", 8)
			end
		end
	end

	-- Corner towers (scenery, solid).
	for _, x in { -HALF + 4, HALF - 4 } do
		for _, z in { -HALF + 4, HALF - 4 } do
			local tower = Build.disc(model, "Tower", at(x, 6, z), 8, 12, TOWER)
			tower.Material = Enum.Material.SmoothPlastic
		end
	end

	local hump = Build.disc(model, "Hump", at(0, 1, 0), 12, 2, HUMP)
	hump.Material = Enum.Material.SmoothPlastic

	for i, spot in PAD_SPOTS do
		local pad = Obstacles.bouncePad(model, at(spot[1], 0.3, spot[2]), 6, 35)
		pad.Name = "SpringPad" .. i
	end

	Build.spawnRing(model, origin, 26, 24)
	Build.sign(model, "BOUNCY CASTLE", at(0, WALL_HEIGHT + 8, HALF + 2), at(0, WALL_HEIGHT + 8, 0), Vector2.new(28, 6))

	Obstacles.hazardFloor(model, at(0, -20, 0), Vector2.new(160, 160), PIT)
end

return {
	id = "BouncyCastle",
	displayName = "Bouncy Castle",
	mode = "Freeze",
	description = "Freeze Tag in a bouncy castle! Spring pads pop you up and the walls bounce you back.",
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
	-- AI contestants: anywhere in the castle, always on the move.
	botArea = { x = 0, z = 0, radius = 24, margin = 3 },
	botKeepMoving = true,
	build = build,
}
