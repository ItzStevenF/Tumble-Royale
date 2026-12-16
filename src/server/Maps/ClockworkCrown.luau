--[[
	Clockwork Crown (Crown mode)
	============================
	The floor is a giant clock face floating in the sky, and its two hands
	are the obstacles. The short hour hand is LOW and slow: jump it. The
	long minute hand is HIGH, faster and turns the other way: dive under
	it. The gold crown circle hops between eight spots on the face; stand
	in it to fill your crown time (GameModes/Crown.luau). The outer spots
	sit under the minute hand's sweep only, the inner ones under both.

	Layout (relative to the map origin, the clock's centre):
	  face         disc 84 across, top at y 0, with a rim; 12 hour marks
	               (flat, scenery) at radius 37
	  hour hand    50 long round the centre, centre y 1.6 (jump it),
	               0.35 rad/s
	  minute hand  76 long round the centre, centre y 4.9 (bottom 4.1:
	               dive under it), 0.8 rad/s the other way. The hands are
	               at different heights so they cross without touching
	  crown spots  4 at radius 32 (12, 3, 6 and 9 o'clock) and 4 at
	               radius 17 on the diagonals
	  spawn ring   radius 27
	  sky          y -30 (Hazard): falls respawn you

	Crown mode only, never a final.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tags = require(ReplicatedStorage.Shared.Tags)

local Build = require(script.Parent.Parent.Util.Build)
local CrownZone = require(script.Parent.Parent.Util.CrownZone)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local GOLD = Color3.fromRGB(255, 205, 60)
local FACE = Color3.fromRGB(250, 246, 232)
local RIM = Color3.fromRGB(180, 140, 70)
local MARK = Color3.fromRGB(60, 50, 80)
local HOUR = Color3.fromRGB(70, 60, 90)
local MINUTE = Color3.fromRGB(230, 80, 90)
local GEAR = Color3.fromRGB(200, 170, 100)
local SKY = Color3.fromRGB(150, 200, 255)

local RADIUS = 6 -- crown zone radius
local FACE_RADIUS = 42

local function polar(angleDeg: number, distance: number): (number, number)
	local a = math.rad(angleDeg)
	return math.cos(a) * distance, math.sin(a) * distance
end

-- Crown spots as { x, y, z } (y = the ground's top there).
local SPOTS = (function()
	local spots = {}
	for _, angle in { 90, 0, 270, 180 } do
		local x, z = polar(angle, 32)
		table.insert(spots, { x, 0, z })
	end
	for _, angle in { 45, 135, 225, 315 } do
		local x, z = polar(angle, 17)
		table.insert(spots, { x, 0, z })
	end
	return spots
end)()

-- A clock hand: a spinning bar round the centre that knocks you back.
-- `yaw` is its starting angle; 7.5 degrees puts it between two spawns.
local function hand(model: Model, origin: Vector3, name: string, length: number, y: number, color: Color3, force: number, up: number, yaw: number)
	Build.part(model, {
		Name = name,
		Anchored = false,
		Size = Vector3.new(length, 1.6, 1.6),
		CFrame = CFrame.new(origin + Vector3.new(0, y, 0)) * CFrame.Angles(0, math.rad(yaw), 0),
		Color = color,
		Tags = { Tags.Spinner, Tags.Knockback },
		Attributes = { Speed = 0, Axis = "Y", Force = force, Up = up },
	})
end

local function build(model: Model, origin: Vector3)
	Build.disc(model, "ClockRim", origin + Vector3.new(0, -1.1, 0), FACE_RADIUS * 2 + 3, 2.2, RIM)
	Build.disc(model, "ClockFace", origin + Vector3.new(0, -1, 0), FACE_RADIUS * 2, 2, FACE)
	-- Hour marks (flat, nothing to trip on). Twelve o'clock is +Z.
	for hour = 0, 11 do
		local angle = 90 - hour * 30
		local x, z = polar(angle, 37)
		local big = hour % 3 == 0
		Build.part(model, {
			Name = "HourMark",
			Size = if big then Vector3.new(2, 0.1, 6) else Vector3.new(1.2, 0.1, 4),
			CFrame = CFrame.new(origin + Vector3.new(x, 0.05, z)) * CFrame.Angles(0, math.rad(90 - angle), 0),
			Color = MARK,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
		})
	end

	-- The hands (still until GO; start() sets their speeds).
	hand(model, origin, "HourHand", 50, 1.6, HOUR, 50, 24, 7.5)
	hand(model, origin, "MinuteHand", 76, 4.9, MINUTE, 60, 14, 97.5)
	Build.part(model, {
		Name = "Hub",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(7, 4, 4),
		CFrame = CFrame.new(origin + Vector3.new(0, 3.5, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = GOLD,
		CanCollide = false,
	})

	Build.spawnRing(model, origin, 27, 24)
	local first = SPOTS[1]
	CrownZone.build(model, origin + Vector3.new(first[1], first[2], first[3]), RADIUS, GOLD)
	Build.sign(model, "CLOCKWORK CROWN", origin + Vector3.new(0, 22, FACE_RADIUS + 8), origin, Vector2.new(32, 6))
	Build.sign(model, "JUMP the short hand, DIVE under the long one", origin + Vector3.new(0, 16.5, FACE_RADIUS + 8), origin, Vector2.new(40, 3))

	-- Big gears behind the clock (scenery, standing on edge).
	for i, g in { { x = -30, size = 30 }, { x = 26, size = 22 }, { x = 2, size = 16 } } do
		Build.part(model, {
			Name = "Gear",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(2, g.size, g.size),
			CFrame = CFrame.new(origin + Vector3.new(g.x, g.size / 2 - 6 + i * 2, -FACE_RADIUS - 10)) * CFrame.Angles(0, math.rad(90), 0),
			Color = GEAR,
			Material = Enum.Material.Metal,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
		})
	end

	Obstacles.hazardFloor(model, origin + Vector3.new(0, -30, 0), Vector2.new(200, 200), SKY)
end

local function start(loaded, _ctx)
	local hour = loaded.model:FindFirstChild("HourHand") :: BasePart
	local minute = loaded.model:FindFirstChild("MinuteHand") :: BasePart
	hour:SetAttribute("Speed", 0.35)
	minute:SetAttribute("Speed", -0.8)
	return {}
end

return {
	id = "ClockworkCrown",
	displayName = "Clockwork Crown",
	mode = "Crown",
	description = "Hold the gold circle on a giant clock: jump the hour hand, dive under the minute hand!",
	rounds = true,
	final = false,
	minPlayers = 2,
	weight = 0.9,
	timeLimit = 120,
	crownSpots = SPOTS,
	crownRadius = RADIUS,
	crownMoveEvery = 12,
	crownGoal = 15,
	-- AI contestants follow the gold circle (crown plan) and hop or duck
	-- the hands with their usual reflexes.
	botArea = { x = 0, z = 0, radius = 34, margin = 4 },
	build = build,
	start = start,
}
