--[[
	TestArenaBuilder
	================
	Builds the Phase 1 movement test playground in code, so a fresh Rojo
	build is playable with zero manual Studio work. Every special surface
	appears once, with a sign, laid out as one straight runway along +Z:

	  z    0  Spawn pad
	  z   50  Jump steps (3, 5, 7 studs) - which heights are reachable?
	  z   90  Gap jumps (8, 12, 18 studs) - 18 needs a running dive
	  z  169  Ice patch (Slippery)
	  z  209  Conveyor belts (one with, one against)
	  z  259  Wind tunnel (WindZone pushing sideways)
	  z  319  Bounce pads up to a high ledge (Bouncy)
	  z  372  Spinning sweeper bar (Spinner + Knockback)
	  z  428  Bumper posts (Knockback)
	  z  480  Moving platforms over lava (MovingPlatform + Hazard)
	  z  544  Finish pad (green pad returns you to the lobby)

	Reached from the lobby's practice pad. The start pad and invisible
	strips at z 165 / 369 / 486 are checkpoints: falls send you back to the
	last one you crossed.

	Disable with Config.World.BuildTestArena = false.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Tags = require(ReplicatedStorage.Shared.Tags)

local TestArenaBuilder = {}

-- Soft, saturated party palette.
local COLORS = {
	floor = Color3.fromRGB(236, 232, 255),
	floorAlt = Color3.fromRGB(205, 196, 255),
	edge = Color3.fromRGB(122, 92, 255),
	ice = Color3.fromRGB(170, 230, 255),
	conveyor = Color3.fromRGB(60, 60, 80),
	bounce = Color3.fromRGB(255, 120, 200),
	wind = Color3.fromRGB(150, 255, 230),
	hazard = Color3.fromRGB(255, 90, 40),
	spinner = Color3.fromRGB(255, 200, 60),
	bumper = Color3.fromRGB(255, 80, 110),
	platform = Color3.fromRGB(110, 220, 140),
	finish = Color3.fromRGB(255, 215, 90),
	sign = Color3.fromRGB(40, 30, 80),
}

local arena: Folder

local function part(props: { [string]: any }): BasePart
	local className = props.ClassName or "Part"
	local p = Instance.new(className) :: BasePart
	p.Anchored = true
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for key, value in props do
		if key ~= "ClassName" and key ~= "Tags" and key ~= "Attributes" and key ~= "Parent" then
			(p :: any)[key] = value
		end
	end
	if props.Attributes then
		for name, value in props.Attributes do
			p:SetAttribute(name, value)
		end
	end
	p.Parent = props.Parent or arena
	-- Tag last, after attributes and parent, so systems see the final setup.
	if props.Tags then
		for _, tag in props.Tags do
			p:AddTag(tag)
		end
	end
	return p
end

local function floor(name: string, center: Vector3, size: Vector3, color: Color3?): BasePart
	return part({
		Name = name,
		Size = size,
		Position = center,
		Color = color or COLORS.floor,
	})
end

local function sign(text: string, position: Vector3)
	local post = part({
		Name = "Sign",
		Size = Vector3.new(14, 5, 0.6),
		Position = position,
		Color = COLORS.sign,
		CanCollide = false,
		CanQuery = false,
	})
	local gui = Instance.new("SurfaceGui")
	-- Front is the -Z face: the side players see while walking toward +Z.
	gui.Face = Enum.NormalId.Front
	gui.PixelsPerStud = 40
	gui.Parent = post
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Text = text
	label.Parent = gui
end

local function build()
	arena = Instance.new("Folder")
	arena.Name = "TestArena"
	arena.Parent = workspace

	local W = 40 -- runway width

	-- Spawn -----------------------------------------------------------------
	floor("SpawnPad", Vector3.new(0, -1, 0), Vector3.new(60, 2, 60), COLORS.floorAlt)
	-- Start pad. Players arrive from the lobby's practice pad. It is a
	-- checkpoint, so falling anywhere early on brings you back here.
	part({
		Name = "StartPad",
		Size = Vector3.new(12, 1, 12),
		Position = Vector3.new(0, 0.5, 0),
		Color = COLORS.edge,
		Tags = { Tags.Checkpoint },
		Attributes = { Order = 0 },
	})
	sign("MOVEMENT TEST ->\nCtrl / E / X: DIVE", Vector3.new(0, 6, 25))

	-- Runway that joins every station (each station sits on/over it).
	floor("Runway1", Vector3.new(0, -1, 60), Vector3.new(W, 2, 60))

	-- Jump steps --------------------------------------------------------------
	sign("JUMP STEPS 3 / 5 / 7", Vector3.new(0, 6, 38))
	for i, h in { 3, 5, 7 } do
		floor("Step" .. h, Vector3.new(-14 + (i - 1) * 14, h / 2, 50), Vector3.new(10, h, 10), COLORS.floorAlt)
	end

	-- Gap jumps (void between, lava below) -----------------------------------
	sign("GAPS 8 / 12 / 18 (dive!)", Vector3.new(0, 6, 82))
	local z = 90
	for _, gap in { 8, 12, 18 } do
		z += gap
		floor("GapLanding" .. gap, Vector3.new(0, -1, z + 6), Vector3.new(W, 2, 12), COLORS.floorAlt)
		z += 12
	end
	-- z is now the end of the last landing (~152)
	part({
		Name = "GapLava",
		Size = Vector3.new(W + 20, 1, 80),
		Position = Vector3.new(0, -14, 125),
		Color = COLORS.hazard,
		Material = Enum.Material.Neon,
		Tags = { Tags.Hazard },
	})

	-- Ice --------------------------------------------------------------------
	sign("ICE (Slippery)", Vector3.new(0, 6, 168))
	floor("IceApproach", Vector3.new(0, -1, 166.5), Vector3.new(W, 2, 5))
	part({
		Name = "IcePatch",
		Size = Vector3.new(W, 2, 40),
		Position = Vector3.new(0, -1, 189),
		Color = COLORS.ice,
		Material = Enum.Material.Ice,
		Tags = { Tags.Slippery },
	})

	-- Conveyors ---------------------------------------------------------------
	local convZ = 230 -- base spans z 209..259
	sign("CONVEYORS", Vector3.new(0, 6, 210))
	floor("ConveyorBase", Vector3.new(0, -1.2, 234), Vector3.new(W, 2, 50))
	part({
		Name = "ConveyorForward",
		Size = Vector3.new(14, 1, 46),
		CFrame = CFrame.lookAt(Vector3.new(-10, 0.3, convZ + 4), Vector3.new(-10, 0.3, convZ + 100)),
		Color = COLORS.conveyor,
		Material = Enum.Material.DiamondPlate,
		Tags = { Tags.Conveyor },
		Attributes = { Speed = 14 },
	})
	part({
		Name = "ConveyorBackward",
		Size = Vector3.new(14, 1, 46),
		CFrame = CFrame.lookAt(Vector3.new(10, 0.3, convZ + 4), Vector3.new(10, 0.3, convZ - 100)),
		Color = COLORS.conveyor,
		Material = Enum.Material.DiamondPlate,
		Tags = { Tags.Conveyor },
		Attributes = { Speed = 10 },
	})

	-- Wind tunnel ------------------------------------------------------------
	local windZ = 285 -- floor spans z 259..319
	sign("WIND (pushes left)", Vector3.new(0, 6, 261))
	floor("WindFloor", Vector3.new(0, -1, 289), Vector3.new(W, 2, 60))
	part({
		Name = "WindZone",
		Size = Vector3.new(W, 16, 30),
		Position = Vector3.new(0, 7, windZ + 4),
		Color = COLORS.wind,
		Transparency = 0.85,
		CanCollide = false,
		CanTouch = false,
		CastShadow = false,
		CollisionGroup = "Zones",
		Tags = { Tags.WindZone },
		Attributes = { Direction = Vector3.new(-1, 0, 0), Strength = 14 },
	})

	-- Bounce pads ------------------------------------------------------------
	local bounceZ = 340 -- floor spans z 319..366
	sign("BOUNCE PADS", Vector3.new(0, 6, 321))
	floor("BounceFloor", Vector3.new(0, -1, 342.5), Vector3.new(W, 2, 47))
	for i, x in { -12, 0, 12 } do
		part({
			ClassName = "Part",
			Name = "BouncePad" .. i,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(1, 9, 9),
			CFrame = CFrame.new(x, 0.5, bounceZ) * CFrame.Angles(0, 0, math.rad(90)),
			Color = COLORS.bounce,
			Material = Enum.Material.Neon,
			Tags = { Tags.Bouncy },
			Attributes = { Power = 85 + i * 10 },
		})
	end
	floor("HighLedge", Vector3.new(0, 18, bounceZ + 16), Vector3.new(W, 2, 10), COLORS.floorAlt)

	-- Spinning sweeper --------------------------------------------------------
	local spinZ = 400
	sign("SWEEPER (jump it!)", Vector3.new(0, 6, 367))
	part({
		Name = "SpinnerFloor",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(2, 56, 56),
		CFrame = CFrame.new(0, -1, spinZ) * CFrame.Angles(0, 0, math.rad(90)),
		Color = COLORS.floorAlt,
	})
	floor("SpinnerApproach", Vector3.new(0, -1, 369.5), Vector3.new(W, 2, 7))
	part({
		Name = "SweeperHub",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(6, 4, 4),
		CFrame = CFrame.new(0, 3, spinZ) * CFrame.Angles(0, 0, math.rad(90)),
		Color = COLORS.edge,
		-- The sweeper bar passes through the hub, so the hub must not collide.
		CanCollide = false,
	})
	part({
		Name = "SweeperBar",
		Anchored = false,
		Size = Vector3.new(50, 1.6, 1.6),
		Position = Vector3.new(0, 1.6, spinZ),
		Color = COLORS.spinner,
		CustomPhysicalProperties = PhysicalProperties.new(20, 0.3, 0.5),
		Tags = { Tags.Spinner, Tags.Knockback },
		Attributes = { Speed = 1.4, Axis = "Y", Force = 55, Up = 26 },
	})

	-- Bumpers -------------------------------------------------------------------
	local bumpZ = 454 -- floor spans z 428..480
	sign("BUMPERS", Vector3.new(0, 6, 430))
	floor("BumperFloor", Vector3.new(0, -1, 454), Vector3.new(W, 2, 52))
	for i, pos in { Vector3.new(-10, 0, bumpZ - 8), Vector3.new(8, 0, bumpZ), Vector3.new(-4, 0, bumpZ + 12) } do
		part({
			Name = "Bumper" .. i,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(6, 6, 6),
			CFrame = CFrame.new(pos + Vector3.new(0, 3, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = COLORS.bumper,
			Material = Enum.Material.Neon,
			Tags = { Tags.Knockback },
			Attributes = { Force = 70, Up = 18 },
		})
	end

	-- Moving platforms over lava --------------------------------------------
	local moveZ = 520
	sign("MOVING PLATFORMS", Vector3.new(0, 6, 482))
	floor("PlatformStart", Vector3.new(0, -1, 486), Vector3.new(W, 2, 12))
	for i = 1, 3 do
		part({
			Name = "MovingPlatform" .. i,
			Anchored = false,
			Size = Vector3.new(12, 1.5, 12),
			Position = Vector3.new(0, -0.75, 500 + (i - 1) * 16),
			Color = COLORS.platform,
			CustomPhysicalProperties = PhysicalProperties.new(10, 0.6, 0),
			Tags = { Tags.MovingPlatform },
			Attributes = { Axis = "X", Travel = 24, Period = 4 + i, Phase = i * 0.25 },
		})
	end
	part({
		Name = "PlatformLava",
		Size = Vector3.new(W + 40, 1, 60),
		Position = Vector3.new(0, -12, moveZ),
		Color = COLORS.hazard,
		Material = Enum.Material.Neon,
		Tags = { Tags.Hazard },
	})

	-- Finish -------------------------------------------------------------------
	floor("FinishPad", Vector3.new(0, -1, 559), Vector3.new(W + 10, 2, 30), COLORS.finish)
	sign("FINISH! Green pad = back to lobby", Vector3.new(0, 6, 572))
	part({
		Name = "BackToLobbyPad",
		Size = Vector3.new(10, 0.5, 10),
		Position = Vector3.new(0, 0.25, 562),
		Color = Color3.fromRGB(140, 240, 200),
		Material = Enum.Material.Neon,
		Tags = { Tags.Teleporter },
		Attributes = { Destination = Config.Places.LobbyCenter + Vector3.new(0, 2, 0), SetCheckpoint = false },
	})

	-- Checkpoints (invisible walk-through strips). Falling or touching lava
	-- puts you back on the last one you crossed.
	for order, checkpointZ in { [1] = 165, [2] = 369, [3] = 486 } do
		part({
			Name = "Checkpoint" .. order,
			Size = Vector3.new(W, 6, 3),
			Position = Vector3.new(0, 3, checkpointZ),
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
			Tags = { Tags.Checkpoint },
			Attributes = { Order = order },
		})
	end
end

function TestArenaBuilder.init()
	if not Config.World.BuildTestArena then
		return
	end
	if workspace:FindFirstChild("TestArena") then
		return -- already built (e.g. saved into the place file)
	end
	build()
end

return TestArenaBuilder
