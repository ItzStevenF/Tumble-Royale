--[[
	SurfaceService
	==============
	Gives tagged map parts their server-side behaviour. Works for parts that
	exist at startup AND parts added later (maps load at runtime in Phase 3+).

	Server-side tags (see Shared/Tags.luau for the full table):
	  Slippery        low-friction floor (Humanoids honour floor friction)
	  Conveyor        anchored part that carries characters along LookVector
	  Spinner         unanchored part/model spun by a hinge motor
	  MovingPlatform  unanchored part/model moved back and forth by physics
	  Hazard          touching it reports a fall (CharacterService.reportFall)
	  Swinger         unanchored arm swung like a pendulum around its top end
	  Tilter          unanchored platform rocking about its centre (see-saw)

	Why physics constraints instead of tweening CFrame?
	A Humanoid only rides a platform whose movement the physics engine
	knows about (velocity). Tweened/CFramed parts teleport each frame and
	characters slide off or jitter. Constraints give real velocity.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Tags = require(ReplicatedStorage.Shared.Tags)

local CharacterService = require(script.Parent.CharacterService)
local Contestants = require(script.Parent.Parent.Match.Contestants)

local SurfaceService = {}

local cfg = Config.Surfaces

-- Returns the part constraints should attach to: the part itself, or a
-- model's PrimaryPart (the rest of the model must be welded to it).
local function rootPartOf(instance: Instance): BasePart?
	if instance:IsA("BasePart") then
		return instance
	elseif instance:IsA("Model") then
		return instance.PrimaryPart
	end
	return nil
end

local function axisVector(axis: any): Vector3
	if axis == "X" then
		return Vector3.xAxis
	elseif axis == "Z" then
		return Vector3.zAxis
	end
	return Vector3.yAxis
end

-- Server keeps ownership of moving obstacles so every client sees the same
-- motion and no player can take control of an obstacle.
local function keepServerOwned(part: BasePart)
	if part.Anchored then
		return
	end
	local ok, err = pcall(function()
		part:SetNetworkOwner(nil)
	end)
	if not ok then
		warn("[SurfaceService] SetNetworkOwner failed on", part:GetFullName(), err)
	end
end

-- Pivot helper: an anchored, invisible part that constraints hang from.
local function makeAnchor(name: string, cframe: CFrame, parent: Instance): BasePart
	local anchor = Instance.new("Part")
	anchor.Name = name
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.CFrame = cframe
	anchor.Parent = parent
	return anchor
end

--------------------------------------------------------------------------
-- Slippery
--------------------------------------------------------------------------
local function setupSlippery(instance: Instance)
	local parts = {}
	if instance:IsA("BasePart") then
		table.insert(parts, instance)
	else
		for _, d in instance:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(parts, d)
			end
		end
	end
	local friction = instance:GetAttribute("Friction") or cfg.Slippery.Friction
	local weight = instance:GetAttribute("FrictionWeight") or cfg.Slippery.FrictionWeight
	for _, part in parts do
		local current = part.CurrentPhysicalProperties
		part.CustomPhysicalProperties = PhysicalProperties.new(
			current.Density,
			friction,
			current.Elasticity,
			weight,
			current.ElasticityWeight
		)
	end
end

--------------------------------------------------------------------------
-- Conveyor (anchored part with a velocity carries characters)
--------------------------------------------------------------------------
local function setupConveyor(instance: Instance)
	local part = rootPartOf(instance)
	if not part then
		return
	end
	local function apply()
		local speed = instance:GetAttribute("Speed") or cfg.Conveyor.DefaultSpeed
		part.AssemblyLinearVelocity = part.CFrame.LookVector * speed
	end
	apply()
	instance:GetAttributeChangedSignal("Speed"):Connect(apply)
	part:GetPropertyChangedSignal("CFrame"):Connect(apply)
end

--------------------------------------------------------------------------
-- Spinner (hinge motor around an axis through the part's centre)
--------------------------------------------------------------------------
local function setupSpinner(instance: Instance)
	local part = rootPartOf(instance)
	if not part then
		warn("[SurfaceService] Spinner needs a BasePart or a Model with PrimaryPart:", instance:GetFullName())
		return
	end
	if part.Anchored then
		warn("[SurfaceService] Spinner must be unanchored:", part:GetFullName())
		return
	end

	local axis = axisVector(instance:GetAttribute("Axis"))
	local speed = instance:GetAttribute("Speed") or cfg.Spinner.DefaultSpeed

	-- Orient attachments so their X axis (the hinge axis) is the spin axis.
	-- Built with fromMatrix so a vertical axis works (no lookAt edge case).
	local x = part.CFrame:VectorToWorldSpace(axis).Unit
	local ref = if math.abs(x.Y) < 0.9 then Vector3.yAxis else Vector3.xAxis
	local y = (ref - x * ref:Dot(x)).Unit
	local z = x:Cross(y)
	local pivot = CFrame.fromMatrix(part.Position, x, y, z)

	local anchor = makeAnchor("SpinnerPivot", pivot, instance.Parent or workspace)
	local a0 = Instance.new("Attachment")
	a0.Name = "SpinnerA0"
	a0.Parent = anchor
	local a1 = Instance.new("Attachment")
	a1.Name = "SpinnerA1"
	a1.Parent = part
	a1.WorldCFrame = pivot

	local hinge = Instance.new("HingeConstraint")
	hinge.Name = "SpinnerMotor"
	hinge.ActuatorType = Enum.ActuatorType.Motor
	hinge.AngularVelocity = speed
	hinge.MotorMaxTorque = cfg.Spinner.DefaultTorque
	hinge.MotorMaxAcceleration = math.huge
	hinge.Attachment0 = a0
	hinge.Attachment1 = a1
	hinge.Parent = part

	instance:GetAttributeChangedSignal("Speed"):Connect(function()
		hinge.AngularVelocity = instance:GetAttribute("Speed") or cfg.Spinner.DefaultSpeed
	end)
	keepServerOwned(part)
end

--------------------------------------------------------------------------
-- Moving platform (smooth back-and-forth along an axis)
--------------------------------------------------------------------------
local movingPlatforms: { { part: BasePart, origin: CFrame, axis: Vector3, travel: number, period: number, align: AlignPosition, phase: number } } =
	{}

local function setupMovingPlatform(instance: Instance)
	local part = rootPartOf(instance)
	if not part then
		warn("[SurfaceService] MovingPlatform needs a BasePart or a Model with PrimaryPart:", instance:GetFullName())
		return
	end
	if part.Anchored then
		warn("[SurfaceService] MovingPlatform must be unanchored:", part:GetFullName())
		return
	end

	local origin = part.CFrame
	local axis = part.CFrame:VectorToWorldSpace(axisVector(instance:GetAttribute("Axis") or "X"))
	local travel = instance:GetAttribute("Travel") or cfg.MovingPlatform.DefaultTravel
	local period = instance:GetAttribute("Period") or cfg.MovingPlatform.DefaultPeriod
	local phase = instance:GetAttribute("Phase") or 0

	local attachment = Instance.new("Attachment")
	attachment.Name = "PlatformAttachment"
	attachment.Parent = part

	local align = Instance.new("AlignPosition")
	align.Mode = Enum.PositionAlignmentMode.OneAttachment
	align.Attachment0 = attachment
	align.MaxForce = math.huge
	align.MaxVelocity = math.huge
	align.Responsiveness = 60
	align.Position = origin.Position
	align.Parent = part

	local orient = Instance.new("AlignOrientation")
	orient.Mode = Enum.OrientationAlignmentMode.OneAttachment
	orient.Attachment0 = attachment
	orient.RigidityEnabled = true
	orient.CFrame = origin.Rotation
	orient.Parent = part

	keepServerOwned(part)
	table.insert(movingPlatforms, {
		part = part,
		origin = origin,
		axis = axis,
		travel = travel,
		period = period,
		align = align,
		phase = phase,
	})
end

local function updateMovingPlatforms()
	local now = workspace:GetServerTimeNow()
	for i = #movingPlatforms, 1, -1 do
		local p = movingPlatforms[i]
		if not p.part.Parent then
			table.remove(movingPlatforms, i)
			continue
		end
		-- Sine motion: centred on the start position, +-travel/2.
		local offset = math.sin((now / p.period + p.phase) * math.pi * 2) * p.travel * 0.5
		p.align.Position = p.origin.Position + p.axis * offset
	end
end

--------------------------------------------------------------------------
-- Swinger (pendulum: hammers, swinging logs). The pivot is the TOP centre
-- of the arm part; the arm hangs straight down when built.
--------------------------------------------------------------------------
type SwingerData = { part: BasePart, hinge: HingeConstraint, amplitude: number, period: number, phase: number }
local swingers: { SwingerData } = {}

-- Shared by Swinger (pivot at the top of the part) and Tilter (pivot at
-- the centre). Both are a servo hinge whose target angle follows a sine.
local function setupRocker(instance: Instance, kind: string, defaults: { [string]: number }, atTop: boolean)
	local part = rootPartOf(instance)
	if not part then
		warn("[SurfaceService]", kind, "needs a BasePart or a Model with PrimaryPart:", instance:GetFullName())
		return
	end
	if part.Anchored then
		warn("[SurfaceService]", kind, "must be unanchored:", part:GetFullName())
		return
	end
	local amplitude = instance:GetAttribute("Amplitude") or defaults.DefaultAmplitude -- degrees
	local period = instance:GetAttribute("Period") or defaults.DefaultPeriod
	local phase = instance:GetAttribute("Phase") or 0

	local centre = if atTop then part.CFrame * CFrame.new(0, part.Size.Y / 2, 0) else part.CFrame
	local x = part.CFrame:VectorToWorldSpace(axisVector(instance:GetAttribute("Axis") or "X")).Unit
	local ref = if math.abs(x.Y) < 0.9 then Vector3.yAxis else Vector3.xAxis
	local y = (ref - x * ref:Dot(x)).Unit
	local pivot = CFrame.fromMatrix(centre.Position, x, y, x:Cross(y))

	local anchor = makeAnchor(kind .. "Pivot", pivot, instance.Parent or workspace)
	local a0 = Instance.new("Attachment")
	a0.Name = "SwingerA0"
	a0.Parent = anchor
	local a1 = Instance.new("Attachment")
	a1.Name = "SwingerA1"
	a1.Parent = part
	a1.WorldCFrame = pivot

	local hinge = Instance.new("HingeConstraint")
	hinge.Name = "SwingerServo"
	hinge.ActuatorType = Enum.ActuatorType.Servo
	-- Peak speed of a sine swing is amplitude * 2pi / period; allow double.
	hinge.AngularSpeed = math.rad(amplitude) * 2 * math.pi / period * 2
	hinge.ServoMaxTorque = defaults.Torque
	hinge.TargetAngle = 0
	hinge.Attachment0 = a0
	hinge.Attachment1 = a1
	hinge.Parent = part

	keepServerOwned(part)
	table.insert(swingers, { part = part, hinge = hinge, amplitude = amplitude, period = period, phase = phase })
end

local function setupSwinger(instance: Instance)
	setupRocker(instance, "Swinger", cfg.Swinger, true)
end

--------------------------------------------------------------------------
-- Tilter (see-saw / balance platform). Pivot at the part's CENTRE, rocking
-- gently either side of level. Shares the swinger update loop.
--------------------------------------------------------------------------
local function setupTilter(instance: Instance)
	setupRocker(instance, "Tilter", cfg.Tilter, false)
end

local function updateSwingers()
	local now = workspace:GetServerTimeNow()
	for i = #swingers, 1, -1 do
		local s = swingers[i]
		if not s.part.Parent then
			table.remove(swingers, i)
			continue
		end
		s.hinge.TargetAngle = s.amplitude * math.sin((now / s.period + s.phase) * math.pi * 2)
	end
end

--------------------------------------------------------------------------
-- Hazard (lava, slime, out-of-bounds floors)
--------------------------------------------------------------------------
local function setupHazard(instance: Instance)
	local parts = {}
	if instance:IsA("BasePart") then
		table.insert(parts, instance)
	else
		for _, d in instance:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(parts, d)
			end
		end
	end
	for _, part in parts do
		part.Touched:Connect(function(hit)
			-- Players and bots alike (Match/Contestants).
			local player = Contestants.fromPart(hit)
			if not player then
				return
			end
			-- CharacterService decides what a fall means right now
			-- (checkpoint respawn, elimination, ...).
			CharacterService.reportFall(player, "Hazard")
		end)
	end
end

--------------------------------------------------------------------------

local HANDLERS: { [string]: (Instance) -> () } = {
	[Tags.Slippery] = setupSlippery,
	[Tags.Conveyor] = setupConveyor,
	[Tags.Spinner] = setupSpinner,
	[Tags.MovingPlatform] = setupMovingPlatform,
	[Tags.Hazard] = setupHazard,
	[Tags.Swinger] = setupSwinger,
	[Tags.Tilter] = setupTilter,
}

local done: { [string]: { [Instance]: boolean } } = {}

local function handle(tag: string, instance: Instance)
	done[tag] = done[tag] or setmetatable({}, { __mode = "k" }) :: any
	if done[tag][instance] then
		return
	end
	-- Only handle things placed in the world (not templates in storage).
	if not instance:IsDescendantOf(workspace) then
		return
	end
	done[tag][instance] = true
	local ok, err = pcall(HANDLERS[tag], instance)
	if not ok then
		warn("[SurfaceService] Failed to set up", tag, "on", instance:GetFullName(), err)
	end
end

function SurfaceService.start()
	for tag in HANDLERS do
		CollectionService:GetInstanceAddedSignal(tag):Connect(function(instance)
			handle(tag, instance)
		end)
		for _, instance in CollectionService:GetTagged(tag) do
			handle(tag, instance)
		end
	end
	RunService.Heartbeat:Connect(function()
		updateMovingPlatforms()
		updateSwingers()
	end)
end

return SurfaceService
