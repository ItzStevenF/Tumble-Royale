--[[
	Crown Rush (Crown mode)
	=======================
	A round island with three low terraces, a sweeper in the middle and
	bumpers around it. A glowing gold circle with a floating crown above it
	hops between seven spots. Stand in it to fill your crown time; the
	first to reach the goal qualify (GameModes/Crown.luau).

	Layout (relative to the map origin, the island's centre):
	  island         90 across, top at y 0, slime below
	  terraces       18 x 18, 3 high, at 26 studs out (angles 90, 210, 330)
	  sweeper        34 long at the centre; bumpers at 22 studs out
	                 (angles 30, 150, 270), between the terraces
	  spawn ring     radius 38
	  crown spots    the centre, the three terrace tops, and three floor
	                 spots 31 out at angles 30, 150, 270 (behind the bumpers)
]]

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local C = Build.Colors

local GOLD = Color3.fromRGB(255, 205, 60)
local RADIUS = 7 -- crown zone radius
local TERRACE_OUT = 26
local TERRACE_SIZE = 18
local TERRACE_H = 3

local function polar(angleDeg: number, distance: number): (number, number)
	local a = math.rad(angleDeg)
	return math.cos(a) * distance, math.sin(a) * distance
end

-- Crown spots as { x, y, z } (y = ground top there).
local SPOTS = (function()
	local spots = { { 0, 0, 0 } }
	for _, angle in { 90, 210, 330 } do
		local x, z = polar(angle, TERRACE_OUT)
		table.insert(spots, { x, TERRACE_H, z })
	end
	for _, angle in { 30, 150, 270 } do
		local x, z = polar(angle, 31)
		table.insert(spots, { x, 0, z })
	end
	return spots
end)()

-- The zone: a flat glowing ring, a faint column of light and a crown
-- floating above. Nothing in it collides, touches or blocks raycasts.
local function crownZone(model: Model, origin: Vector3)
	local zone = Instance.new("Model")
	zone.Name = "CrownZone"
	local upright = CFrame.Angles(0, 0, math.rad(90)) -- cylinder axis -> Y
	local function ghost(props)
		props.CanCollide = false
		props.CanTouch = false
		props.CanQuery = false
		props.CastShadow = false
		props.Material = Enum.Material.Neon
		props.Color = props.Color or GOLD
		props.Attributes = { BaseTransparency = props.Transparency }
		return Build.part(zone, props)
	end
	local ring = ghost({
		Name = "Ring",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.3, RADIUS * 2, RADIUS * 2),
		CFrame = CFrame.new(origin) * upright,
		Transparency = 0.35,
	})
	ghost({
		Name = "Beam",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(36, RADIUS * 2, RADIUS * 2),
		CFrame = CFrame.new(origin + Vector3.new(0, 18, 0)) * upright,
		Transparency = 0.9,
	})
	-- Floating crown: a band and five gold balls.
	local crownAt = origin + Vector3.new(0, 13, 0)
	ghost({
		Name = "CrownBand",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1.4, 4, 4),
		CFrame = CFrame.new(crownAt) * upright,
		Transparency = 0,
	})
	for i = 1, 5 do
		local x, z = polar(i * 72, 1.7)
		ghost({
			Name = "CrownPoint",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(0.9, 0.9, 0.9),
			Position = crownAt + Vector3.new(x, 1.2, z),
			Color = Color3.fromRGB(255, 120, 160),
			Transparency = 0,
		})
	end
	zone.PrimaryPart = ring
	zone.Parent = model
end

local function build(model: Model, origin: Vector3)
	Build.disc(model, "Island", origin + Vector3.new(0, -1, 0), 90, 2, C.floor)
	-- Edge trim (a slightly wider, lower ring) so the island reads as round.
	Build.disc(model, "IslandTrim", origin + Vector3.new(0, -1.6, 0), 93, 1.6, C.edge)

	for i, angle in { 90, 210, 330 } do
		local x, z = polar(angle, TERRACE_OUT)
		Build.box(
			model,
			"Terrace",
			origin + Vector3.new(x, TERRACE_H / 2, z),
			Vector3.new(TERRACE_SIZE, TERRACE_H, TERRACE_SIZE),
			({ C.peach, C.sky, C.mint })[i]
		)
	end

	Obstacles.sweeper(model, origin + Vector3.new(0, 1.6, 0), 34, 0.8, C.spinner)
	for _, angle in { 30, 150, 270 } do
		local x, z = polar(angle, 22)
		Obstacles.bumper(model, origin + Vector3.new(x, 0, z), 5, 4, 45)
	end

	Build.spawnRing(model, origin, 38, 24)
	crownZone(model, origin + Vector3.new(0, 0, 0))
	Build.sign(model, "CROWN RUSH", origin + Vector3.new(0, 22, 50), origin, Vector2.new(28, 6))

	Obstacles.hazardFloor(model, origin + Vector3.new(0, -30, 0), Vector2.new(170, 170))
end

return {
	id = "CrownRush",
	displayName = "Crown Rush",
	mode = "Crown",
	description = "Stand in the gold circle to fill your crown time. It keeps moving!",
	rounds = true,
	final = false,
	minPlayers = 2,
	weight = 0.9,
	timeLimit = 120,
	crownSpots = SPOTS,
	crownRadius = RADIUS,
	crownMoveEvery = 14,
	crownGoal = 15,
	-- AI contestants follow the gold circle (BotService gives Crown maps a
	-- plan that tracks the zone) and wander the island before it appears.
	botArea = { x = 0, z = 0, radius = 38, margin = 4 },
	build = build,
}
