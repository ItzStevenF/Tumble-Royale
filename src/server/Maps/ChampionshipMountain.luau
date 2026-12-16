--[[
	Championship Mountain (race, final)
	===================================
	The last round of a show: one long climb up a mountain that mixes
	everything players have learned. First across the summit line wins.

	Layout (relative to the map origin, players run toward +Z and up):
	  z -18..18    base camp, y 0
	  Glacier Steps  z 19..68: six icy slabs (Slippery), each 2 studs
	               higher than the last (y 2..12), with 2.5-stud gaps
	  z  70..84    camp ledge (y 12), checkpoint 1 at z 77
	  Gale Ridge   z 84..148: an 8-wide ridge with no rails. Crosswinds
	               blow from one side, rest, then from the other (two
	               stretches, out of step); a lamp over each stretch turns
	               amber just before it blows and blue while it blows. Two
	               hammers swing across the ridge
	  z 148..160   ledge (y 12), checkpoint 2 at z 154
	  Piston Stairs  z 162..211: six stone pistons that bob up and down,
	               each about 2 higher than the last (y 14..24)
	  Crumbling Cornice  z 212..223: two rows of tiles that drop after you
	               step on them and come back after 4 s
	  z 224..236   shelf (y 24), checkpoint 3 at z 230
	  Summit Spin  z 238..278: a big turning disc with a sweeper bar
	               turning the other way above it
	  z 280..300   last ramp up to the summit (y 24 -> 32)
	  z 300..324   summit plateau, finish line at z 312
	  Snowfield (Hazard) at y -16 under everything.

	Original layout. Reuses existing tags (Slippery, WindZone, Swinger,
	MovingPlatform, Crumble, Spinner) and WindLogic.cross for the gusts,
	so bots feel the wind exactly as players do.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tags = require(ReplicatedStorage.Shared.Tags)
local WindLogic = require(ReplicatedStorage.Shared.WindLogic)

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local ROCK = Color3.fromRGB(130, 125, 135)
local ROCK_DARK = Color3.fromRGB(95, 90, 100)
local ICE = Color3.fromRGB(175, 225, 245)
local SNOW = Color3.fromRGB(240, 245, 250)
local GOLD = Color3.fromRGB(245, 200, 60)
local LAMP_OFF = Color3.fromRGB(90, 90, 100)
local LAMP_WARN = Color3.fromRGB(255, 170, 40)
local LAMP_ON = Color3.fromRGB(90, 170, 255)

-- Glacier Steps.
local SLAB_COUNT = 6
local SLAB_DEPTH = 6
local SLAB_PITCH = 8.5 -- 2.5-stud gaps
local SLAB_FIRST_Z = 22
local SLAB_RISE = 2

-- Gale Ridge (same timing shape as Wind Tunnel's Breezeway).
local RIDGE_Y = 12
local RIDGE_WIDTH = 8
local GALE_STRETCHES = { { z0 = 84, z1 = 116, phase = 0 }, { z0 = 116, z1 = 148, phase = 3.5 } }
local GALE_CYCLE = 7
local GALE_PAUSE = 1.2
local GALE_WARN = 0.8
local GALE_STRENGTH = 10

-- Piston Stairs.
local PISTON_COUNT = 6
local PISTON_FIRST_Z = 165
local PISTON_PITCH = 8.5
local PISTON_TRAVEL = 2 -- +-1 stud, so neighbours never differ by more than about 4
local PISTON_PERIOD = 2.4

local SUMMIT_Y = 24
local TOP_Y = 32

local function build(model: Model, origin: Vector3)
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z)
	end
	-- A floor slab whose top is at `top`.
	local function slab(name: string, z0: number, z1: number, top: number, width: number, color: Color3?): BasePart
		return Build.box(model, name, at(0, top - 1, (z0 + z1) / 2), Vector3.new(width, 2, z1 - z0), color or ROCK)
	end

	-- Base camp.
	slab("BaseCamp", -18, 18, 0, 50, SNOW)
	Build.spawnGrid(model, at(0, 0, 0), Vector3.zAxis, 24, 5)
	Build.sign(model, "CHAMPIONSHIP MOUNTAIN", at(0, 16, 19), at(0, 16, -20), Vector2.new(42, 6))

	-- Glacier Steps.
	for i = 1, SLAB_COUNT do
		local z = SLAB_FIRST_Z + (i - 1) * SLAB_PITCH
		Build.part(model, {
			Name = "GlacierStep",
			Size = Vector3.new(16, 2, SLAB_DEPTH),
			Position = at(0, i * SLAB_RISE - 1, z),
			Color = ICE,
			Material = Enum.Material.Ice,
			Tags = { Tags.Slippery },
		})
	end

	slab("CampLedge", 70, 84, RIDGE_Y, 30)
	Obstacles.checkpoint(model, at(0, RIDGE_Y, 77), 30, 1)

	-- Gale Ridge.
	slab("GaleRidge", 84, 148, RIDGE_Y, RIDGE_WIDTH, ROCK_DARK)
	for i, stretch in GALE_STRETCHES do
		local length = stretch.z1 - stretch.z0
		local mid = (stretch.z0 + stretch.z1) / 2
		Build.part(model, {
			Name = "Gale" .. i,
			Size = Vector3.new(60, 20, length),
			Position = at(0, RIDGE_Y + 8, mid),
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
			CollisionGroup = "Zones",
			Tags = { Tags.WindZone },
			Attributes = { Direction = Vector3.xAxis, Strength = 0, Phase = stretch.phase },
		})
		-- A lamp hanging over the stretch shows what the wind is doing.
		Build.part(model, {
			Name = "GaleLamp" .. i,
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(3, 3, 3),
			Position = at(0, RIDGE_Y + 16, mid),
			Color = LAMP_OFF,
			Material = Enum.Material.Neon,
			CanCollide = false,
		})
	end
	for i, z in { 100, 132 } do
		local hammer = Obstacles.hammer(model, at(0, RIDGE_Y + 14, z), 8, {
			amplitude = 60,
			period = 2.6 + i * 0.3,
			phase = i * 0.25,
			axis = "Z",
			headSize = Vector3.new(4, 4, 4),
			gantryWidth = 20,
			floorY = origin.Y - 16,
		})
		hammer.Name = "RidgeHammer"
	end

	slab("RidgeLedge", 148, 160, RIDGE_Y, 30)
	Obstacles.checkpoint(model, at(0, RIDGE_Y, 154), 30, 2)

	-- Piston Stairs.
	for i = 1, PISTON_COUNT do
		local z = PISTON_FIRST_Z + (i - 1) * PISTON_PITCH
		local top = RIDGE_Y + i * 2
		local piston = Build.part(model, {
			Name = "Piston",
			Anchored = false,
			Size = Vector3.new(12, 2, 6),
			Position = at(0, top - 1, z),
			Color = ROCK,
			Material = Enum.Material.Slate,
			Tags = { Tags.MovingPlatform },
			Attributes = { Axis = "Y", Travel = PISTON_TRAVEL, Period = PISTON_PERIOD, Phase = i * 0.18 },
		})
		piston:SetAttribute("Top", top)
		-- Rock pillar underneath, clear of the piston's lowest point.
		local pillarTop = top - 2 - PISTON_TRAVEL / 2 - 0.3
		local pillarBottom = -16
		Build.box(model, "PistonPillar", at(0, (pillarTop + pillarBottom) / 2, z), Vector3.new(8, pillarTop - pillarBottom, 4), ROCK_DARK)
	end

	-- Crumbling Cornice.
	for _, z in { 214.5, 220.5 } do
		for _, x in { -9, -3, 3, 9 } do
			Build.part(model, {
				Name = "CorniceTile",
				Size = Vector3.new(5.6, 2, 5.6),
				Position = at(x, SUMMIT_Y - 1, z),
				Color = SNOW,
				Material = Enum.Material.Snow,
				Tags = { Tags.Crumble },
				Attributes = { Delay = 0.8, Respawn = 4 },
			})
		end
	end

	slab("SummitShelf", 224, 236, SUMMIT_Y, 30)
	Obstacles.checkpoint(model, at(0, SUMMIT_Y, 230), 30, 3)

	-- Summit Spin.
	Obstacles.spinningDisc(model, at(0, SUMMIT_Y, 258), 40, 0.6, ICE)
	Obstacles.sweeper(model, at(0, SUMMIT_Y + 1.6, 258), 34, -1.1, GOLD)

	-- Last ramp and the summit.
	do
		local z0, z1 = 280, 300
		local run, rise = z1 - z0, TOP_Y - SUMMIT_Y
		local up = Vector3.new(0, rise, run).Unit
		Build.part(model, {
			Name = "SummitRamp",
			Size = Vector3.new(20, 2, math.sqrt(run * run + rise * rise)),
			CFrame = CFrame.lookAlong(at(0, (SUMMIT_Y + TOP_Y) / 2 - 1, (z0 + z1) / 2), up),
			Color = ROCK,
		})
	end
	slab("SummitPlateau", 300, 324, TOP_Y, 44, SNOW)
	Obstacles.finishArch(model, at(0, TOP_Y, 312), 36)

	-- The championship cup on the peak (scenery).
	local cupBase = at(0, TOP_Y, 321)
	Build.box(model, "CupPlinth", cupBase + Vector3.new(0, 1.5, 0), Vector3.new(8, 3, 4), ROCK_DARK)
	Build.part(model, {
		Name = "CupStem",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(4, 1.5, 1.5),
		CFrame = CFrame.new(cupBase + Vector3.new(0, 5, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = GOLD,
		Material = Enum.Material.Metal,
	})
	Build.part(model, {
		Name = "CupBowl",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(6, 6, 6),
		Position = cupBase + Vector3.new(0, 9, 0),
		Color = GOLD,
		Material = Enum.Material.Metal,
	})

	-- Mountain scenery behind and around the course.
	Build.part(model, {
		Name = "Peak",
		Size = Vector3.new(120, 120, 60),
		CFrame = CFrame.new(at(0, 10, 430)) * CFrame.Angles(0, math.rad(45), math.rad(45)),
		Color = ROCK_DARK,
		CanCollide = false,
	})

	Obstacles.hazardFloor(model, at(0, -16, 150), Vector2.new(180, 380), SNOW)
end

--------------------------------------------------------------------------
-- Gale Ridge wind (server). Wind zones are read by the client and by bots.
--------------------------------------------------------------------------
local function start(loaded, _ctx)
	local model: Model = loaded.model
	local zones: { [number]: BasePart } = {}
	local lamps: { [number]: BasePart } = {}
	for i = 1, #GALE_STRETCHES do
		zones[i] = model:FindFirstChild("Gale" .. i) :: BasePart
		lamps[i] = model:FindFirstChild("GaleLamp" .. i) :: BasePart
	end
	local elapsed = 0
	return {
		update = function(dt: number)
			elapsed += dt
			for i, zone in zones do
				local side, on, warning =
					WindLogic.cross(elapsed + (zone:GetAttribute("Phase") or 0), GALE_CYCLE, GALE_PAUSE, GALE_WARN)
				local direction = Vector3.new(side, 0, 0)
				if zone:GetAttribute("Direction") ~= direction then
					zone:SetAttribute("Direction", direction)
				end
				local strength = if on then GALE_STRENGTH else 0
				if zone:GetAttribute("Strength") ~= strength then
					zone:SetAttribute("Strength", strength)
				end
				local lamp = lamps[i]
				if lamp then
					local color = if on then LAMP_ON elseif warning then LAMP_WARN else LAMP_OFF
					if lamp.Color ~= color then
						lamp.Color = color
					end
				end
			end
		end,
		cleanup = function()
			for _, zone in zones do
				zone:SetAttribute("Strength", 0)
			end
		end,
	}
end

return {
	id = "ChampionshipMountain",
	displayName = "Championship Mountain",
	mode = "Race",
	description = "The final climb: icy steps, a windy ridge, bobbing pistons and a spinning summit. First to the top wins!",
	rounds = false,
	final = true,
	minPlayers = 1,
	weight = 2,
	timeLimit = 220,
	-- AI contestants climb the middle all the way; the wind and the hammers
	-- on the ridge are where weaker bots fall.
	botRoute = {
		{ x = 0, z = 14, spread = 24 },
		{ x = 0, z = 40, spread = 8 },
		{ x = 0, z = 77, spread = 20 },
		{ x = 0, z = 116, spread = 2 },
		{ x = 0, z = 154, spread = 20 },
		{ x = 0, z = 190, spread = 5 },
		{ x = 0, z = 218, spread = 14 },
		{ x = 0, z = 230, spread = 20 },
		{ x = 0, z = 258, spread = 12 },
		{ x = 0, z = 290, spread = 10 },
		{ x = 0, z = 313, spread = 20 },
	},
	build = build,
	start = start,
}
