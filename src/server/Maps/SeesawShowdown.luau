--[[
	Seesaw Showdown (Hot Bomb mode)
	===============================
	Hot Bomb on one giant see-saw (GameModes/Bomb.luau). Some players start
	with a ticking bomb over their head; touch someone to pass it on, and
	don't be holding one when the timer runs out.

	What makes it different from Bomb Bowl and Frosty Fuse: the whole arena
	rocks slowly from front to back. Running uphill is slower and running
	downhill is quicker, so the safe side keeps moving. The front and back
	edges have rails with gaps in them; slip through a gap and you fall and
	respawn on the board (bomb and all), which costs you a few seconds.

	Layout (relative to the map origin, the board's centre):
	  board      58 x 58 of planks, top at y 0 when level. It is ONE
	             unanchored Model tagged Tilter (SurfaceService), hinged
	             through its centre along the X axis, so the +Z and -Z
	             edges rise and fall about 4 studs. Everything on the board
	             is welded to it and rocks with it.
	  rails      along the +Z and -Z edges, three pieces each with gaps
	  barrels    four bumpers welded on, at (+-13, +-13)
	  fulcrum    a wedge under the middle (scenery; clear of the board)
	  spawns     a ring of 24 at radius 18, 4 studs above the board so a
	             tilted board never spawns anyone inside it
	  pit        y -25 (Hazard), in case someone goes over the edge

	Bots wander inside botArea; the bomb plan (BotService) makes holders
	chase and everyone else run from holders that come close. They ride the
	tilt with physics, just as players do.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tags = require(ReplicatedStorage.Shared.Tags)

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local C = Build.Colors
local PLANKS = Color3.fromRGB(196, 150, 96)
local RAIL = Color3.fromRGB(210, 70, 60)
local BARREL = Color3.fromRGB(240, 170, 40)
local FULCRUM = Color3.fromRGB(90, 90, 110)
local PIT = Color3.fromRGB(70, 40, 90)

local HALF = 29 -- half the board's width
local THICK = 2
local TILT = 8 -- degrees either side of level
local PERIOD = 9 -- seconds for one full rock (front down, back down, level)

local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = a
end

local function build(model: Model, origin: Vector3)
	-- The see-saw is one Model so SurfaceService can rock it as a unit.
	local seesaw = Instance.new("Model")
	seesaw.Name = "Seesaw"

	local board = Build.part(seesaw, {
		Name = "Board",
		Anchored = false,
		Size = Vector3.new(HALF * 2, THICK, HALF * 2),
		Position = origin - Vector3.new(0, THICK / 2, 0),
		Color = PLANKS,
		Material = Enum.Material.WoodPlanks,
	})
	seesaw.PrimaryPart = board

	-- Rails on the rising and falling edges, with gaps to slip through.
	for _, side in { -1, 1 } do
		for _, x in { -19, 0, 19 } do
			local rail = Build.part(seesaw, {
				Name = "Rail",
				Anchored = false,
				Size = Vector3.new(14, 1.5, 1),
				Position = origin + Vector3.new(x, 0.75, side * (HALF - 0.5)),
				Color = RAIL,
			})
			weld(board, rail)
		end
	end

	-- Barrel bumpers welded to the board.
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local barrel = Build.part(seesaw, {
				Name = "Barrel",
				Anchored = false,
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(3, 4, 4),
				CFrame = CFrame.new(origin + Vector3.new(sx * 13, 1.5, sz * 13)) * CFrame.Angles(0, 0, math.rad(90)),
				Color = BARREL,
				Material = Enum.Material.Neon,
				Tags = { Tags.Knockback },
				Attributes = { Force = 40, Up = 16 },
			})
			weld(board, barrel)
		end
	end

	-- Hinge axis X: the +Z and -Z edges go up and down.
	seesaw:SetAttribute("Axis", "X")
	seesaw:SetAttribute("Amplitude", TILT)
	seesaw:SetAttribute("Period", PERIOD)
	seesaw.Parent = model
	seesaw:AddTag(Tags.Tilter)

	-- Fulcrum: a wedge under the middle. Its top sits below the board's
	-- underside even at full tilt (4 wide along Z, so at most 0.3 lower).
	Build.part(model, {
		Name = "Fulcrum",
		Shape = Enum.PartType.Wedge,
		Size = Vector3.new(HALF * 2 - 6, 10, 4),
		CFrame = CFrame.new(origin + Vector3.new(0, -THICK - 0.5 - 5, 0)),
		Color = FULCRUM,
		Material = Enum.Material.Metal,
		CanCollide = false,
		CanQuery = false,
	})
	-- Hinge pins poking out of each side (scenery, beyond the board).
	for _, side in { -1, 1 } do
		Build.part(model, {
			Name = "HingePin",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(4, 3, 3),
			Position = origin + Vector3.new(side * (HALF + 2), -THICK / 2, 0),
			Color = C.bumper,
			Material = Enum.Material.Metal,
			CanCollide = false,
			CanQuery = false,
		})
	end

	Build.spawnRing(model, origin + Vector3.new(0, 3.5, 0), 18, 24)
	Build.sign(model, "SEESAW SHOWDOWN", origin + Vector3.new(0, 16, HALF + 10), origin, Vector2.new(34, 6))

	Obstacles.hazardFloor(model, origin + Vector3.new(0, -25, 0), Vector2.new(160, 160), PIT)
end

return {
	id = "SeesawShowdown",
	displayName = "Seesaw Showdown",
	mode = "Bomb",
	description = "Pass the bomb on a giant see-saw. Uphill is slow, downhill is fast!",
	rounds = true,
	final = false,
	minPlayers = 4,
	weight = 0.9,
	timeLimit = 60,
	botArea = { x = 0, z = 0, radius = HALF - 7, margin = 3 },
	build = build,
}
