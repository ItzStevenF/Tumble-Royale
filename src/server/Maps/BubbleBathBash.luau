--[[
	Bubble Bath Bash (race)
	=======================
	You're tiny, racing across a giant bathtub. Slide down a soapy ramp
	past rubber ducks, bounce over a line of sponges floating on the bath
	water, float up a column of rising bubbles in low gravity, then cross
	the spinning plug over the drain to the finish on the tub rim.

	Layout (relative to the map origin, players run toward +Z):
	  z -16..18    tub-corner shelf (start), top y 0
	  Soap Slide   z 18..62: a slippery ramp from y 0 down to y -8, with
	               low rails and three rubber-duck bumpers on it
	  z  62..76    soap dish (landing), top y -8
	  Sponge Steps z 76..120: four rows of bouncy sponges (8 x 8, top y -8)
	               with 3-stud gaps between rows; every landing bounces you
	  z 124..142   second soap dish, top y -8, checkpoint 1 at z 133
	  Bubble Rise  z 142..194: low gravity. Four round bubble pads climb
	               from y -6.5 to y 1, zig-zagging left/right; pads 2 and 4
	               bob up and down
	  z 194..212   faucet ledge, top y 2, checkpoint 2 at z 203
	  Drain Whirl  z 213..247: the plug, a slowly spinning disc 34 across
	               (top y 2) with a soap-bar sweeper turning the other way
	  z 248..268   tub rim, finish line at z 258
	  Bath water (Hazard) at y -20 under everything.

	Uses existing tags only: Slippery (ramp), Knockback (ducks), Bouncy
	(sponges), LowGravity (bubble column), MovingPlatform (bobbing pads)
	and Spinner (plug and sweeper). Bots feel all of these the same way
	players do (BotBody handles Bouncy, LowGravity and wind on the server).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tags = require(ReplicatedStorage.Shared.Tags)

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local TILE = Color3.fromRGB(225, 240, 250)
local TILE_DARK = Color3.fromRGB(170, 205, 230)
local SOAP = Color3.fromRGB(255, 190, 220)
local DUCK = Color3.fromRGB(255, 215, 60)
local SPONGE = Color3.fromRGB(255, 225, 120)
local BUBBLE = Color3.fromRGB(190, 235, 255)
local WATER = Color3.fromRGB(110, 200, 240)
local CHROME = Color3.fromRGB(200, 205, 215)

-- Soap Slide: from (z 18, y 0) down to (z 62, y -8).
local SLIDE_Z0, SLIDE_Z1 = 18, 62
local SLIDE_TOP, SLIDE_BOTTOM = 0, -8
local SLIDE_WIDTH = 28

local LOW_Y = -8 -- soap dishes and sponges

-- Sponge Steps: rows of sponges (centres), 8 x 8 each, 11-stud pitch.
local SPONGE_ROWS = { 80, 91, 102, 113 }
local SPONGE_XS = { -10, 0, 10 }
local SPONGE_POWER = 42 -- bounce up speed: about 4.5 studs high

-- Bubble Rise: pads 10 across, 13-stud pitch, alternate 2 studs left/right.
local BUBBLE_PADS = {
	{ x = -2, z = 148, top = -6.5, bob = false },
	{ x = 2, z = 161, top = -4, bob = true },
	{ x = -2, z = 174, top = -1.5, bob = false },
	{ x = 2, z = 187, top = 1, bob = true },
}
local BUBBLE_GRAVITY = 0.45

local LEDGE_Y = 2
local PLUG_Z = 230
local PLUG_DIAMETER = 34

-- The ramp's top height at a given z (used to sit the ducks on it).
local function slideY(z: number): number
	local t = (z - SLIDE_Z0) / (SLIDE_Z1 - SLIDE_Z0)
	return SLIDE_TOP + (SLIDE_BOTTOM - SLIDE_TOP) * t
end

local function build(model: Model, origin: Vector3)
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z)
	end

	-- Start shelf.
	Build.box(model, "CornerShelf", at(0, -1, 1), Vector3.new(46, 2, 34), TILE)
	Build.spawnGrid(model, at(0, 0, 0), Vector3.zAxis, 24, 5)
	Build.sign(model, "BUBBLE BATH BASH", at(0, 14, 19), at(0, 14, -20), Vector2.new(34, 6))

	-- Soap Slide: one long slippery ramp, plus a low rail on each side.
	local run = SLIDE_Z1 - SLIDE_Z0
	local drop = SLIDE_TOP - SLIDE_BOTTOM
	local down = Vector3.new(0, -drop, run).Unit
	local length = math.sqrt(run * run + drop * drop)
	local midZ = (SLIDE_Z0 + SLIDE_Z1) / 2
	local midY = (SLIDE_TOP + SLIDE_BOTTOM) / 2
	Build.part(model, {
		Name = "SoapSlide",
		Size = Vector3.new(SLIDE_WIDTH, 2, length),
		CFrame = CFrame.lookAlong(at(0, midY - 1, midZ), down),
		Color = SOAP,
		Material = Enum.Material.SmoothPlastic,
		Tags = { Tags.Slippery },
		Attributes = { Friction = 0.15 },
	})
	for _, side in { -1, 1 } do
		Build.part(model, {
			Name = "SlideRail",
			Size = Vector3.new(1.5, 3, length),
			CFrame = CFrame.lookAlong(at(side * (SLIDE_WIDTH / 2 + 0.75), midY + 0.5, midZ), down),
			Color = TILE_DARK,
		})
	end
	-- Rubber ducks bob in the way (bumpers sitting on the slope).
	for _, d in { { x = -7, z = 30 }, { x = 7, z = 42 }, { x = 0, z = 54 } } do
		local duck = Obstacles.bumper(model, at(d.x, slideY(d.z) - 0.4, d.z), 5, 4, 50)
		duck.Name = "RubberDuck"
		duck.Color = DUCK
		duck.Material = Enum.Material.SmoothPlastic
		-- A little head on top (scenery, no collisions).
		Build.part(model, {
			Name = "DuckHead",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(3, 3, 3),
			Position = at(d.x, slideY(d.z) + 4.6, d.z),
			Color = DUCK,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
		})
	end

	-- First soap dish (landing).
	Build.box(model, "SoapDish", at(0, LOW_Y - 1, 69), Vector3.new(32, 2, 14), TILE_DARK)

	-- Sponge Steps.
	for _, z in SPONGE_ROWS do
		for _, x in SPONGE_XS do
			Build.part(model, {
				Name = "Sponge",
				Size = Vector3.new(8, 4, 8),
				Position = at(x, LOW_Y - 2, z),
				Color = SPONGE,
				Material = Enum.Material.Sand,
				Tags = { Tags.Bouncy },
				Attributes = { Power = SPONGE_POWER },
			})
		end
	end

	-- Second soap dish, checkpoint 1.
	Build.box(model, "SoapDish2", at(0, LOW_Y - 1, 133), Vector3.new(36, 2, 18), TILE_DARK)
	Obstacles.checkpoint(model, at(0, LOW_Y, 133), 36, 1)

	-- Bubble Rise: a low-gravity column over the water.
	Build.part(model, {
		Name = "BubbleColumn",
		Size = Vector3.new(44, 44, 54),
		Position = at(0, 0, 168),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		CollisionGroup = "Zones",
		Tags = { Tags.LowGravity },
		Attributes = { Gravity = BUBBLE_GRAVITY },
	})
	for i, pad in BUBBLE_PADS do
		local thickness = 1.5
		local props = {
			Name = "BubblePad",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(thickness, 10, 10),
			CFrame = CFrame.new(at(pad.x, pad.top - thickness / 2, pad.z)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = BUBBLE,
			Material = Enum.Material.Glass,
			Transparency = 0.25,
		} :: { [string]: any }
		if pad.bob then
			-- A flat cylinder's own X axis points up, so Axis "X" bobs it
			-- up and down (2 studs each way of its start height).
			props.Anchored = false
			props.Tags = { Tags.MovingPlatform }
			props.Attributes = { Axis = "X", Travel = 4, Period = 4, Phase = i * 0.25 }
		end
		Build.part(model, props)
	end
	-- Floating bubbles (scenery only).
	local rand = Random.new(7)
	for _ = 1, 18 do
		local size = rand:NextNumber(1.5, 4)
		Build.part(model, {
			Name = "Bubble",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(size, size, size),
			Position = at(rand:NextNumber(-20, 20), rand:NextNumber(4, 22), rand:NextNumber(140, 200)),
			Color = BUBBLE,
			Material = Enum.Material.Glass,
			Transparency = 0.55,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
		})
	end

	-- Faucet ledge, checkpoint 2, and the tap above it.
	Build.box(model, "FaucetLedge", at(0, LEDGE_Y - 1, 203), Vector3.new(36, 2, 18), TILE)
	Obstacles.checkpoint(model, at(0, LEDGE_Y, 203), 36, 2)
	Build.box(model, "TapPipe", at(-16, LEDGE_Y + 9, 206), Vector3.new(3, 18, 3), CHROME)
	Build.box(model, "TapSpout", at(-11, LEDGE_Y + 17, 206), Vector3.new(10, 2.5, 2.5), CHROME)

	-- Drain Whirl: the plug spins one way, a soap bar sweeps the other.
	Obstacles.spinningDisc(model, at(0, LEDGE_Y, PLUG_Z), PLUG_DIAMETER, 0.6, CHROME)
	local soapBar = Obstacles.sweeper(model, at(0, LEDGE_Y + 1.6, PLUG_Z), 30, -1.4, SOAP)
	soapBar.Name = "SoapBarSweeper"

	-- Tub rim and the finish.
	Build.box(model, "TubRim", at(0, LEDGE_Y - 1, 258), Vector3.new(34, 2, 20), TILE)
	Obstacles.finishArch(model, at(0, LEDGE_Y, 258), 30)

	-- Tub walls (scenery, well outside the course).
	for _, side in { -1, 1 } do
		Build.box(model, "TubWall", at(side * 58, 0, 120), Vector3.new(4, 44, 300), TILE)
	end

	Obstacles.hazardFloor(model, at(0, -20, 120), Vector2.new(116, 300), WATER)
end

return {
	id = "BubbleBathBash",
	displayName = "Bubble Bath Bash",
	mode = "Race",
	description = "Slide past rubber ducks, bounce the sponges, float up the bubbles and dodge the drain!",
	rounds = true,
	final = false,
	minPlayers = 1,
	weight = 1,
	timeLimit = 120,
	-- AI contestants slide down the middle (their reflexes steer round the
	-- ducks), bounce straight over the sponges, hop the bubble pads with
	-- longer low-gravity jumps and ride across the plug.
	botRoute = {
		{ x = 0, z = 16, spread = 24 },
		{ x = 0, z = 24, spread = 18 },
		{ x = 0, z = 60, spread = 14 },
		{ x = 0, z = 70, spread = 20 },
		{ x = 0, z = 80, spread = 16 },
		{ x = 0, z = 113, spread = 16 },
		{ x = 0, z = 133, spread = 24 },
		{ x = -2, z = 148, spread = 4 },
		{ x = 2, z = 161, spread = 4 },
		{ x = -2, z = 174, spread = 4 },
		{ x = 2, z = 187, spread = 4 },
		{ x = 0, z = 203, spread = 20 },
		{ x = 0, z = 230, spread = 12 },
		{ x = 0, z = 259, spread = 20 },
	},
	build = build,
}
