--[[
	Tilt Trouble (race)
	===================
	A run across platforms that rock under your feet. Every platform here is
	tagged `Tilter` (see SurfaceService): an unanchored part on a servo
	hinge through its centre, rocking a few degrees either side of level.
	Time your jumps for when the next platform is flat.

	Layout (relative to the map origin, players run toward +Z):
	  z -20..20   start plaza, top at y 0 (spawn grid for 24)
	  z  23..88   four planks that rock side to side (3-stud gaps)
	  z  90..104  Rest Island                       checkpoint 1
	  z 106..183  two lanes of long planks that rock nose to tail
	  z 186..200  Calm Island                       checkpoint 2
	  z 202..236  wobble grid: 3 x 3 small platforms, each rocking its own way
	  z 240..270  finish plaza (finish arch at z 250)
	  Slime (Hazard) at y -20 under everything: a fall sends you back to
	  your checkpoint.

	All platform tops are level at y 0 when flat.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tags = require(ReplicatedStorage.Shared.Tags)

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local C = Build.Colors

local THICK = 1.5

-- One rocking platform whose top is at y 0 when level.
local function tilter(parent: Instance, center: Vector3, size: Vector2, axis: string, amplitude: number, period: number, phase: number, color: Color3)
	return Build.part(parent, {
		Name = "Tilter",
		Anchored = false,
		Size = Vector3.new(size.X, THICK, size.Y),
		Position = center - Vector3.new(0, THICK / 2, 0),
		Color = color,
		Tags = { Tags.Tilter },
		Attributes = { Axis = axis, Amplitude = amplitude, Period = period, Phase = phase },
	})
end

local function build(model: Model, origin: Vector3)
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z)
	end

	-- Start plaza -------------------------------------------------------------------
	Build.box(model, "StartPlaza", at(0, -1, 0), Vector3.new(48, 2, 40), C.floorAlt)
	Build.spawnGrid(model, at(0, 0, 2), Vector3.zAxis, 24, 5)
	Build.sign(model, "TILT TROUBLE", at(0, 13, -18), at(0, 13, 40), Vector2.new(30, 7))

	-- Section 1: side-to-side planks ---------------------------------------------------
	-- Axis "Z": the hinge runs along the course, so the plank rolls left/right.
	for i, z in { 30, 47, 64, 81 } do
		tilter(model, at(0, 0, z), Vector2.new(18, 14), "Z", 14, 4, (i - 1) * 0.25, if i % 2 == 0 then C.mint else C.sky)
	end

	-- Rest Island -------------------------------------------------------------------------
	Build.box(model, "RestIsland", at(0, -1, 97), Vector3.new(36, 2, 14), C.floorAlt)
	Obstacles.checkpoint(model, at(0, 0, 97), 36, 1)

	-- Section 2: two lanes of nose-to-tail planks -----------------------------------------
	-- Axis "X": the hinge runs across the course, so the far end dips and rises.
	for lane, x in { -9, 9 } do
		for i, z in { 118, 145, 172 } do
			local phase = (i - 1) * 0.33 + (lane - 1) * 0.5
			tilter(model, at(x, 0, z), Vector2.new(10, 24), "X", 10, 5, phase, if lane == 1 then C.peach else C.grape)
		end
	end

	-- Calm Island ---------------------------------------------------------------------------
	Build.box(model, "CalmIsland", at(0, -1, 193), Vector3.new(36, 2, 14), C.floorAlt)
	Obstacles.checkpoint(model, at(0, 0, 193), 36, 2)

	-- Section 3: wobble grid ------------------------------------------------------------------
	for row = 0, 2 do
		for col = -1, 1 do
			local axis = if (row + col) % 2 == 0 then "X" else "Z"
			local phase = ((row * 3 + col + 1) * 0.37) % 1
			tilter(model, at(col * 12, 0, 207 + row * 12), Vector2.new(10, 10), axis, 18, 3, phase, C.platform)
		end
	end

	-- Finish plaza -------------------------------------------------------------------------------
	Build.box(model, "FinishPlaza", at(0, -1, 255), Vector3.new(48, 2, 30), C.finish)
	Obstacles.finishArch(model, at(0, 0, 250), 40)

	Obstacles.hazardFloor(model, at(0, -20, 125), Vector2.new(160, 340))
end

return {
	id = "TiltTrouble",
	displayName = "Tilt Trouble",
	mode = "Race",
	description = "Every platform rocks. Jump when the next one is level!",
	rounds = true,
	final = true,
	minPlayers = 1,
	weight = 1,
	timeLimit = 140,
	-- AI contestants: middle of each plank, then the left lane of long
	-- planks (careful) or the right one (bold), then the grid's middle.
	botRoute = {
		{ x = 0, z = 20, spread = 14 },
		{ x = 0, z = 30, spread = 4 },
		{ x = 0, z = 47, spread = 4 },
		{ x = 0, z = 64, spread = 4 },
		{ x = 0, z = 81, spread = 4 },
		{ x = 0, z = 97, spread = 12 },
		{
			branch = {
				{ risk = 0.3, points = { { x = -9, z = 108, spread = 2 }, { x = -9, z = 145, spread = 2 }, { x = -9, z = 182, spread = 2 } } },
				{ risk = 0.7, points = { { x = 9, z = 108, spread = 2 }, { x = 9, z = 145, spread = 2 }, { x = 9, z = 182, spread = 2 } } },
			},
		},
		{ x = 0, z = 193, spread = 12 },
		{ x = 0, z = 207, spread = 2 },
		{ x = 0, z = 219, spread = 2 },
		{ x = 0, z = 231, spread = 2 },
		{ x = 0, z = 255, spread = 12 },
	},
	build = build,
}
