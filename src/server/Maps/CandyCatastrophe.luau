--[[
	Candy Catastrophe (race)
	========================
	A sugary obstacle run. Wade through syrup (or bounce over it on the
	gumdrops), ride the spinning lollipops over the chocolate river, then
	get past the sliding gummy blocks.

	Layout (relative to the map origin, players run toward +Z):
	  z -16..18    start plaza
	  Syrup Swamp  z 18..72: a sticky floor (you run at under half speed)
	               with candy rails on both sides. Gumdrop bounce pads
	               launch you at full speed; two candy-cane sweepers turn
	               across it (at z 30 and 58)
	  z  72..84    platform, checkpoint 1 at z 78
	  Lollipop Lane z 86..144: three spinning lollipop discs over the
	               chocolate river, 2-stud gaps between them
	  z 146..158   platform, checkpoint 2 at z 152
	  Gummy Gauntlet z 158..204: gummy blocks slide across in three rows; a
	               caramel strip in the middle slows you right where they pass
	  z 204..218   finish plaza, finish line at z 211
	  Chocolate (Hazard) at y -10 under everything.

	Uses the `Sticky` tag (SpeedFactor) for syrup and caramel: players
	(SurfaceEffects) and bots (BotBody) are slowed the same way.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tags = require(ReplicatedStorage.Shared.Tags)

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local PINK = Color3.fromRGB(255, 160, 200)
local MINT = Color3.fromRGB(150, 235, 200)
local LEMON = Color3.fromRGB(255, 230, 120)
local SYRUP = Color3.fromRGB(205, 120, 45)
local CARAMEL = Color3.fromRGB(225, 160, 70)
local CHOCOLATE = Color3.fromRGB(95, 55, 35)
local CANE_RED = Color3.fromRGB(230, 50, 60)
local WHITE = Color3.fromRGB(255, 250, 245)
local GUMMIES = {
	Color3.fromRGB(255, 90, 90),
	Color3.fromRGB(120, 200, 90),
	Color3.fromRGB(255, 170, 50),
	Color3.fromRGB(150, 110, 230),
}

local SYRUP_SPEED = 0.45 -- fraction of run speed in the swamp
local CARAMEL_SPEED = 0.55

-- Syrup Swamp gumdrops (x, z) and power.
local GUMDROPS = {
	{ x = -12, z = 24 },
	{ x = 0, z = 24 },
	{ x = 12, z = 24 },
	{ x = -6, z = 44 },
	{ x = 6, z = 44 },
	{ x = -12, z = 64 },
	{ x = 0, z = 64 },
	{ x = 12, z = 64 },
}
local GUMDROP_POWER = 70

-- Lollipop Lane discs: z, spin speed (rad/s), colour.
local LOLLIPOPS = {
	{ z = 95, speed = 0.7, color = PINK },
	{ z = 115, speed = -0.9, color = MINT },
	{ z = 135, speed = 0.8, color = LEMON },
}
local LOLLIPOP_DIAMETER = 18

-- Gummy Gauntlet rows: z, period (s). Two blocks per row, half a cycle apart.
local GUMMY_ROWS = {
	{ z = 168, period = 3.6 },
	{ z = 182, period = 3.0 },
	{ z = 196, period = 2.6 },
}

local function sticky(model: Model, name: string, center: Vector3, size: Vector3, color: Color3, factor: number): BasePart
	return Build.part(model, {
		Name = name,
		Size = size,
		Position = center,
		Color = color,
		Material = Enum.Material.Glass,
		Tags = { Tags.Sticky },
		Attributes = { SpeedFactor = factor },
	})
end

-- Decoration that never collides.
local function ghost(parent: Instance, props: { [string]: any }): BasePart
	props.CanCollide = false
	props.CanQuery = false
	props.CanTouch = false
	return Build.part(parent, props)
end

local function build(model: Model, origin: Vector3)
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z)
	end

	Build.box(model, "StartPlaza", at(0, -1, 1), Vector3.new(50, 2, 34), PINK)
	Build.spawnGrid(model, at(0, 0, 0), Vector3.zAxis, 24, 5)
	Build.sign(model, "CANDY CATASTROPHE", at(0, 14, 20), at(0, 14, -20), Vector2.new(38, 6))

	-- Syrup Swamp.
	sticky(model, "Syrup", at(0, -1, 45), Vector3.new(40, 2, 54), SYRUP, SYRUP_SPEED)
	for _, side in { -1, 1 } do
		Build.box(model, "CandyRail", at(side * 20.5, 1.5, 45), Vector3.new(1, 3, 54), WHITE)
		-- Red stripes on the rails.
		for i = 0, 8 do
			ghost(model, {
				Name = "RailStripe",
				Size = Vector3.new(1.1, 3.1, 1.2),
				Position = at(side * 20.5, 1.5, 20 + i * 6.25),
				Color = CANE_RED,
			})
		end
	end
	for _, g in GUMDROPS do
		local pad = Obstacles.bouncePad(model, at(g.x, 0.3, g.z), 6, GUMDROP_POWER)
		pad.Name = "Gumdrop"
		pad.Color = GUMMIES[(math.floor(g.x) // 6) % #GUMMIES + 1]
	end
	-- Their circles (13 studs round) don't overlap, so the canes never meet.
	Obstacles.sweeper(model, at(0, 1.6, 30), 26, 0.9, CANE_RED)
	Obstacles.sweeper(model, at(0, 1.6, 58), 26, -0.8, WHITE)

	Build.box(model, "SwampPlatform", at(0, -1, 78), Vector3.new(40, 2, 12), MINT)
	Obstacles.checkpoint(model, at(0, 0, 78), 40, 1)

	-- Lollipop Lane.
	for _, l in LOLLIPOPS do
		Obstacles.spinningDisc(model, at(0, 0, l.z), LOLLIPOP_DIAMETER, l.speed, l.color)
		-- The lollipop stick, down into the chocolate (decoration).
		ghost(model, {
			Name = "LollipopStick",
			Size = Vector3.new(1.2, 9, 1.2),
			Position = at(0, -6.2, l.z),
			Color = WHITE,
		})
	end

	Build.box(model, "LanePlatform", at(0, -1, 152), Vector3.new(40, 2, 12), MINT)
	Obstacles.checkpoint(model, at(0, 0, 152), 40, 2)

	-- Gummy Gauntlet.
	Build.box(model, "GauntletFloorA", at(0, -1, 167), Vector3.new(36, 2, 18), PINK)
	sticky(model, "Caramel", at(0, -1, 182), Vector3.new(36, 2, 12), CARAMEL, CARAMEL_SPEED)
	Build.box(model, "GauntletFloorB", at(0, -1, 196), Vector3.new(36, 2, 16), PINK)
	for r, row in GUMMY_ROWS do
		for b = 0, 1 do
			-- The two blocks of a row slide opposite ways, one just in front of
			-- the other so they never meet. They hover 0.1 above the floor.
			local z = row.z + (if b == 0 then -2.5 else 2.5)
			local block = Obstacles.movingWall(model, at(0, 2.6, z), Vector3.new(6, 5, 4), 26, row.period, b * 0.5 + r * 0.15)
			block.Name = "GummyBlock"
			block.Color = GUMMIES[(r + b) % #GUMMIES + 1]
			block.Material = Enum.Material.Glass
			block.Transparency = 0.15
			block:AddTag(Tags.Knockback)
			block:SetAttribute("Force", 45)
			block:SetAttribute("Up", 20)
		end
	end

	Build.box(model, "FinishPlaza", at(0, -1, 211), Vector3.new(50, 2, 14), Build.Colors.finish)
	Obstacles.finishArch(model, at(0, 0, 211), 40)

	Obstacles.hazardFloor(model, at(0, -10, 100), Vector2.new(140, 260), CHOCOLATE)
end

return {
	id = "CandyCatastrophe",
	displayName = "Candy Catastrophe",
	mode = "Race",
	description = "Wade through syrup, ride the lollipops and dodge the gummy blocks!",
	rounds = true,
	final = false,
	minPlayers = 1,
	weight = 1,
	timeLimit = 140,
	-- AI contestants wade straight through the syrup (gumdrops bounce them
	-- if they cross one), cross the lollipops down the middle, and push
	-- through the gummy rows with their usual dodges.
	botRoute = {
		{ x = 0, z = 16, spread = 30 },
		{ x = 0, z = 45, spread = 26 },
		{ x = 0, z = 76, spread = 24 },
		{ x = 0, z = 95, spread = 4 },
		{ x = 0, z = 115, spread = 4 },
		{ x = 0, z = 135, spread = 4 },
		{ x = 0, z = 150, spread = 20 },
		{ x = 0, z = 182, spread = 20 },
		{ x = 0, z = 212, spread = 20 },
	},
	build = build,
}
