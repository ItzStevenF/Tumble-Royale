--[[
	Crown Carousel (Crown mode)
	===========================
	A fairground in the clouds. A glowing gold circle with a crown above it
	hops between nine spots; stand in it to fill your crown time
	(GameModes/Crown.luau). Several spots are awkward to hold: one is on the
	turning carousel in the middle, and four sit right on top of small
	sweeper bars you have to keep jumping.

	Layout (relative to the map origin, the floor's centre):
	  floor        a disc 84 across, top at y 0, clouds below
	  carousel     a spinning disc 20 across in the middle, top at y 1.5
	  stands       four 12 x 12 platforms, 3 high, at 26 studs out on the
	               diagonals (angles 45, 135, 225, 315)
	  sweepers     four short bars (14 long) at 28 studs out on the axes
	               (angles 0, 90, 180, 270), turning in alternate directions
	  spawn ring   radius 38, outside every sweeper's reach (21 to 35)
	  crown spots  the carousel, the four stand tops and the four sweeper
	               centres
	  clouds       y -30 (Hazard): falls respawn you

	Crown mode only, never a final.
]]

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)
local CrownZone = require(script.Parent.Parent.Util.CrownZone)

local C = Build.Colors

local GOLD = Color3.fromRGB(255, 205, 60)
local FLOOR = Color3.fromRGB(250, 236, 250)
local CAROUSEL = Color3.fromRGB(240, 120, 150)
local STAND_COLORS = {
	Color3.fromRGB(130, 200, 240),
	Color3.fromRGB(160, 230, 170),
	Color3.fromRGB(250, 200, 120),
	Color3.fromRGB(200, 170, 240),
}
local CLOUD = Color3.fromRGB(235, 240, 255)

local RADIUS = 7 -- crown zone radius
local FLOOR_RADIUS = 42
local CAROUSEL_TOP = 1.5
local STAND_OUT = 26
local STAND_SIZE = 12
local STAND_H = 3
local SWEEPER_OUT = 28
local SWEEPER_LENGTH = 14

local function polar(angleDeg: number, distance: number): (number, number)
	local a = math.rad(angleDeg)
	return math.cos(a) * distance, math.sin(a) * distance
end

-- Crown spots as { x, y, z } (y = the ground's top there).
local SPOTS = (function()
	local spots = { { 0, CAROUSEL_TOP, 0 } }
	for _, angle in { 45, 135, 225, 315 } do
		local x, z = polar(angle, STAND_OUT)
		table.insert(spots, { x, STAND_H, z })
	end
	for _, angle in { 0, 90, 180, 270 } do
		local x, z = polar(angle, SWEEPER_OUT)
		table.insert(spots, { x, 0, z })
	end
	return spots
end)()

local function build(model: Model, origin: Vector3)
	Build.disc(model, "Floor", origin + Vector3.new(0, -1, 0), FLOOR_RADIUS * 2, 2, FLOOR)
	Build.disc(model, "FloorTrim", origin + Vector3.new(0, -1.6, 0), FLOOR_RADIUS * 2 + 3, 1.6, C.edge)

	-- Carousel: a spinning disc resting on the floor (nothing stands on it
	-- above head height, so the floating crown stays clear).
	Obstacles.spinningDisc(model, origin + Vector3.new(0, CAROUSEL_TOP, 0), 20, 0.5, CAROUSEL)

	-- Four stands on the diagonals.
	for i, angle in { 45, 135, 225, 315 } do
		local x, z = polar(angle, STAND_OUT)
		Build.box(
			model,
			"Stand",
			origin + Vector3.new(x, STAND_H / 2, z),
			Vector3.new(STAND_SIZE, STAND_H, STAND_SIZE),
			STAND_COLORS[i]
		)
	end

	-- Four short sweepers on the axes, alternating direction.
	for i, angle in { 0, 90, 180, 270 } do
		local x, z = polar(angle, SWEEPER_OUT)
		local speed = if i % 2 == 0 then -1.1 else 1.1
		Obstacles.sweeper(model, origin + Vector3.new(x, 1.6, z), SWEEPER_LENGTH, speed, C.spinner)
	end

	Build.spawnRing(model, origin, 38, 24)
	local first = SPOTS[1]
	CrownZone.build(model, origin + Vector3.new(first[1], first[2], first[3]), RADIUS, GOLD)
	Build.sign(model, "CROWN CAROUSEL", origin + Vector3.new(0, 22, FLOOR_RADIUS + 6), origin, Vector2.new(32, 6))

	-- Cloud puffs below the rim (decoration only).
	for i = 0, 9 do
		local x, z = polar(i * 36 + 10, FLOOR_RADIUS + 2)
		local puff = Build.part(model, {
			Name = "CloudPuff",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(14, 14, 14),
			Position = origin + Vector3.new(x, -9, z),
			Color = CLOUD,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
		})
		puff.Material = Enum.Material.SmoothPlastic
	end

	Obstacles.hazardFloor(model, origin + Vector3.new(0, -30, 0), Vector2.new(180, 180), CLOUD)
end

return {
	id = "CrownCarousel",
	displayName = "Crown Carousel",
	mode = "Crown",
	description = "Hold the gold circle on the carousel, the stands and the spinning bars!",
	rounds = true,
	final = false,
	minPlayers = 2,
	weight = 0.9,
	timeLimit = 120,
	crownSpots = SPOTS,
	crownRadius = RADIUS,
	crownMoveEvery = 13,
	crownGoal = 14,
	-- AI contestants follow the gold circle (BotService gives Crown maps a
	-- plan that tracks the zone) and wander the floor before it appears.
	botArea = { x = 0, z = 0, radius = 36, margin = 4 },
	build = build,
}
