--[[
	Spin City (race)
	================
	The first full course (Phase 3). Everything spins, swings or slides.
	Original layout and names; built with Util/Build + Util/Obstacles.

	Layout (relative to the map origin, players run toward +Z, floor top y 0):
	  z -20..20   Start plaza (spawn grid for 24)
	  z  20..92   Turnstile Alley: two big ground sweepers + two small
	              turnstiles between them (jump the bars)
	  z  92..104  Junction plaza                        checkpoint 1 (z 96)
	  z 104..164  Route split, pick a lane:
	                left   "Belt Lane": fast forward conveyor, walls slide across
	                centre "Saucer Hop": three spinning discs over slime
	                right  "Sky Bridge" shortcut: bounce pad up to a narrow
	                       bridge (y 12) with one hammer, drop down at the end
	  z 164..176  Junction plaza                        checkpoint 2 (z 170)
	  z 176..236  Hammer Row: bridge under three pendulum hammers, plus a
	              narrow "Tightrope" beam along the left edge that the
	              hammers never reach (safe but easy to fall off)
	  z 236..248  Junction plaza                        checkpoint 3 (z 240)
	  z 252..296  The Turntable: a big slow disc with bumper posts riding on it
	  z 300..330  Final belt (forward conveyor) with bumpers
	  z 330..360  Ramp up to the finish plaza (y 10)
	  z 360..392  Finish plaza, Finish line at z 376
	  Slime (Hazard) under everything: falling = back to the last checkpoint.

	Tuning notes (see docs/05-known-issues.md): bounce-pad reach onto the
	Sky Bridge, hammer timing and Turntable speed are first guesses and need
	a Studio playtest.
]]

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Tags = require(ReplicatedStorage.Shared.Tags)

local C = Build.Colors
local W = 40 -- main course width

