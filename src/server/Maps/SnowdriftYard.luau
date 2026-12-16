--[[
	Snowdrift Yard (Freeze Tag)
	===========================
	A walled, snowy yard for the Freeze Tag mode (GameModes/Freeze.luau).
	A few Frosters chase everyone else; a tagged Runner freezes in a block
	of ice until another Runner stands next to them long enough to thaw
	them. Frosters win if everyone is frozen; free Runners at the bell win.

	What the map gives the mode: places to break line of sight and loop a
	chaser (pine trees, the igloo in the middle), low snowbanks to hop, and
	four slippery ice patches where it's hard to turn, for chaser and
	runner alike. The walls keep everyone in, so nobody is knocked out by
	falling; a fall just puts you back on a spawn (the mode's onFall).

	Layout (relative to the map origin, the yard's centre):
	  yard      72 x 72 snow floor (x and z -36..36), top at y 0, with a
	            wall 8 high all round
	  igloo     a half-buried snow dome, 12 across, in the middle
	  trees     eight pines (trunk + three stacked "needle" blocks that
	            don't collide): four near the corners at (+-28, +-28), two
	            at (+-18, 0), and two at (-9, 20) and (9, -20)
	  banks     four low snowbanks (2 high) around the igloo
	  ice       four 8 x 8 Slippery patches at (+-14, +-14)
	  spawns    a ring of 24, radius 26, facing in
	  pit       y -20 (Hazard), only reached if something goes wrong

	Bots wander the whole yard (botArea) and keep moving; BotBrain._freeze
	steers them by role (chase, flee, or thaw a frozen Runner).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tags = require(ReplicatedStorage.Shared.Tags)

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local SNOW = Color3.fromRGB(235, 242, 250)
local WALL = Color3.fromRGB(150, 170, 195)
local ICE = Color3.fromRGB(160, 215, 245)
local BARK = Color3.fromRGB(95, 65, 45)
local NEEDLES = Color3.fromRGB(40, 110, 70)
local PIT = Color3.fromRGB(30, 35, 55)

local HALF = 36
local WALL_HEIGHT = 8

local TREES = {
	{ -28, -28 },
	{ 28, -28 },
	{ -28, 28 },
	{ 28, 28 },
	{ -18, 0 },
	{ 18, 0 },
	{ -9, 20 },
	{ 9, -20 },
}
-- Snowbanks: centre x, centre z, length along x, length along z.
local BANKS = {
	{ 0, 11, 12, 3 },
	{ 0, -11, 12, 3 },
	{ 11, 0, 3, 8 },
	{ -11, 0, 3, 8 },
}
local ICE_PATCHES = { { -14, -14 }, { 14, -14 }, { -14, 14 }, { 14, 14 } }

local function build(model: Model, origin: Vector3)
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z)
	end

	local floor = Build.box(model, "Snow", at(0, -1, 0), Vector3.new(HALF * 2, 2, HALF * 2), SNOW)
	floor.Material = Enum.Material.Snow

	-- Walls all round (a little taller than a jump).
	for _, side in { -1, 1 } do
		Build.box(model, "Wall", at(0, WALL_HEIGHT / 2, side * (HALF + 1)), Vector3.new(HALF * 2 + 4, WALL_HEIGHT, 2), WALL)
		Build.box(model, "Wall", at(side * (HALF + 1), WALL_HEIGHT / 2, 0), Vector3.new(2, WALL_HEIGHT, HALF * 2), WALL)
	end

	-- The igloo: a ball sunk halfway into the snow, so it's a dome.
	local igloo = Build.part(model, {
		Name = "Igloo",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(12, 12, 12),
		Position = at(0, 0, 0),
		Color = SNOW,
	})
	igloo.Material = Enum.Material.Ice

	-- Pines: something to run round. The trunk is the solid part; the
	-- needle blocks are higher up and don't collide, so nobody gets stuck.
	for i, spot in TREES do
		local x, z = spot[1], spot[2]
		Build.part(model, {
			Name = "Trunk" .. i,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(10, 2.5, 2.5),
			CFrame = CFrame.new(at(x, 5, z)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = BARK,
		})
		for level, width in { 9, 7, 4 } do
			local needles = Build.box(model, "Needles" .. i, at(x, 6 + level * 2.5, z), Vector3.new(width, 2.5, width), NEEDLES)
			needles.CanCollide = false
		end
	end

	-- Low snowbanks to hop over (about knee height).
	for i, bank in BANKS do
		local part = Build.box(model, "Snowbank" .. i, at(bank[1], 1, bank[2]), Vector3.new(bank[3], 2, bank[4]), SNOW)
		part.Material = Enum.Material.Snow
	end

	-- Ice patches: flush with the snow, slippery to turn on.
	for i, spot in ICE_PATCHES do
		local patch = Build.part(model, {
			Name = "IcePatch" .. i,
			Size = Vector3.new(8, 0.2, 8),
			Position = at(spot[1], 0.1, spot[2]),
			Color = ICE,
			Tags = { Tags.Slippery },
		})
		patch.Material = Enum.Material.Ice
	end

	Build.spawnRing(model, origin, 26, 24)
	Build.sign(model, "SNOWDRIFT YARD", at(0, WALL_HEIGHT + 4, HALF + 1), at(0, WALL_HEIGHT + 4, 0), Vector2.new(30, 6))

	Obstacles.hazardFloor(model, at(0, -20, 0), Vector2.new(160, 160), PIT)
end

return {
	id = "SnowdriftYard",
	displayName = "Snowdrift Yard",
	mode = "Freeze",
	description = "Freeze Tag! Frosters freeze you on touch; stand by a frozen friend to thaw them.",
	rounds = true,
	final = false,
	minPlayers = 3,
	weight = 1,
	timeLimit = 75,
	-- Freeze Tag tuning (see GameModes/Freeze.luau).
	freezeShare = 0.2, -- about one Froster for every five players
	freezeRange = 4, -- studs: how close a Froster must get to freeze you
	thawRange = 5, -- studs: how close a Runner must stand to thaw you
	thawTime = 2, -- seconds of standing by to thaw someone
	-- AI contestants: anywhere in the yard, always on the move.
	botArea = { x = 0, z = 0, radius = 30, margin = 3 },
	botKeepMoving = true,
	build = build,
}
