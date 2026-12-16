--[[
	Comet Hill (Collection mode)
	============================
	A round stepped hill under a night sky, where a comet has scattered
	glowing stars. Grab 7 stars to qualify (GameModes/Collect.luau).

	What makes it different from Star Catcher: everything is joined, with
	no bridges or gaps, but the higher you climb the busier it gets. The
	bottom ring is calm, the middle ring has three short sweeper bars and
	the summit has a long one, so the stars up top are quick to reach but
	hard to grab.

	Layout (relative to the map origin, the hill's centre):
	  base ring    a disc 72 across, top at y 0 (spawns in a ring, r 32)
	  middle ring  a disc 48 across, top at y 2
	  summit       a disc 24 across, top at y 4, with a sweeper (20 long)
	  sweepers     three short bars (10 long) on the middle ring, 18 out at
	               angles 30, 150 and 270, turning in alternate directions
	  star spots   8 on the base ring (r 28), 6 on the middle ring (r 19,
	               between the bars) and 4 on the summit (r 7, inside the
	               long bar's sweep)
	  sky          y -20 (Hazard): falls respawn you and you keep your stars

	Steps are 2 studs, so anyone can hop up; bots go for stars up to 4
	studs above them, which covers the whole hill.
]]

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local C = Build.Colors
local TIERS = {
	{ name = "BaseRing", radius = 36, top = 0, color = Color3.fromRGB(70, 80, 130) },
	{ name = "MiddleRing", radius = 24, top = 2, color = Color3.fromRGB(95, 105, 160) },
	{ name = "Summit", radius = 12, top = 4, color = Color3.fromRGB(130, 140, 200) },
}
local NIGHT = Color3.fromRGB(30, 30, 70)
local COMET = Color3.fromRGB(255, 200, 120)

local MID_SWEEPER_OUT = 18
local MID_SWEEPER_ANGLES = { 30, 150, 270 }

local function polar(angleDeg: number, distance: number): (number, number)
	local a = math.rad(angleDeg)
	return math.cos(a) * distance, math.sin(a) * distance
end

local function makeSpots(): { { number } }
	local spots = {}
	for i = 0, 7 do
		local x, z = polar(i * 45 + 22.5, 28)
		table.insert(spots, { x, TIERS[1].top, z })
	end
	-- Middle ring: 45 degrees or more from every short bar.
	for _, angle in { 75, 105, 195, 225, 315, 345 } do
		local x, z = polar(angle, 19)
		table.insert(spots, { x, TIERS[2].top, z })
	end
	for _, angle in { 45, 135, 225, 315 } do
		local x, z = polar(angle, 7)
		table.insert(spots, { x, TIERS[3].top, z })
	end
	return spots
end

local function build(model: Model, origin: Vector3)
	-- Each tier is a disc 2 thick resting on the one below (or on the rock).
	for _, tier in TIERS do
		Build.disc(model, tier.name, origin + Vector3.new(0, tier.top - 1, 0), tier.radius * 2, 2, tier.color)
	end
	Build.disc(model, "HillRock", origin + Vector3.new(0, -6, 0), TIERS[1].radius * 2 - 6, 8, C.edge)

	-- Summit sweeper (bar centre 1.6 above the summit) and the middle ring's
	-- short bars.
	Obstacles.sweeper(model, origin + Vector3.new(0, TIERS[3].top + 1.6, 0), 20, 0.9, C.spinner)
	for i, angle in MID_SWEEPER_ANGLES do
		local x, z = polar(angle, MID_SWEEPER_OUT)
		local speed = if i % 2 == 0 then -1.3 else 1.3
		Obstacles.sweeper(model, origin + Vector3.new(x, TIERS[2].top + 1.6, z), 10, speed, C.spinner)
	end

	Build.spawnRing(model, origin, 32, 24)

	-- The comet overhead (decoration only, far above everything).
	local comet = Build.part(model, {
		Name = "Comet",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(8, 8, 8),
		Position = origin + Vector3.new(30, 60, -40),
		Color = COMET,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
	comet.Material = Enum.Material.Neon
	local tail = Build.box(model, "CometTail", origin + Vector3.new(42, 66, -52), Vector3.new(3, 3, 30), COMET)
	tail.CanCollide = false
	tail.CanQuery = false
	tail.Transparency = 0.4
	tail.Material = Enum.Material.Neon
	tail.CFrame = CFrame.lookAt(tail.Position, comet.Position)

	Build.sign(model, "COMET HILL", origin + Vector3.new(0, 16, TIERS[1].radius + 6), origin, Vector2.new(26, 6))

	Obstacles.hazardFloor(model, origin + Vector3.new(0, -20, 0), Vector2.new(170, 170), NIGHT)
end

return {
	id = "CometHill",
	displayName = "Comet Hill",
	mode = "Collect",
	description = "Collect fallen stars all over the hill. The higher you climb, the busier it gets!",
	rounds = true,
	final = false,
	minPlayers = 2,
	weight = 1,
	timeLimit = 90,
	collectSpots = makeSpots(),
	collectGoal = 7,
	collectAtOnce = 8,
	collectRespawn = 2,
	-- AI contestants: wander the hill before any star is seen; the collect
	-- plan sends them to stars they could walk to (the whole hill is joined).
	botArea = { x = 0, z = 0, radius = 30, margin = 3 },
	build = build,
}
