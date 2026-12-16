--[[
	Wind Tunnel (race)
	==================
	A breezy sky course. Big fans switch on and off; read their lights and
	time your run between gusts.

	Layout (relative to the map origin, players run toward +Z):
	  z -16..18    start plaza
	  Breezeway    z 18..74: an 18-wide bridge with no rails. Three crosswind
	               stretches (z 20..32, 38..50, 56..68) where fans on both
	               sides take turns blowing; calm pockets between them have
	               short side rails to catch your breath
	  z  74..84    platform, checkpoint 1 at z 79
	  Headwind Steps z 84..141: five 16-wide steps with 3-stud gaps, under a
	               headwind that rests, then gusts hard enough to shorten a
	               jump. A ceiling fan at the far end shows when it's coming
	  z 141..153   platform, checkpoint 2 at z 147
	  Turnabout    z 153..201: a round 44-across floor with no rim. The wind
	               over it turns slowly in a full circle; a floating arrow
	               overhead shows where it's blowing
	  z 201..215   finish plaza, finish line at z 207
	  Slime (Hazard) at y -16 under everything.

	Wind uses the standard `WindZone` tag: a box with Direction (world
	Vector3) and Strength (drift in studs/s; run speed is about 23).
	start() changes those attributes over time using WindLogic. Players'
	clients and server-side bots (BotBody.windDrift) both read them every
	frame, so everyone feels the same gust at the same moment.

	Fan lights: grey = idle, amber = about to blow, sky blue = blowing.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Tags = require(ReplicatedStorage.Shared.Tags)
local WindLogic = require(ReplicatedStorage.Shared.WindLogic)

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local C = Build.Colors

local HOUSING = Color3.fromRGB(80, 90, 120)
local BLADE = Color3.fromRGB(235, 240, 250)
local LIGHT_IDLE = Color3.fromRGB(120, 120, 130)
local LIGHT_WARN = Color3.fromRGB(255, 185, 60)
local LIGHT_ON = Color3.fromRGB(110, 210, 255)
local HAZE = Color3.fromRGB(200, 235, 255)

-- Breezeway: crosswind stretches and their timing offsets.
local BRIDGE_WIDTH = 18
local CROSS = {
	{ z = 26, phase = 0 },
	{ z = 44, phase = 2.3 },
	{ z = 62, phase = 4.6 },
}
local CROSS_CYCLE = 7 -- blow one way, rest, blow the other way, rest
local CROSS_PAUSE = 1.2
local CROSS_WARN = 0.8
local CROSS_STRENGTH = 12

-- Headwind Steps.
local STEP_ZS = { 88.5, 100.5, 112.5, 124.5, 136.5 } -- each 9 long, 3-stud gaps
local HEAD_CALM = 2.4
local HEAD_BLOW = 2.8
local HEAD_RAMP = 0.6
local HEAD_STRENGTH = 16

-- Turnabout.
local TURN_Z = 177
local TURN_DIAMETER = 44
local TURN_PERIOD = 14
local TURN_STRENGTH = 9

-- An invisible-ish wind box. A faint haze shows where the wind is.
local function windZone(model: Model, name: string, center: Vector3, size: Vector3, direction: Vector3): BasePart
	return Build.part(model, {
		Name = name,
		Size = size,
		Position = center,
		Color = HAZE,
		Transparency = 0.93,
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		CollisionGroup = "Zones",
		Tags = { Tags.WindZone },
		Attributes = { Direction = direction, Strength = 0 },
	})
end

-- A fan: round housing, a ring light and two crossed blades (decoration,
-- nothing here collides with players). `facing` is the way it blows.
local function fan(model: Model, name: string, center: Vector3, facing: Vector3, diameter: number): Model
	local holder = Instance.new("Model")
	holder.Name = name
	holder.Parent = model
	-- Cylinders run along their local X axis; point that axis along `facing`.
	local look = CFrame.lookAt(center, center + facing) * CFrame.Angles(0, math.rad(90), 0)
	Build.part(holder, {
		Name = "Housing",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(2, diameter, diameter),
		CFrame = look * CFrame.new(-1, 0, 0),
		Color = HOUSING,
		Material = Enum.Material.Metal,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
	Build.part(holder, {
		Name = "Light",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.4, diameter + 1, diameter + 1),
		CFrame = look * CFrame.new(-1.6, 0, 0),
		Color = LIGHT_IDLE,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
	for i = 1, 2 do
		Build.part(holder, {
			Name = "Blade",
			Size = Vector3.new(0.3, diameter * 0.85, diameter * 0.14),
			CFrame = look * CFrame.new(0.3, 0, 0) * CFrame.Angles(math.rad(90 * i), 0, 0),
			Color = BLADE,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
		})
	end
	holder:SetAttribute("Facing", facing)
	return holder
end

local function build(model: Model, origin: Vector3)
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z)
	end

	Build.box(model, "StartPlaza", at(0, -1, 1), Vector3.new(50, 2, 34), C.floorAlt)
	Build.spawnGrid(model, at(0, 0, 0), Vector3.zAxis, 24, 5)
	Build.sign(model, "WIND TUNNEL", at(0, 14, 20), at(0, 14, -20), Vector2.new(32, 6))

	-- Breezeway.
	Build.box(model, "Bridge", at(0, -1, 46), Vector3.new(BRIDGE_WIDTH, 2, 56), C.floor)
	local half = BRIDGE_WIDTH / 2
	for i, stretch in CROSS do
		local zone = windZone(model, "CrossWind" .. i, at(0, 6, stretch.z), Vector3.new(BRIDGE_WIDTH + 14, 14, 12), Vector3.xAxis)
		zone:SetAttribute("Phase", stretch.phase)
		-- A fan on each side; the left fan blows toward +X, the right toward -X.
		for _, side in { -1, 1 } do
			local f = fan(model, "Fan" .. i .. (if side < 0 then "L" else "R"), at(side * (half + 6), 5, stretch.z), Vector3.new(-side, 0, 0), 9)
			f:SetAttribute("Stretch", i)
			-- A post holds it up from the slime below.
			Build.box(model, "FanPost", at(side * (half + 6), -6, stretch.z), Vector3.new(1.5, 18, 1.5), C.edge)
		end
		-- Wind stripe on the floor so the stretch is easy to spot.
		Build.part(model, {
			Name = "WindStripe",
			Size = Vector3.new(BRIDGE_WIDTH, 0.05, 12),
			Position = at(0, 0.03, stretch.z),
			Color = HAZE,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
		})
	end
	-- Calm pockets between stretches: short rails on both edges.
	for _, z in { 35, 53, 71 } do
		for _, side in { -1, 1 } do
			Build.box(model, "PocketRail", at(side * (half - 0.5), 1.5, z), Vector3.new(1, 3, 6), C.edge)
		end
	end

	Build.box(model, "BreezePlatform", at(0, -1, 79), Vector3.new(36, 2, 10), C.floorAlt)
	Obstacles.checkpoint(model, at(0, 0, 79), 36, 1)

	-- Headwind Steps.
	for i, z in STEP_ZS do
		Build.box(model, "Step" .. i, at(0, -1, z), Vector3.new(16, 2, 9), if i % 2 == 0 then C.floorAlt else C.floor)
	end
	windZone(model, "HeadWind", at(0, 6, 112.5), Vector3.new(26, 14, 57), -Vector3.zAxis)
	local ceilingFan = fan(model, "CeilingFan", at(0, 13, 143), -Vector3.zAxis, 12)
	ceilingFan:SetAttribute("Stretch", 0)
	for _, side in { -1, 1 } do
		Build.box(model, "FanFrame", at(side * 8, 7, 143), Vector3.new(1.5, 26, 1.5), C.edge)
	end
	Build.box(model, "FanFrameTop", at(0, 19.75, 143), Vector3.new(17.5, 1.5, 2), C.edge)

	Build.box(model, "StepsPlatform", at(0, -1, 147), Vector3.new(36, 2, 12), C.floorAlt)
	Obstacles.checkpoint(model, at(0, 0, 147), 36, 2)

	-- Turnabout: round floor joined by short ramps-free bridges.
	Build.box(model, "TurnIn", at(0, -1, 154), Vector3.new(12, 2, 4), C.floorAlt)
	Build.disc(model, "TurnFloor", at(0, -1, TURN_Z), TURN_DIAMETER, 2, C.floor)
	Build.box(model, "TurnOut", at(0, -1, 200), Vector3.new(12, 2, 4), C.floorAlt)
	windZone(model, "TurnWind", at(0, 6, TURN_Z), Vector3.new(TURN_DIAMETER + 6, 14, TURN_DIAMETER + 6), Vector3.xAxis)
	-- The weather arrow: a floating pointer that shows the wind's heading.
	local arrow = Instance.new("Model")
	arrow.Name = "WindArrow"
	arrow.Parent = model
	local shaft = Build.part(arrow, {
		Name = "Shaft",
		Size = Vector3.new(1, 1, 10),
		Position = at(0, 16, TURN_Z),
		Color = LIGHT_ON,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
	Build.part(arrow, {
		Name = "Head",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(3, 3, 3),
		-- On the shaft's -Z end: PivotTo(lookAt) points -Z along the wind.
		Position = at(0, 16, TURN_Z - 5.5),
		Color = LIGHT_WARN,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
	arrow.PrimaryPart = shaft

	Build.box(model, "FinishPlaza", at(0, -1, 208), Vector3.new(50, 2, 14), C.finish)
	Obstacles.finishArch(model, at(0, 0, 207), 40)

	Obstacles.hazardFloor(model, at(0, -16, 100), Vector2.new(140, 260))
end

--------------------------------------------------------------------------
-- Gusts (server). Attribute changes replicate to every client.
--------------------------------------------------------------------------
local function setLight(f: Model, color: Color3)
	local light = f:FindFirstChild("Light") :: BasePart?
	if light and light.Color ~= color then
		light.Color = color
	end
end

local function start(loaded, _ctx)
	local model: Model = loaded.model
	local origin: Vector3 = loaded.origin
	local cross: { BasePart } = {}
	local fans: { Model } = {}
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") and child.Name:match("^CrossWind") then
			table.insert(cross, child)
		elseif child:IsA("Model") and child:GetAttribute("Facing") then
			table.insert(fans, child)
		end
	end
	local head = model:FindFirstChild("HeadWind") :: BasePart?
	local turn = model:FindFirstChild("TurnWind") :: BasePart?
	local arrow = model:FindFirstChild("WindArrow") :: Model?
	local arrowCenter = origin + Vector3.new(0, 16, TURN_Z)

	-- Spin blades of fans that are blowing (visual only, every frame).
	local spinning: { [Model]: boolean } = {}
	local spinConn = RunService.Heartbeat:Connect(function(dt)
		for f, on in spinning do
			if on then
				for _, blade in f:GetChildren() do
					if blade.Name == "Blade" and blade:IsA("BasePart") then
						-- Turn each blade about the fan's axis, in place.
						local facing: Vector3 = f:GetAttribute("Facing")
						local position = blade.Position
						blade.CFrame = CFrame.fromAxisAngle(facing, dt * 14) * (blade.CFrame - position) + position
					end
				end
			end
		end
	end)

	local elapsed = 0
	return {
		update = function(dt: number)
			elapsed += dt

			-- Breezeway: each stretch flips sides on its own offset.
			local stretchState = {}
			for _, zone in cross do
				local i = tonumber(zone.Name:match("%d+")) or 1
				local side, on, warning = WindLogic.cross(elapsed + (zone:GetAttribute("Phase") or 0), CROSS_CYCLE, CROSS_PAUSE, CROSS_WARN)
				zone:SetAttribute("Direction", Vector3.new(side, 0, 0))
				zone:SetAttribute("Strength", if on then CROSS_STRENGTH else 0)
				stretchState[i] = { side = side, on = on, warning = warning }
			end

			-- Headwind Steps.
			local gust, gustWarning = WindLogic.gust(elapsed, HEAD_CALM, HEAD_BLOW, HEAD_RAMP)
			if head then
				head:SetAttribute("Strength", math.floor(gust * HEAD_STRENGTH * 10 + 0.5) / 10)
			end

			-- Fan lights and blades follow the wind they make.
			for _, f in fans do
				local stretch = f:GetAttribute("Stretch")
				local on, warning = false, false
				if stretch == 0 then
					on, warning = gust > 0, gustWarning
				else
					local state = stretchState[stretch]
					local facing: Vector3 = f:GetAttribute("Facing")
					-- This fan is the one that blows when the wind goes its way.
					if state and math.sign(facing.X) == state.side then
						on, warning = state.on, state.warning
					end
				end
				setLight(f, if on then LIGHT_ON elseif warning then LIGHT_WARN else LIGHT_IDLE)
				spinning[f] = on
			end

			-- Turnabout: the wind turns; the arrow follows.
			local heading = WindLogic.turning(elapsed, TURN_PERIOD)
			if turn then
				turn:SetAttribute("Direction", heading)
				turn:SetAttribute("Strength", TURN_STRENGTH)
			end
			if arrow then
				arrow:PivotTo(CFrame.lookAt(arrowCenter, arrowCenter + heading))
			end
		end,
		cleanup = function()
			spinConn:Disconnect()
			for _, zone in cross do
				zone:SetAttribute("Strength", 0)
			end
			if head then
				head:SetAttribute("Strength", 0)
			end
			if turn then
				turn:SetAttribute("Strength", 0)
			end
		end,
	}
end

return {
	id = "WindTunnel",
	displayName = "Wind Tunnel",
	mode = "Race",
	description = "Fans blast you sideways and back. Watch the lights and run between gusts!",
	rounds = true,
	final = false,
	minPlayers = 1,
	weight = 1,
	timeLimit = 140,
	-- AI contestants run the middle of the bridge (the wind nudges them like
	-- anyone else), wait out headwind gusts at the step gaps if they're
	-- patient enough, and cross the Turnabout straight through.
	botRoute = {
		{ x = 0, z = 16, spread = 30 },
		{ x = 0, z = 35, spread = 6 },
		{ x = 0, z = 53, spread = 6 },
		{ x = 0, z = 71, spread = 6 },
		{ x = 0, z = 82, spread = 20 },
		{ x = 0, z = 112, spread = 8 },
		{ x = 0, z = 145, spread = 16 },
		{ x = 0, z = 177, spread = 14 },
		{ x = 0, z = 209, spread = 20 },
	},
	build = build,
	start = start,
}
