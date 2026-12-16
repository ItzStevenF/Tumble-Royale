--[[
	Weathervane Hill (Survival, can be the final)
	=============================================
	A round, grassy hilltop with no fence and the sea far below. Gusts of
	wind sweep across it, each from a new compass direction, and each a
	little stronger than the last. Last ones standing on the hill win.

	What makes it different from the other Survival maps: nothing
	breaks or falls. The danger is being blown off, and the fix is your
	own footwork: walk into the wind, or put a stone wall or a boulder
	between you and the edge, since the wind pushes you into it.

	How a gust goes (shared/GustLogic.luau, tested in Lune):
	  6 s calm at the start, then over and over:
	  warn 2 s  the weathervane on the pole swings round to point the way
	            the next gust will blow, and its lamp turns amber
	  blow 4 s  the wind blows that way; lamp red. First gust 6 studs/s,
	            +1.2 each gust, never above 15 (players walk at 16, so
	            you can always hold your ground by walking into it)
	  calm 3 s  lamp green
	  Two gusts in a row never blow the same way.

	Layout (relative to the map origin, the hilltop's centre):
	  hill       a disc 64 across, top at y 0, no fence
	  walls      six stone walls 8 long, 4 high, 2 thick, at radius 14,
	             each lying across the line to the centre (angles 30, 90,
	             ... 330)
	  boulders   four, 5 across and 4 high, at radius 24 (angles 0, 90,
	             180, 270)
	  vane       a pole 1.5 across and 14 high in the middle, with the
	             turning arrow and the lamp on top (arrow and lamp don't
	             collide)
	  wind       one WindZone box 90 x 20 x 90 over the whole hill
	  spawns     a ring of 18, radius 19, facing in
	  sea        Hazard at y -20

	Bots wander the hill and feel the same wind as players (WindZone is
	"client + bots"). They don't aim for shelter, so some will blow off;
	that is believable, not cheating.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GustLogic = require(ReplicatedStorage.Shared.GustLogic)
local Tags = require(ReplicatedStorage.Shared.Tags)

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local GRASS = Color3.fromRGB(110, 180, 80)
local CLIFF = Color3.fromRGB(120, 105, 85)
local STONE = Color3.fromRGB(150, 150, 140)
local POLE = Color3.fromRGB(60, 60, 70)
local VANE = Color3.fromRGB(230, 180, 60)
local HAZE = Color3.fromRGB(220, 235, 255)
local SEA = Color3.fromRGB(40, 100, 160)

local LAMP_CALM = Color3.fromRGB(90, 220, 110)
local LAMP_WARN = Color3.fromRGB(255, 185, 40)
local LAMP_BLOW = Color3.fromRGB(240, 60, 50)

local HILL_DIAMETER = 64
local POLE_HEIGHT = 14
local VANE_Y = POLE_HEIGHT + 1.5

local function polar(angleDeg: number, distance: number): (number, number)
	local a = math.rad(angleDeg)
	return math.cos(a) * distance, math.sin(a) * distance
end

local function build(model: Model, origin: Vector3)
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z)
	end

	local hill = Build.disc(model, "Hilltop", at(0, -1, 0), HILL_DIAMETER, 2, GRASS)
	hill.Material = Enum.Material.Grass
	-- Cliff skirt under the grass (scenery; you can't reach it).
	local cliff = Build.disc(model, "Cliff", at(0, -8, 0), HILL_DIAMETER - 4, 12, CLIFF)
	cliff.Material = Enum.Material.Rock

	-- Stone walls: windbreaks lying across the line to the middle.
	for k = 0, 5 do
		local angle = 30 + k * 60
		local x, z = polar(angle, 14)
		local wall = Build.box(model, "StoneWall" .. (k + 1), at(x, 2, z), Vector3.new(2, 4, 8), STONE)
		-- Local X (the 2-thick side) points at the middle.
		wall.CFrame = CFrame.new(wall.Position) * CFrame.Angles(0, -math.rad(angle), 0)
		wall.Material = Enum.Material.Cobblestone
	end

	-- Boulders out near the edge: the last shelter before the drop.
	for k = 0, 3 do
		local x, z = polar(k * 90, 24)
		local boulder = Build.disc(model, "Boulder" .. (k + 1), at(x, 2, z), 5, 4, STONE)
		boulder.Material = Enum.Material.Slate
	end

	-- The weathervane: a pole, a lamp and a turning arrow.
	local pole = Build.disc(model, "VanePole", at(0, POLE_HEIGHT / 2, 0), 1.5, POLE_HEIGHT, POLE)
	pole.Material = Enum.Material.Metal
	Build.part(model, {
		Name = "VaneLamp",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(2, 2, 2),
		Position = at(0, POLE_HEIGHT + 0.2, 0),
		Color = LAMP_CALM,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
	local arrow = Instance.new("Model")
	arrow.Name = "VaneArrow"
	local center = at(0, VANE_Y, 0)
	-- Built pointing along -Z (the way CFrame.lookAt faces), so the arrow
	-- head points the way the wind will blow.
	local function vanePart(name: string, offset: Vector3, size: Vector3)
		Build.part(arrow, {
			Name = name,
			Size = size,
			Position = center + offset,
			Color = VANE,
			Material = Enum.Material.Metal,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
		})
	end
	vanePart("Shaft", Vector3.zero, Vector3.new(0.4, 0.4, 8))
	vanePart("Head", Vector3.new(0, 0, -4.4), Vector3.new(1.6, 0.4, 1.2))
	vanePart("Tail", Vector3.new(0, 0, 3.8), Vector3.new(0.2, 2, 1.6))
	arrow.WorldPivot = CFrame.new(center)
	arrow.Parent = model

	Build.part(model, {
		Name = "Gale",
		Size = Vector3.new(90, 20, 90),
		Position = at(0, 8, 0),
		Color = HAZE,
		Transparency = 0.96,
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		CollisionGroup = "Zones",
		Tags = { Tags.WindZone },
		Attributes = { Direction = Vector3.xAxis, Strength = 0 },
	})

	Build.spawnRing(model, origin, 19, 18)
	Build.sign(model, "WEATHERVANE HILL", at(0, 10, -36), at(0, 10, 0), Vector2.new(28, 6))

	Obstacles.hazardFloor(model, at(0, -20, 0), Vector2.new(200, 200), SEA)
end

local function start(loaded, _ctx)
	local model: Model = loaded.model
	local zone = model:FindFirstChild("Gale") :: BasePart?
	local lamp = model:FindFirstChild("VaneLamp") :: BasePart?
	local arrow = model:FindFirstChild("VaneArrow") :: Model?
	local center = if arrow then arrow.WorldPivot.Position else Vector3.zero
	local seed = math.random(0, 7)
	local heading = 0 -- the arrow's current angle (radians, about Y)
	local elapsed = 0

	return {
		update = function(dt: number)
			elapsed += dt
			local state, index, strength = GustLogic.at(elapsed)
			local direction = GustLogic.direction(math.max(index, 1), seed)

			if zone then
				zone:SetAttribute("Direction", direction)
				zone:SetAttribute("Strength", strength)
			end
			if lamp then
				lamp.Color = if state == "blow" then LAMP_BLOW elseif state == "warn" then LAMP_WARN else LAMP_CALM
			end

			-- Swing the arrow towards the coming gust (it points where the
			-- wind will push you), easing round over about a second.
			if arrow and (state ~= "calm" or index == 0) then
				local target = math.atan2(-direction.X, -direction.Z)
				local diff = (target - heading + math.pi) % (2 * math.pi) - math.pi
				heading += diff * math.min(1, dt * 4)
				arrow:PivotTo(CFrame.new(center) * CFrame.Angles(0, heading, 0))
			end
		end,
		cleanup = function()
			if zone then
				zone:SetAttribute("Strength", 0)
			end
		end,
	}
end

return {
	id = "WeathervaneHill",
	displayName = "Weathervane Hill",
	mode = "Survival",
	description = "Gusts sweep the hilltop from a new direction every time! Watch the weathervane, brace yourself and don't get blown off.",
	rounds = true,
	final = true,
	minPlayers = 1,
	weight = 1,
	timeLimit = 90,
	-- AI contestants wander the hilltop and feel the same wind.
	botArea = { x = 0, z = 0, radius = 22, margin = 3 },
	botKeepMoving = true,
	build = build,
	start = start,
}
