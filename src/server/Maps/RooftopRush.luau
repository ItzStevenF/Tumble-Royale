--[[
	Rooftop Rush (race)
	===================
	A race across the rooftops of a toy-bright city. Hop the gaps between
	roofs, duck the wrecking balls swinging from cranes, ride the window
	cleaners' cradles, catch an air vent up to a taller building, then
	sprint over a glass skybridge that cracks under your feet to the
	helipad finish.

	Layout (relative to the map origin, players run toward +Z):
	  z -16..18    start roof, top y 0
	  Roof Hops    z 18..60: three roofs with 3-stud gaps (tops 0, 1.5, 0)
	  Crane Alley  z 63..103: one long roof (24 wide) with three wrecking
	               balls swinging side to side; checkpoint 1 at z 66
	  Cradles      z 103..137: three window-cleaner cradles (10 x 8) sliding
	               side to side over the street, 3-stud gaps between them
	  Vent Roof    z 137..157, top 0, checkpoint 2 at z 141. Three air vents
	               (bounce pads) at z 150 launch you up the wall onto...
	  High Roof    z 157..177, top 9
	  Skybridge    z 177..213: 3 x 9 glass panels (Crumble: they crack and
	               drop 0.6 s after you step on them, back after 3 s)
	  Helipad      z 213..241, top 9, finish line at z 226
	  The street (Hazard) at y -30 under everything.

	Uses existing tags only: Swinger (wrecking balls via Obstacles.hammer),
	MovingPlatform (cradles), Bouncy (vents) and Crumble (glass).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tags = require(ReplicatedStorage.Shared.Tags)

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local ROOF = Color3.fromRGB(150, 150, 170)
local ROOF_ALT = Color3.fromRGB(120, 125, 150)
local WALLS = {
	Color3.fromRGB(240, 140, 120),
	Color3.fromRGB(120, 180, 240),
	Color3.fromRGB(250, 210, 110),
	Color3.fromRGB(150, 220, 160),
	Color3.fromRGB(200, 150, 230),
}
local CRANE = Color3.fromRGB(255, 190, 40)
local BALL = Color3.fromRGB(60, 60, 70)
local CRADLE = Color3.fromRGB(230, 240, 250)
local GLASS = Color3.fromRGB(170, 230, 255)
local STREET = Color3.fromRGB(70, 70, 80)

local STREET_Y = -30
local HIGH = 9 -- the taller buildings' roof height

-- Roofs: name, z from / to, top, width.
local ROOFS = {
	{ name = "StartRoof", z0 = -16, z1 = 18, top = 0, width = 46 },
	{ name = "RoofA", z0 = 21, z1 = 33, top = 0, width = 30 },
	{ name = "RoofB", z0 = 36, z1 = 46, top = 1.5, width = 30 },
	{ name = "RoofC", z0 = 49, z1 = 60, top = 0, width = 30 },
	{ name = "CraneRoof", z0 = 63, z1 = 103, top = 0, width = 24 },
	{ name = "VentRoof", z0 = 137, z1 = 157, top = 0, width = 30 },
	{ name = "HighRoof", z0 = 157, z1 = 177, top = HIGH, width = 30 },
	{ name = "Helipad", z0 = 213, z1 = 241, top = HIGH, width = 34 },
}

local CRANE_ZS = { 72, 84, 96 }
local CRADLE_ZS = { 108, 119, 130 }
local VENT_Z = 150
local VENT_POWER = 70 -- up speed: about 12 studs high, enough for the 9-stud wall

local BRIDGE_Z0, BRIDGE_ROWS, PANEL = 177, 9, 4

local function build(model: Model, origin: Vector3)
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z)
	end

	-- Roofs, each on top of a building that reaches down to the street.
	for i, r in ROOFS do
		local depth = r.z1 - r.z0
		local midZ = (r.z0 + r.z1) / 2
		Build.box(model, r.name, at(0, r.top - 1, midZ), Vector3.new(r.width, 2, depth), if i % 2 == 0 then ROOF_ALT else ROOF)
		local height = r.top - 2 - STREET_Y
		Build.box(model, "Building", at(0, STREET_Y + height / 2, midZ), Vector3.new(r.width - 1, height, depth - 1), WALLS[i % #WALLS + 1])
	end
	Build.spawnGrid(model, at(0, 0, 0), Vector3.zAxis, 24, 5)
	Build.sign(model, "ROOFTOP RUSH", at(0, 14, 19), at(0, 14, -20), Vector2.new(30, 6))

	-- Crane Alley: wrecking balls swing across the roof.
	Obstacles.checkpoint(model, at(0, 0, 66), 24, 1)
	for i, z in CRANE_ZS do
		local crane = Obstacles.hammer(model, at(0, 15, z), 9, {
			amplitude = 55,
			period = 2.7 + i * 0.3,
			phase = i * 0.27,
			axis = "Z",
			headSize = Vector3.new(4.5, 4.5, 4.5),
			gantryWidth = 28,
			floorY = STREET_Y, -- crane towers stand in the street
			color = BALL,
		})
		crane.Name = "WreckingBall"
		local head = crane:FindFirstChild("Head") :: BasePart?
		if head then
			head.Shape = Enum.PartType.Ball
		end
	end
	-- Paint the crane gantries yellow (built by Obstacles.hammer).
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") and (child.Name == "GantryPost" or child.Name == "GantryBeam") then
			child.Color = CRANE
		end
	end

	-- Window cradles: slide side to side over the street (always crossing
	-- the middle line, so there is always a way over, just not straight).
	for i, z in CRADLE_ZS do
		local cradle = Obstacles.movingWall(model, at(0, -0.5, z), Vector3.new(10, 1, 8), 10, 4.5, (i - 1) / 3)
		cradle.Name = "Cradle"
		cradle.Color = CRADLE
	end

	-- Vent Roof: checkpoint, then the air vents up the wall.
	Obstacles.checkpoint(model, at(0, 0, 141), 30, 2)
	for _, x in { -8, 0, 8 } do
		local vent = Obstacles.bouncePad(model, at(x, 0.3, VENT_Z), 6, VENT_POWER)
		vent.Name = "AirVent"
		Build.box(model, "VentGrille", at(x, 0.4, VENT_Z + 3.6), Vector3.new(6, 0.8, 1), ROOF_ALT)
	end
	Build.sign(model, "AIR VENTS: UP YOU GO", at(0, HIGH + 7, 157), at(0, HIGH + 7, 120), Vector2.new(22, 3))

	-- Skybridge: glass panels that crack and drop, then come back.
	for row = 0, BRIDGE_ROWS - 1 do
		for col = -1, 1 do
			Build.part(model, {
				Name = "GlassPanel",
				Size = Vector3.new(PANEL - 0.2, 1, PANEL - 0.2),
				Position = at(col * PANEL, HIGH - 0.5, BRIDGE_Z0 + PANEL / 2 + row * PANEL),
				Color = GLASS,
				Material = Enum.Material.Glass,
				Transparency = 0.3,
				Tags = { Tags.Crumble },
				Attributes = { Delay = 0.6, Respawn = 3 },
			})
		end
	end
	for _, side in { -1, 1 } do
		Build.box(model, "BridgeCable", at(side * 6.5, HIGH + 4, BRIDGE_Z0 + 18), Vector3.new(0.4, 0.4, 36), CRANE)
	end

	-- Helipad markings and the finish.
	Build.box(model, "HelipadH1", at(-4, HIGH + 0.05, 233), Vector3.new(1.5, 0.1, 8), Color3.new(1, 1, 1))
	Build.box(model, "HelipadH2", at(4, HIGH + 0.05, 233), Vector3.new(1.5, 0.1, 8), Color3.new(1, 1, 1))
	Build.box(model, "HelipadH3", at(0, HIGH + 0.05, 233), Vector3.new(8, 0.1, 1.5), Color3.new(1, 1, 1))
	Obstacles.finishArch(model, at(0, HIGH, 226), 30)

	-- Skyline (scenery, well away from the course).
	local rand = Random.new(11)
	for _, side in { -1, 1 } do
		for z = -10, 240, 25 do
			local h = rand:NextNumber(20, 60)
			local w = rand:NextNumber(12, 20)
			Build.box(
				model,
				"SkylineTower",
				at(side * rand:NextNumber(48, 70), STREET_Y + h / 2, z),
				Vector3.new(w, h, w),
				WALLS[rand:NextInteger(1, #WALLS)]
			)
		end
	end

	Obstacles.hazardFloor(model, at(0, STREET_Y, 112), Vector2.new(120, 300), STREET)
end

return {
	id = "RooftopRush",
	displayName = "Rooftop Rush",
	mode = "Race",
	description = "Hop the roofs, dodge the wrecking balls, ride the cradles and catch a vent to the helipad!",
	rounds = true,
	final = false,
	minPlayers = 1,
	weight = 1,
	timeLimit = 130,
	-- AI contestants hop the roofs, time the wrecking balls with their
	-- reflexes, jump between cradles, run over a vent to get launched up
	-- and cross the glass quickly.
	botRoute = {
		{ x = 0, z = 16, spread = 24 },
		{ x = 0, z = 27, spread = 14 },
		{ x = 0, z = 41, spread = 14 },
		{ x = 0, z = 55, spread = 14 },
		{ x = 0, z = 66, spread = 14 },
		{ x = 0, z = 100, spread = 12 },
		{ x = 0, z = 108, spread = 4 },
		{ x = 0, z = 119, spread = 4 },
		{ x = 0, z = 130, spread = 4 },
		{ x = 0, z = 141, spread = 16 },
		{ x = 0, z = VENT_Z, spread = 4 }, -- the middle vent
		{ x = 0, z = 165, spread = 14 },
		{ x = 0, z = 195, spread = 6 },
		{ x = 0, z = 227, spread = 20 },
	},
	build = build,
}
