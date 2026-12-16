--[[
	Lighthouse Isle (crown)
	=======================
	The fourth Crown map (GameModes/Crown.luau): a round sandy island with
	a lighthouse in the middle. The gold crown circle hops between the
	beach and three flat rocks; stand in it to fill your crown time.

	The tide: a low wave rolls right across the island and back, all the
	time, knocking over anyone it hits. Jump it as it passes, or stand on a
	rock, which is just higher than the wave. When the circle is on a rock
	everyone crowds up there; when it's on the beach you have to deal
	with the wave.

	Layout (relative to the map origin, the island's centre):
	  island    sand disc 84 across, top at y 0
	  lighthouse in the middle, 10 across and 30 high (solid), with a
	            lamp beam turning at the top (scenery)
	  rocks     three flat rocks 14 across, top at y 2.5 (one hop up), at
	            radius 22, angles 30, 150 and 270
	  wave      a 2-high, 4-thick wall of water 92 long that sweeps along x
	            from one side of the island to the other and back every
	            14 s (MovingPlatform + Knockback). It doesn't collide, so
	            it passes through the rocks (below their tops) and the
	            lighthouse; it knocks you by overlap, like every Knockback.
	  crown     6 spots: one on each rock, three on the beach at radius
	            32 between them
	  spawns    a ring of 24, radius 35
	  sea       y -6 (Hazard): a fall respawns you

	Bots follow the gold circle once they notice it moved (crown plan),
	hop up onto the rocks, and jump the wave with their usual reflexes.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tags = require(ReplicatedStorage.Shared.Tags)

local CrownZone = require(script.Parent.Parent.Util.CrownZone)
local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local SAND = Color3.fromRGB(235, 215, 160)
local ROCK = Color3.fromRGB(130, 125, 120)
local TOWER = Color3.fromRGB(240, 240, 235)
local STRIPE = Color3.fromRGB(210, 60, 60)
local LAMP = Color3.fromRGB(255, 240, 160)
local WAVE = Color3.fromRGB(170, 220, 245)
local SEA = Color3.fromRGB(40, 110, 170)
local GOLD = Color3.fromRGB(255, 205, 60)

local RADIUS = 5 -- crown zone radius
local ISLAND = 84
local ROCK_TOP = 2.5
local ROCK_ANGLES = { 30, 150, 270 }
local BEACH_ANGLES = { 90, 210, 330 }
local BEAM_SPEED = 0.6 -- radians per second

local function polar(angleDeg: number, distance: number): (number, number)
	local a = math.rad(angleDeg)
	return math.cos(a) * distance, math.sin(a) * distance
end

-- Crown spots as { x, y, z } (y = the ground's top there).
local SPOTS = (function()
	local spots = {}
	for i = 1, 3 do
		local x, z = polar(ROCK_ANGLES[i], 22)
		table.insert(spots, { x, ROCK_TOP, z })
		x, z = polar(BEACH_ANGLES[i], 32)
		table.insert(spots, { x, 0, z })
	end
	return spots
end)()

local function build(model: Model, origin: Vector3)
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z)
	end

	local sand = Build.disc(model, "Island", at(0, -1, 0), ISLAND, 2, SAND)
	sand.Material = Enum.Material.Sand

	-- The lighthouse: a striped tower with a lamp room and a turning beam.
	Build.disc(model, "Tower", at(0, 15, 0), 10, 30, TOWER)
	for _, y in { 6, 16, 26 } do
		local band = Build.disc(model, "Stripe", at(0, y, 0), 10.4, 3, STRIPE)
		band.CanCollide = false
	end
	local lamp = Build.disc(model, "LampRoom", at(0, 32, 0), 7, 4, LAMP)
	lamp.Material = Enum.Material.Neon
	local beam = Build.box(model, "Beam", at(0, 32, 0), Vector3.new(60, 1.5, 1.5), LAMP)
	beam.Material = Enum.Material.Neon
	beam.Transparency = 0.4
	beam.CanCollide = false
	beam.CanQuery = false
	beam.CanTouch = false

	-- Flat rocks, one hop up.
	for i, angle in ROCK_ANGLES do
		local x, z = polar(angle, 22)
		local rock = Build.disc(model, "Rock" .. i, at(x, ROCK_TOP / 2 - 0.5, z), 14, ROCK_TOP + 1, ROCK)
		rock.Material = Enum.Material.Slate
	end

	-- The tide: a low wall of water sweeping along x.
	-- It doesn't collide (it's unanchored and has to pass through the
	-- lighthouse and the rocks); knockback works by overlap, not contact.
	local wave = Obstacles.movingWall(model, at(0, 1.1, 0), Vector3.new(4, 2, ISLAND + 8), ISLAND, 14, 0)
	wave.Name = "Wave"
	wave.CanCollide = false
	wave.Color = WAVE
	wave.Material = Enum.Material.Glass
	wave.Transparency = 0.25
	wave:AddTag(Tags.Knockback)
	wave:SetAttribute("Force", 35)
	wave:SetAttribute("Up", 14)

	local first = SPOTS[1]
	CrownZone.build(model, origin + Vector3.new(first[1], first[2], first[3]), RADIUS, GOLD)

	Build.spawnRing(model, origin, 35, 24)
	Build.sign(model, "LIGHTHOUSE ISLE", at(0, 14, ISLAND / 2 + 4), at(0, 14, 0), Vector2.new(28, 6))

	Obstacles.hazardFloor(model, at(0, -6, 0), Vector2.new(200, 200), SEA)
end

-- Turn the lighthouse beam (scenery).
local function start(loaded, _ctx)
	local beam = loaded.model:FindFirstChild("Beam") :: BasePart?
	if not beam then
		return {}
	end
	local centre = beam.Position
	local angle = 0
	return {
		update = function(dt: number)
			angle += dt * BEAM_SPEED
			beam.CFrame = CFrame.new(centre) * CFrame.Angles(0, angle, 0)
		end,
	}
end

return {
	id = "LighthouseIsle",
	displayName = "Lighthouse Isle",
	mode = "Crown",
	description = "Hold the gold circle on a tiny island. Jump the wave, or wait it out on a rock!",
	rounds = true,
	final = false,
	minPlayers = 2,
	weight = 0.9,
	timeLimit = 120,
	crownSpots = SPOTS,
	crownRadius = RADIUS,
	crownMoveEvery = 12,
	crownGoal = 15,
	-- AI contestants follow the gold circle (crown plan), hop onto the
	-- rocks and jump the wave with their usual reflexes.
	botArea = { x = 0, z = 0, radius = 36, margin = 4 },
	build = build,
	start = start,
}