local function build(model: Model, origin: Vector3)
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z)
	end
	-- Floor slab whose TOP is at y = top, spanning z0..z1.
	local function slab(name: string, x: number, width: number, z0: number, z1: number, top: number?, color: Color3?): BasePart
		local t = top or 0
		return Build.box(model, name, at(x, t - 1, (z0 + z1) / 2), Vector3.new(width, 2, z1 - z0), color)
	end
	local function plaza(name: string, z0: number, z1: number, checkpointOrder: number?, checkpointZ: number?)
		slab(name, 0, 52, z0, z1, 0, C.floorAlt)
		if checkpointOrder and checkpointZ then
			Obstacles.checkpoint(model, at(0, 0, checkpointZ), 52, checkpointOrder)
		end
	end

	-- Start plaza ---------------------------------------------------------------
	slab("StartPlaza", 0, 52, -20, 20, 0, C.floorAlt)
	Build.spawnGrid(model, at(0, 0, 6), Vector3.zAxis, 24, 5)
	Build.sign(model, "SPIN CITY", at(0, 13, 19), at(0, 13, -20), Vector2.new(30, 7))

	-- Turnstile Alley -------------------------------------------------------------
	slab("TurnstileAlley", 0, W, 20, 92, 0, C.floor)
	-- Big sweepers (radius 15) and small turnstiles (radius 6) are spaced so
	-- their circles never overlap: two spinning parts must never touch.
	Obstacles.sweeper(model, at(0, 1.6, 38), 30, 1.1)
	Obstacles.sweeper(model, at(-12, 1.6, 56), 12, -2.2, C.mint)
	Obstacles.sweeper(model, at(12, 1.6, 56), 12, 2.2, C.mint)
	Obstacles.sweeper(model, at(0, 1.6, 74), 30, -1.5)
	-- Low side rails so the alley reads as a corridor (not walls: you can
	-- still be knocked over them into the slime).
	for _, side in { -1, 1 } do
		Build.box(model, "AlleyRail", at(side * (W / 2 - 0.5), 0.5, 56), Vector3.new(1, 1, 72), C.edge)
	end

	-- Junction 1 -------------------------------------------------------------------
	plaza("Junction1", 92, 104, 1, 96)
	Build.sign(model, "PICK A LANE", at(0, 12, 103), at(0, 12, 0), Vector2.new(22, 4))

	-- Route split: three lanes over the slime --------------------------------------
	local LANE = 12
	local LEFT, MID, RIGHT = -16, 0, 16
	local splitZ0, splitZ1 = 104, 164

	-- Left: Belt Lane. Conveyor pushes you forward (Speed 14, faster than
	-- walking) while walls slide across the belt to shove you off.
	Build.part(model, {
		Name = "BeltLane",
		Size = Vector3.new(LANE, 2, splitZ1 - splitZ0),
		-- lookAlong +Z so the belt's LookVector (its push direction) is forward.
		CFrame = CFrame.lookAlong(at(LEFT, -1, (splitZ0 + splitZ1) / 2), Vector3.zAxis),
		Color = C.conveyor,
		Tags = { Tags.Conveyor },
		Attributes = { Speed = 14 },
	})
	for i, z in { 116, 130, 144, 156 } do
		-- Wall 5 wide slides 9 studs across a 12-wide lane: there is always a
		-- gap on one side, but it moves.
		Obstacles.movingWall(model, at(LEFT, 2.6, z), Vector3.new(5, 5, 1.5), 9, 2.2 + i * 0.25, i * 0.27)
	end

	-- Centre: Saucer Hop. Three spinning discs, 5-6 stud gaps between them.
	-- The last one stops 2 studs short of Junction 2 so it never rubs the
	-- anchored plaza.
	slab("SaucerStep", MID, LANE, splitZ0, 108, 0, C.floorAlt)
	for i, z in { 116, 136, 155 } do
		local speed = if i == 2 then -0.9 else 0.9
		Obstacles.spinningDisc(model, at(MID, 0, z), 14, speed)
	end

	-- Right: Sky Bridge shortcut. Bounce pad on a short stub, bridge at y 12.
	slab("SkyStub", RIGHT, LANE, splitZ0, 110, 0, C.floorAlt)
	Obstacles.bouncePad(model, at(RIGHT, 0.3, 107), 8, 95)
	slab("SkyBridge", RIGHT, 6, 116, 166, 12, C.sky)
	Obstacles.hammer(model, at(RIGHT, 22, 141), 6.5, {
		amplitude = 70,
		period = 2.4,
		phase = 0.5,
		headSize = Vector3.new(5, 3, 3),
		gantryWidth = 24,
		floorY = -14,
		color = C.hazard,
	})

	-- Dividers make the lane choice obvious from the junction.
	for _, x in { -8, 8 } do
		Build.box(model, "LanePost", at(x, 3, 105), Vector3.new(1.5, 6, 1.5), C.edge)
	end

	-- Junction 2 ---------------------------------------------------------------------
	plaza("Junction2", 164, 176, 2, 170)

	-- Hammer Row ---------------------------------------------------------------------
	slab("HammerBridge", 0, 14, 176, 236, 0, C.floor)
	-- Tightrope: 2 wide, 7 studs left of the bridge edge. Hammer heads are
	-- well above head height by the time they swing that far out.
	slab("Tightrope", -14, 2, 176, 236, 0, C.grape)
	for i, z in { 188, 206, 224 } do
		Obstacles.hammer(model, at(0, 16, z), 11.5, {
			amplitude = 65,
			period = 2.8,
			phase = (i - 1) / 3,
			gantryWidth = 36,
			floorY = -14,
		})
	end

	-- Junction 3 ---------------------------------------------------------------------
	plaza("Junction3", 236, 248, 3, 240)

	-- The Turntable ----------------------------------------------------------------
	-- A Model whose PrimaryPart is the disc; bumper posts are welded on and
	-- ride round with it. The Spinner tag goes on the Model.
	local turntable = Instance.new("Model")
	turntable.Name = "Turntable"
	local disc = Build.part(turntable, {
		Name = "Disc",
		Anchored = false,
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1.5, 44, 44),
		CFrame = CFrame.new(at(0, -0.75, 274)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = C.platform,
	})
	turntable.PrimaryPart = disc
	for k = 0, 5 do
		local angle = k * math.pi / 3
		local radius = if k % 2 == 0 then 14 else 8
		local post = Build.part(turntable, {
			Name = "TurntableBumper",
			Anchored = false,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(4, 4, 4),
			CFrame = CFrame.new(at(math.cos(angle) * radius, 2, 274 + math.sin(angle) * radius))
				* CFrame.Angles(0, 0, math.rad(90)),
			Color = C.bumper,
			Material = Enum.Material.Neon,
			Tags = { Tags.Knockback },
			Attributes = { Force = 55, Up = 16 },
		})
		Obstacles.weld(disc, post)
	end
	turntable:SetAttribute("Speed", 0.45)
	turntable:SetAttribute("Axis", "X") -- cylinder's round faces are on local X
	turntable.Parent = model
	turntable:AddTag(Tags.Spinner)

	-- Final belt and ramp -------------------------------------------------------------
	Build.part(model, {
		Name = "FinalBelt",
		Size = Vector3.new(W, 2, 30),
		CFrame = CFrame.lookAlong(at(0, -1, 315), Vector3.zAxis),
		Color = C.conveyor,
		Tags = { Tags.Conveyor },
		Attributes = { Speed = 10 },
	})
	for _, spot in { Vector3.new(-10, 0, 308), Vector3.new(6, 0, 314), Vector3.new(-2, 0, 322), Vector3.new(13, 0, 324) } do
		Obstacles.bumper(model, at(spot.X, spot.Y, spot.Z), 3, 3, 45)
	end
	local rise, run = 10, 30
	Build.part(model, {
		Name = "FinishRamp",
		Size = Vector3.new(W, 2, math.sqrt(rise * rise + run * run)),
		CFrame = CFrame.new(at(0, rise / 2 - 1, 345)) * CFrame.Angles(-math.atan2(rise, run), 0, 0),
		Color = C.floor,
	})

	-- Finish plaza ---------------------------------------------------------------------
	slab("FinishPlaza", 0, 52, 360, 392, rise, C.finish)
	Obstacles.finishArch(model, at(0, rise, 376), W)

	-- Slime under everything --------------------------------------------------------
	Obstacles.hazardFloor(model, at(0, -14, 186), Vector2.new(170, 440))
