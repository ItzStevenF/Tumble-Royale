--[[
	Raft Riot (survival)
	====================
	Seven wooden rafts rock on a choppy lake. Each raft tips its own way
	(tag `Tilter`), and a wind sweeps across the water, changing direction
	every few seconds. Lanterns on the shore show where the next gust will
	come from. Fall in and you're out.

	Layout (relative to the map origin, the middle raft's centre):
	  middle raft   18 x 18, top at y 0, rocks gently
	  outer rafts   six, 14 x 14, 22 out at angles 0, 60 ... 300, each
	                turned to face the middle; gaps of about 3 to 6 studs
	  spawns        four on each outer raft (24)
	  wind          one WindZone over the whole lake. It blows along X,
	                rests, blows along Z, rests, flipping sides as it goes
	                (WindLogic.cross on alternating axes)
	  lanterns      four on posts at the shore (east, west, north, south):
	                the one the next gust comes from glows amber while it
	                is about to blow and blue while it blows
	  lake          y -10 (Hazard: touching it knocks you out)

	Bots feel the wind and the rocking exactly as players do; they wander
	the rafts and jump the gaps.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tags = require(ReplicatedStorage.Shared.Tags)
local WindLogic = require(ReplicatedStorage.Shared.WindLogic)

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local C = Build.Colors

local WOOD = { Color3.fromRGB(170, 120, 70), Color3.fromRGB(150, 105, 60) }
local LAKE = Color3.fromRGB(50, 130, 180)
local LAMP_OFF = Color3.fromRGB(80, 80, 90)
local LAMP_WARN = Color3.fromRGB(255, 180, 60)
local LAMP_ON = Color3.fromRGB(110, 200, 255)

local THICK = 1.5
local MIDDLE_SIZE = 18
local OUTER_SIZE = 14
local OUTER_OUT = 22
local SHORE = 40 -- distance to the shore lanterns

-- Wind timing (seconds). One cycle blows one way, rests, blows the other
-- way, rests; after each full cycle the wind switches between X and Z.
local WIND_CYCLE = 9
local WIND_PAUSE = 2.5
local WIND_WARN = 1.2
local WIND_STRENGTH = 9

local LANTERNS = {
	{ name = "LanternEast", dir = Vector3.new(1, 0, 0) },
	{ name = "LanternWest", dir = Vector3.new(-1, 0, 0) },
	{ name = "LanternNorth", dir = Vector3.new(0, 0, 1) },
	{ name = "LanternSouth", dir = Vector3.new(0, 0, -1) },
}

local function raft(model: Model, name: string, center: Vector3, size: number, facing: Vector3, tilt: { [string]: any }, color: Color3)
	return Build.part(model, {
		Name = name,
		Anchored = false,
		Size = Vector3.new(size, THICK, size),
		CFrame = CFrame.lookAlong(center - Vector3.new(0, THICK / 2, 0), facing),
		Color = color,
		Material = Enum.Material.WoodPlanks,
		Tags = { Tags.Tilter },
		Attributes = tilt,
	})
end

local function build(model: Model, origin: Vector3)
	raft(model, "MiddleRaft", origin, MIDDLE_SIZE, Vector3.zAxis, { Axis = "X", Amplitude = 6, Period = 6, Phase = 0 }, WOOD[1])

	local spawns = Instance.new("Folder")
	spawns.Name = "Spawns"
	for i = 0, 5 do
		local a = math.rad(i * 60)
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local center = origin + out * OUTER_OUT
		local tilt = {
			Axis = if i % 2 == 0 then "X" else "Z",
			Amplitude = 9,
			Period = 4.5 + (i % 3) * 0.6,
			Phase = i / 6,
		}
		raft(model, "OuterRaft" .. (i + 1), center, OUTER_SIZE, out, tilt, WOOD[i % 2 + 1])
		-- Four spawn markers on this raft, facing the middle.
		local side = Vector3.new(-out.Z, 0, out.X)
		for _, offset in { side * 3.5 + out * 3, side * -3.5 + out * 3, side * 3.5 - out * 2, side * -3.5 - out * 2 } do
			local marker = Instance.new("Part")
			marker.Name = string.format("Spawn%02d", #spawns:GetChildren() + 1)
			marker.Anchored = true
			marker.CanCollide = false
			marker.CanQuery = false
			marker.CanTouch = false
			marker.Transparency = 1
			marker.Size = Vector3.new(2, 1, 2)
			local p = center + offset
			marker.CFrame = CFrame.lookAt(p, Vector3.new(origin.X, p.Y, origin.Z))
			marker.Parent = spawns
		end
	end
	spawns.Parent = model

	-- Wind over the whole lake.
	Build.part(model, {
		Name = "LakeWind",
		Size = Vector3.new(SHORE * 2, 24, SHORE * 2),
		Position = origin + Vector3.new(0, 8, 0),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		CollisionGroup = "Zones",
		Tags = { Tags.WindZone },
		Attributes = { Direction = Vector3.xAxis, Strength = 0 },
	})

	-- Shore lanterns on posts.
	for _, lantern in LANTERNS do
		local p = origin + lantern.dir * SHORE
		Build.box(model, "LanternPost", p + Vector3.new(0, -2, 0), Vector3.new(1.5, 20, 1.5), C.edge)
		Build.part(model, {
			Name = lantern.name,
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(4, 4, 4),
			Position = p + Vector3.new(0, 10, 0),
			Color = LAMP_OFF,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
		})
	end

	Build.sign(model, "RAFT RIOT", origin + Vector3.new(0, 18, -(SHORE + 4)), origin, Vector2.new(24, 6))
	Obstacles.hazardFloor(model, origin + Vector3.new(0, -10, 0), Vector2.new(SHORE * 2 + 40, SHORE * 2 + 40), LAKE)
end

-- Which way the wind blows (or will blow next) at time t: a flat unit
-- vector, whether it is blowing, and whether it is about to.
local function windAt(t: number): (Vector3, boolean, boolean)
	local side, on, warning = WindLogic.cross(t, WIND_CYCLE, WIND_PAUSE, WIND_WARN)
	-- While resting, look ahead to the next gust: the rest at the end of a
	-- cycle is followed by a gust on the other axis.
	local axisTime = if on then t else t + WIND_PAUSE
	local alongZ = math.floor(axisTime / WIND_CYCLE) % 2 == 1
	local direction = if alongZ then Vector3.new(0, 0, side) else Vector3.new(side, 0, 0)
	return direction, on, warning
end

local function start(loaded, _ctx)
	local model: Model = loaded.model
	local zone = model:FindFirstChild("LakeWind") :: BasePart?
	local lamps = {}
	for _, lantern in LANTERNS do
		local part = model:FindFirstChild(lantern.name)
		if part then
			table.insert(lamps, { part = part, dir = lantern.dir })
		end
	end
	local elapsed = 0
	return {
		update = function(dt: number)
			elapsed += dt
			local direction, on, warning = windAt(elapsed)
			if zone then
				if zone:GetAttribute("Direction") ~= direction then
					zone:SetAttribute("Direction", direction)
				end
				local strength = if on then WIND_STRENGTH else 0
				if zone:GetAttribute("Strength") ~= strength then
					zone:SetAttribute("Strength", strength)
				end
			end
			-- The lantern on the side the wind comes FROM lights up.
			for _, lamp in lamps do
				local upwind = lamp.dir:Dot(direction) < -0.5
				local color = if upwind and on then LAMP_ON elseif upwind and warning then LAMP_WARN else LAMP_OFF
				if lamp.part.Color ~= color then
					lamp.part.Color = color
				end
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
	id = "RaftRiot",
	displayName = "Raft Riot",
	mode = "Survival",
	description = "Rocking rafts and a shifting wind. Stay out of the lake!",
	rounds = true,
	final = true,
	minPlayers = 1,
	weight = 0.9,
	timeLimit = 120,
	-- AI contestants wander the rafts (wander points over water are
	-- skipped because there is no ground there) and jump the gaps.
	botArea = { x = 0, z = 0, radius = 26, margin = 3 },
	build = build,
	start = start,
}
