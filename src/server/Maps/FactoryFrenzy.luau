--[[
	Factory Frenzy (race)
	=====================
	A run through a toy factory. Fight the belts, dodge the crates and
	presses, and slip past the robot arms.

	Layout (relative to the map origin, players run toward +Z):
	  z -16..18    start plaza
	  Loading Dock z 18..70: three side-by-side belts running BACKWARD
	               (the middle one fastest); crates slide across them at
	               z 34 and z 54
	  z  70..84    platform, checkpoint 1 at z 77
	  Press Line   z 84..140: one wide belt pushing everyone sideways toward
	               the open +X edge, with three presses slamming down; a wall
	               on the -X side
	  z 140..152   platform, checkpoint 2 at z 146
	  Sorting Bay  z 152..200: floor with two robot arms (sweepers) turning
	               opposite ways
	  z 200..214   finish plaza, finish line at z 206
	  Slime (Hazard) at y -16 under everything.

	Moving pieces use the standard tags: belts `Conveyor` (anchored, push
	along their LookVector), crates and presses `MovingPlatform` (physics-
	driven), presses also `Knockback`.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tags = require(ReplicatedStorage.Shared.Tags)

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local C = Build.Colors

local BELT = Color3.fromRGB(70, 70, 92)
local STRIPE = Color3.fromRGB(255, 200, 60)
local CRATE = Color3.fromRGB(205, 150, 95)
local PRESS = Color3.fromRGB(255, 110, 90)

-- A belt whose top is at y = 0. `push` is the direction it carries you.
local function belt(model: Model, name: string, center: Vector3, size: Vector2, push: Vector3, speed: number)
	Build.part(model, {
		Name = name,
		Size = Vector3.new(size.X, 1, size.Y),
		CFrame = CFrame.lookAt(center - Vector3.new(0, 0.5, 0), center - Vector3.new(0, 0.5, 0) + push),
		Color = BELT,
		Material = Enum.Material.DiamondPlate,
		Tags = { Tags.Conveyor },
		Attributes = { Speed = speed },
	})
end

local function build(model: Model, origin: Vector3)
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z)
	end

	Build.box(model, "StartPlaza", at(0, -1, 1), Vector3.new(50, 2, 34), C.floorAlt)
	Build.spawnGrid(model, at(0, 0, 0), Vector3.zAxis, 24, 5)
	Build.sign(model, "FACTORY FRENZY", at(0, 14, 20), at(0, 14, -20), Vector2.new(32, 6))

	-- Loading Dock: three belts running back toward the start. A belt built
	-- with lookAt along -Z is 12 wide (X) and 52 long (Z) after the turn.
	for i, lane in { { x = -13, speed = 7 }, { x = 0, speed = 11 }, { x = 13, speed = 7 } } do
		belt(model, "DockBelt" .. i, at(lane.x, 0, 44), Vector2.new(12.6, 52), -Vector3.zAxis, lane.speed)
	end
	-- Yellow stripes between belts (flat, decoration only).
	for _, x in { -6.5, 6.5 } do
		Build.part(model, {
			Name = "Stripe",
			Size = Vector3.new(0.4, 0.05, 52),
			Position = at(x, 0.03, 44),
			Color = STRIPE,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
		})
	end
	-- Crates hover just above the belts so the belts don't drag them.
	for i, z in { 34, 54 } do
		local crate = Obstacles.movingWall(model, at(0, 2.7, z), Vector3.new(6, 5, 6), 30, if i == 1 then 4.5 else 3.6, (i - 1) * 0.5)
		crate.Name = "Crate"
		crate.Color = CRATE
		crate.Material = Enum.Material.WoodPlanks
	end

	Build.box(model, "DockPlatform", at(0, -1, 77), Vector3.new(40, 2, 14), C.floorAlt)
	Obstacles.checkpoint(model, at(0, 0, 77), 40, 1)

	-- Press Line: one wide belt pushing toward +X (the open edge).
	belt(model, "PressBelt", at(0, 0, 112), Vector2.new(56, 36), Vector3.xAxis, 9)
	Build.box(model, "SideWall", at(-19, 3, 112), Vector3.new(2, 6, 56), C.edge)
	for i, spot in { { x = -6, z = 96 }, { x = 6, z = 112 }, { x = -6, z = 128 } } do
		-- Head travels between bottom y 2.5 (slam) and y 12 (raised).
		Build.part(model, {
			Name = "Press",
			Anchored = false,
			Size = Vector3.new(10, 4, 8),
			Position = at(spot.x, (2.5 + 12) / 2 + 2, spot.z),
			Color = PRESS,
			Material = Enum.Material.Metal,
			Tags = { Tags.MovingPlatform, Tags.Knockback },
			Attributes = { Axis = "Y", Travel = 9.5, Period = 2.4, Phase = i * 0.3, Force = 55, Up = 30 },
		})
		-- Frame posts either side (outside the head's footprint).
		for _, side in { -1, 1 } do
			Build.box(model, "PressPost", at(spot.x + side * 6.5, 9, spot.z), Vector3.new(1.5, 18, 1.5), C.edge)
		end
		-- Crossbar above the head's highest point (head top reaches y 16).
		Build.box(model, "PressTop", at(spot.x, 18.25, spot.z), Vector3.new(14.5, 1.5, 2), C.edge)
	end

	Build.box(model, "PressPlatform", at(0, -1, 146), Vector3.new(40, 2, 12), C.floorAlt)
	Obstacles.checkpoint(model, at(0, 0, 146), 40, 2)

	-- Sorting Bay: two robot arms turning opposite ways.
	Build.box(model, "BayFloor", at(0, -1, 176), Vector3.new(40, 2, 48), C.floor)
	Obstacles.sweeper(model, at(0, 1.6, 164), 28, 1.1, C.spinner)
	Obstacles.sweeper(model, at(0, 1.6, 186), 28, -0.9, C.bumper)

	Build.box(model, "FinishPlaza", at(0, -1, 207), Vector3.new(50, 2, 14), C.finish)
	Obstacles.finishArch(model, at(0, 0, 206), 40)

	Obstacles.hazardFloor(model, at(0, -16, 100), Vector2.new(140, 260))
end

return {
	id = "FactoryFrenzy",
	displayName = "Factory Frenzy",
	mode = "Race",
	description = "Fight the belts, dodge the crates and presses, slip past the robot arms!",
	rounds = true,
	final = false,
	minPlayers = 1,
	weight = 1,
	timeLimit = 130,
	-- AI contestants: pick a belt lane, cross the press line near the wall
	-- (careful bots) or straight down the middle (risk-takers).
	botRoute = {
		{ x = 0, z = 16, spread = 30 },
		{ x = 0, z = 68, spread = 30 },
		{ x = 0, z = 80, spread = 20 },
		{
			branch = {
				{ risk = 0.2, points = { { x = -15.5, z = 100, spread = 2 }, { x = -15.5, z = 136, spread = 2 } } },
				{ risk = 0.7, points = { { x = 0, z = 100, spread = 10 }, { x = 0, z = 136, spread = 10 } } },
			},
		},
		{ x = 0, z = 150, spread = 20 },
		{ x = 0, z = 175, spread = 28 },
		{ x = 0, z = 208, spread = 20 },
	},
	build = build,
}
