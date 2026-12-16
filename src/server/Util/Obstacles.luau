--[[
	Obstacles
	=========
	Ready-made obstacle pieces for code-built maps. Each one is just parts
	with the right tags and attributes; the behaviour comes from
	SurfaceService (server) and SurfaceEffects (client), so a piece built
	here behaves exactly like one built by hand in Studio.

		local Obstacles = require(script.Parent.Parent.Util.Obstacles)
		Obstacles.sweeper(model, origin + Vector3.new(0, 1.6, 40), 30, 1.2)
		Obstacles.hammer(model, origin + Vector3.new(0, 17, 80), 8, { phase = 0.25 })

	Unanchored moving pieces (sweepers, hammers, discs, walls) are driven by
	physics constraints on the server so characters standing on or hit by
	them get real velocity.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tags = require(ReplicatedStorage.Shared.Tags)

local Build = require(script.Parent.Build)

local Obstacles = {}

local C = Build.Colors

local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = a
end
Obstacles.weld = weld

-- A bar spinning flat around its centre (knocks you over; jump it).
-- Put the bar centre about 1.6 above the floor so it can be jumped
-- (Tumble Royale has no crouch, so never hang one at head height).
function Obstacles.sweeper(parent: Instance, center: Vector3, length: number, speed: number, color: Color3?): BasePart
	-- Decorative hub post from the floor (about 1.6 below the bar) to just
	-- above the bar. Non-colliding so the bar can pass through it.
	Build.part(parent, {
		Name = "SweeperHub",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(3.4, 3.5, 3.5),
		CFrame = CFrame.new(center + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = C.edge,
		CanCollide = false,
	})
	return Build.part(parent, {
		Name = "SweeperBar",
		Anchored = false,
		Size = Vector3.new(length, 1.6, 1.6),
		Position = center,
		Color = color or C.spinner,
		Tags = { Tags.Spinner, Tags.Knockback },
		Attributes = { Speed = speed, Axis = "Y", Force = 50, Up = 24 },
	})
end

export type HammerOptions = {
	amplitude: number?, -- degrees
	period: number?,
	phase: number?, -- 0..1
	axis: string?, -- hinge axis: "Z" swings left-right across a +Z course
	headSize: Vector3?,
	gantryWidth: number?, -- distance between the two posts
	floorY: number?, -- top of the floor the gantry stands on
	color: Color3?,
}

-- A pendulum hammer hanging from a gantry. `pivot` is the hinge point.
function Obstacles.hammer(parent: Instance, pivot: Vector3, armLength: number, options: HammerOptions?): Model
	local o = options or {}
	local head = o.headSize or Vector3.new(6, 4, 4)
	local width = o.gantryWidth or 28
	local floorY = o.floorY or (pivot.Y - armLength - head.Y - 1)

	-- Gantry (decorative frame, anchored).
	local postHeight = pivot.Y + 1.5 - floorY
	for _, side in { -1, 1 } do
		Build.box(
			parent,
			"GantryPost",
			Vector3.new(pivot.X + side * width / 2, floorY + postHeight / 2, pivot.Z),
			Vector3.new(1.5, postHeight, 1.5),
			C.edge
		)
	end
	Build.box(parent, "GantryBeam", Vector3.new(pivot.X, pivot.Y + 1.5, pivot.Z), Vector3.new(width + 1.5, 1.5, 1.5), C.edge)

	local model = Instance.new("Model")
	model.Name = "Hammer"
	local arm = Build.part(model, {
		Name = "Arm",
		Anchored = false,
		Size = Vector3.new(0.8, armLength, 0.8),
		Position = pivot - Vector3.new(0, armLength / 2, 0),
		Color = C.sign,
	})
	local headPart = Build.part(model, {
		Name = "Head",
		Anchored = false,
		Size = head,
		Position = pivot - Vector3.new(0, armLength + head.Y / 2, 0),
		Color = o.color or C.bumper,
		Tags = { Tags.Knockback },
		Attributes = { Force = 70, Up = 26 },
	})
	weld(arm, headPart)
	model.PrimaryPart = arm
	model:SetAttribute("Amplitude", o.amplitude or 65)
	model:SetAttribute("Period", o.period or 2.8)
	model:SetAttribute("Phase", o.phase or 0)
	model:SetAttribute("Axis", o.axis or "Z")
	model.Parent = parent
	model:AddTag(Tags.Swinger)
	return model
end

-- A flat round platform spinning around its vertical axis. Top at center.Y.
function Obstacles.spinningDisc(parent: Instance, center: Vector3, diameter: number, speed: number, color: Color3?): BasePart
	local thickness = 1.5
	return Build.part(parent, {
		Name = "SpinningDisc",
		Anchored = false,
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(thickness, diameter, diameter),
		CFrame = CFrame.new(center - Vector3.new(0, thickness / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = color or C.grape,
		-- A cylinder's round faces are on its local X axis, so it spins on X.
		Tags = { Tags.Spinner },
		Attributes = { Speed = speed, Axis = "X" },
	})
end

-- A wall that slides back and forth along world X. `center` is its middle.
function Obstacles.movingWall(parent: Instance, center: Vector3, size: Vector3, travel: number, period: number, phase: number?): BasePart
	return Build.part(parent, {
		Name = "MovingWall",
		Anchored = false,
		Size = size,
		Position = center,
		Color = C.peach,
		Tags = { Tags.MovingPlatform },
		Attributes = { Axis = "X", Travel = travel, Period = period, Phase = phase or 0 },
	})
end

-- A flat glowing bounce pad, top at pos.Y.
function Obstacles.bouncePad(parent: Instance, pos: Vector3, diameter: number, power: number): BasePart
	return Build.part(parent, {
		Name = "BouncePad",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.6, diameter, diameter),
		CFrame = CFrame.new(pos - Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = C.bounce,
		Material = Enum.Material.Neon,
		Tags = { Tags.Bouncy },
		Attributes = { Power = power },
	})
end

-- A round bumper post standing on the floor at `base`.
function Obstacles.bumper(parent: Instance, base: Vector3, diameter: number, height: number, force: number?): BasePart
	return Build.part(parent, {
		Name = "Bumper",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(height, diameter, diameter),
		CFrame = CFrame.new(base + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = C.bumper,
		Material = Enum.Material.Neon,
		Tags = { Tags.Knockback },
		Attributes = { Force = force or 60, Up = 18 },
	})
end

-- A full-width invisible checkpoint strip across a +Z course.
function Obstacles.checkpoint(parent: Instance, center: Vector3, width: number, order: number): BasePart
	return Build.zone(
		parent,
		"Checkpoint" .. order,
		CFrame.new(center + Vector3.new(0, 3, 0)),
		Vector3.new(width, 6, 4),
		{ Tags.Checkpoint },
		{ Order = order }
	)
end

-- Finish arch + Finish volume across a +Z course at `center` (floor level).
function Obstacles.finishArch(parent: Instance, center: Vector3, width: number)
	local half = width / 2
	Build.box(parent, "ArchLeft", center + Vector3.new(-half, 7, 0), Vector3.new(3, 14, 3), C.edge)
	Build.box(parent, "ArchRight", center + Vector3.new(half, 7, 0), Vector3.new(3, 14, 3), C.edge)
	Build.box(parent, "ArchTop", center + Vector3.new(0, 15, 0), Vector3.new(width + 3, 3, 3), C.edge)
	Build.sign(parent, "FINISH", center + Vector3.new(0, 15, -1.8), center + Vector3.new(0, 15, -100), Vector2.new(width * 0.45, 3))
	Build.zone(parent, "FinishLine", CFrame.new(center + Vector3.new(0, 4, 2)), Vector3.new(width - 2, 8, 4), { Tags.Finish })
end

-- Slime/lava sheet under a course (falling into it = back to checkpoint).
function Obstacles.hazardFloor(parent: Instance, center: Vector3, size: Vector2, color: Color3?): BasePart
	return Build.part(parent, {
		Name = "HazardFloor",
		Size = Vector3.new(size.X, 2, size.Y),
		Position = center,
		Color = color or C.slime,
		Material = Enum.Material.Neon,
		Transparency = 0.1,
		Tags = { Tags.Hazard },
	})
end

return Obstacles
