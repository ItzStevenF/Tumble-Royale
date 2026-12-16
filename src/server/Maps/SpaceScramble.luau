--[[
	Space Scramble (race)
	=====================
	A course of floating space rocks in low gravity. Jumps carry you much
	higher and farther than usual, and knocks send you flying.

	Layout (relative to the map origin, players run toward +Z):
	  z -16..18    launch pad (normal gravity)
	  Moon Hops    z 18..86: floating rocks with 8-11 stud gaps between
	               them; the middle rock drifts side to side. Two lines:
	               left or right on the first and last rows
	  z  86..96    station deck, checkpoint 1 at z 91
	  Orbit Deck   z 105..141: a round deck with two sweeper arms turning
	               opposite ways. In low gravity a hit sends you far
	  z 150..160   station deck, checkpoint 2 at z 155
	  Star Steps   z 160..210: small star tiles that drop away a moment
	               after you land on them (they come back after 3 s)
	  z 210..226   finish deck, finish line at z 218
	  The void (Hazard) at y -24 under everything.

	Low gravity uses the `LowGravity` tag: a box with Gravity (fraction of
	normal). Players' clients and server-side bots both add the same
	upward force while inside it (SurfaceEffects / BotBody).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tags = require(ReplicatedStorage.Shared.Tags)

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local ROCK = Color3.fromRGB(150, 140, 175)
local ROCK_DARK = Color3.fromRGB(105, 95, 135)
local DECK = Color3.fromRGB(200, 210, 230)
local DECK_ALT = Color3.fromRGB(165, 180, 210)
local GLOW = Color3.fromRGB(140, 230, 255)
local STAR = Color3.fromRGB(255, 225, 90)
local VOID = Color3.fromRGB(25, 20, 50)
local PLANET = Color3.fromRGB(255, 140, 110)

local GRAVITY = 0.55 -- fraction of normal gravity on the course

-- Moon Hops: rock centres and diameters. The middle rock (moving = true)
-- drifts side to side.
local ROCKS = {
	{ x = -10, z = 32, d = 11 },
	{ x = 10, z = 32, d = 11 },
	{ x = 0, z = 52, d = 12, moving = true },
	{ x = -12, z = 72, d = 11 },
	{ x = 12, z = 72, d = 11 },
}

-- Star Steps: star tiles (x, z), each 7 across.
local STARS = {
	{ x = -5, z = 168 },
	{ x = 5, z = 180 },
	{ x = -5, z = 192 },
	{ x = 5, z = 204 },
}

-- A flat rock: a thick cylinder whose top is at y = top.
local function rock(parent: Instance, center: Vector3, diameter: number, color: Color3): BasePart
	local part = Build.disc(parent, "Rock", center - Vector3.new(0, 1.5, 0), diameter, 3, color)
	part.Material = Enum.Material.Slate
	return part
end

-- Decoration that never collides.
local function ghost(parent: Instance, props: { [string]: any }): BasePart
	props.CanCollide = false
	props.CanQuery = false
	props.CanTouch = false
	props.CastShadow = false
	return Build.part(parent, props)
end

local function build(model: Model, origin: Vector3)
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z)
	end

	Build.box(model, "LaunchPad", at(0, -1, 1), Vector3.new(50, 2, 34), DECK_ALT)
	Build.spawnGrid(model, at(0, 0, 0), Vector3.zAxis, 24, 5)
	Build.sign(model, "SPACE SCRAMBLE", at(0, 14, 20), at(0, 14, -20), Vector2.new(34, 6))
	-- A glowing line where low gravity starts.
	ghost(model, {
		Name = "GravityLine",
		Size = Vector3.new(50, 0.05, 1),
		Position = at(0, 0.03, 16),
		Color = GLOW,
		Material = Enum.Material.Neon,
	})

	-- Low gravity from the glowing line to past the finish.
	Build.part(model, {
		Name = "LowGravityZone",
		Size = Vector3.new(120, 90, 220),
		Position = at(0, 15, 126),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		CollisionGroup = "Zones",
		Tags = { Tags.LowGravity },
		Attributes = { Gravity = GRAVITY },
	})

	-- Moon Hops.
	for i, r in ROCKS do
		if r.moving then
			local part = Build.disc(model, "DriftRock", at(r.x, -1.5, r.z), r.d, 3, ROCK_DARK)
			part.Material = Enum.Material.Slate
			part.Anchored = false
			part:AddTag(Tags.MovingPlatform)
			part:SetAttribute("Axis", "Y") -- the disc lies on its side: local Y is world X
			part:SetAttribute("Travel", 18)
			part:SetAttribute("Period", 6)
			part:SetAttribute("Phase", 0.25)
		else
			rock(model, at(r.x, 0, r.z), r.d, if i % 2 == 0 then ROCK_DARK else ROCK)
		end
	end

	Build.box(model, "Station1", at(0, -1, 91), Vector3.new(36, 2, 10), DECK)
	Obstacles.checkpoint(model, at(0, 0, 91), 36, 1)

	-- Orbit Deck: a round deck with two sweepers turning opposite ways.
	Build.disc(model, "OrbitDeck", at(0, -1, 123), 36, 2, DECK_ALT)
	Obstacles.sweeper(model, at(-8, 1.6, 115), 14, 1.4, GLOW)
	Obstacles.sweeper(model, at(8, 1.6, 131), 14, -1.2, PLANET)
	-- Little bridges on and off the deck so the gap is a jump, not a fall.
	Build.box(model, "OrbitIn", at(0, -1, 99), Vector3.new(8, 2, 6), DECK)
	Build.box(model, "OrbitOut", at(0, -1, 147), Vector3.new(8, 2, 6), DECK)

	Build.box(model, "Station2", at(0, -1, 155), Vector3.new(36, 2, 10), DECK)
	Obstacles.checkpoint(model, at(0, 0, 155), 36, 2)

	-- Star Steps.
	for _, s in STARS do
		Build.part(model, {
			Name = "StarTile",
			Size = Vector3.new(7, 1.5, 7),
			Position = at(s.x, -0.75, s.z),
			Color = STAR,
			Material = Enum.Material.Neon,
			Tags = { Tags.Crumble },
			Attributes = { Delay = 0.7, Respawn = 3 },
		})
	end

	Build.box(model, "FinishDeck", at(0, -1, 218), Vector3.new(50, 2, 16), Build.Colors.finish)
	Obstacles.finishArch(model, at(0, 0, 218), 40)

	-- Scenery: a planet and some distant stars.
	ghost(model, {
		Name = "Planet",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * 70,
		Position = at(-110, 30, 150),
		Color = PLANET,
		Material = Enum.Material.SmoothPlastic,
	})
	local rng = Random.new(7)
	for _ = 1, 30 do
		local side = if rng:NextNumber() < 0.5 then -1 else 1
		ghost(model, {
			Name = "FarStar",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * rng:NextNumber(0.8, 1.8),
			Position = at(side * rng:NextNumber(70, 120), rng:NextNumber(10, 70), rng:NextNumber(-20, 240)),
			Color = Color3.new(1, 1, 1),
			Material = Enum.Material.Neon,
		})
	end

	Obstacles.hazardFloor(model, at(0, -24, 110), Vector2.new(160, 280), VOID)
end

return {
	id = "SpaceScramble",
	displayName = "Space Scramble",
	mode = "Race",
	description = "Low gravity! Leap between floating rocks, dodge the orbit arms and hop the falling stars.",
	rounds = true,
	final = false,
	minPlayers = 1,
	weight = 1,
	timeLimit = 130,
	-- AI contestants pick a side for the first and last rock rows, wait at
	-- a gap until they can see a rock to land on, and hop the star tiles.
	-- They feel the same low gravity as players (BotBody.gravityFactor).
	botRoute = {
		{ x = 0, z = 16, spread = 30 },
		{
			branch = {
				{ risk = 0.5, points = { { x = -10, z = 32, spread = 3 } } },
				{ risk = 0.5, points = { { x = 10, z = 32, spread = 3 } } },
			},
		},
		{ x = 0, z = 52, spread = 3 },
		{
			branch = {
				{ risk = 0.5, points = { { x = -12, z = 72, spread = 3 } } },
				{ risk = 0.5, points = { { x = 12, z = 72, spread = 3 } } },
			},
		},
		{ x = 0, z = 91, spread = 14 },
		{ x = 0, z = 99, spread = 2 },
		{ x = 0, z = 123, spread = 10 },
		{ x = 0, z = 147, spread = 2 },
		{ x = 0, z = 155, spread = 14 },
		{ x = -5, z = 168, spread = 1.5 },
		{ x = 5, z = 180, spread = 1.5 },
		{ x = -5, z = 192, spread = 1.5 },
		{ x = 5, z = 204, spread = 1.5 },
		{ x = 0, z = 219, spread = 20 },
	},
	build = build,
}