end

return {
	id = "SpinCity",
	displayName = "Spin City",
	mode = "Race",
	description = "Jump the turnstiles, pick a lane, dodge the hammers, ride the Turntable.",
	rounds = true,
	final = true,
	minPlayers = 1,
	weight = 2,
	timeLimit = 180,
	-- AI contestants (Phase 8). Bots never take the Sky Bridge bounce pad
	-- (a long blind jump); bolder bots pick the spinning discs and the
	-- tightrope, careful ones the belt lane and the hammer bridge.
	botRoute = {
		{ x = 0, z = 24, spread = 30 },
		{ x = 0, z = 90, spread = 26 },
		{ x = 0, z = 98, spread = 10 },
		{
			branch = {
				{ risk = 0.25, points = { { x = -16, z = 107, spread = 4 }, { x = -16, z = 163, spread = 4 } } },
				{ risk = 0.7, points = { { x = 0, z = 107, spread = 3 }, { x = 0, z = 163, spread = 3 } } },
			},
		},
		{ x = 0, z = 170, spread = 10 },
		{
			branch = {
				{ risk = 0.35, points = { { x = 0, z = 178, spread = 6 }, { x = 0, z = 235, spread = 6 } } },
				{ risk = 0.85, points = { { x = -14, z = 178, spread = 0 }, { x = -14, z = 235, spread = 0 } } },
			},
		},
		{ x = 0, z = 242, spread = 8 },
		{ x = 0, z = 274, spread = 12 },
		{ x = 0, z = 302, spread = 8 },
		{ x = 0, z = 330, spread = 10 },
		{ x = 0, z = 362, spread = 10 },
		{ x = 0, z = 378, spread = 12 },
	},
	build = build,
}
