--[[
	SurfaceEffects (client)
	=======================
	Map features that act on the LOCAL character, handled on the client for
	instant response (the client owns its character's physics):

	  Bouncy      standing/landing on it launches you upward
	  Knockback   touching it knocks you away (spinners, bumpers, hammers)
	  WindZone    while inside the volume you drift in its Direction
	  LowGravity  while inside the volume an upward force cancels part of
	              gravity, so you jump higher and farther and fall slowly
	  Sticky      standing on it slows your running (SpeedFactor)

	Server-side surfaces (Slippery, Conveyor, Spinner motion,
	MovingPlatform, Hazard) are in server/Services/SurfaceService.

	Everything is found through CollectionService tags, so maps loaded at
	runtime work automatically.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local MathUtil = require(ReplicatedStorage.Shared.MathUtil)
local Tags = require(ReplicatedStorage.Shared.Tags)

local SurfaceEffects = {}

local cfg = Config.Surfaces
local Movement -- MovementController, injected in init()

local knockbackParts: { BasePart } = {}
local windZones: { BasePart } = {}
local lowGravityZones: { BasePart } = {}
local lastBounceAt = 0
local lastKnockAt: { [BasePart]: number } = setmetatable({}, { __mode = "k" }) :: any
local overlapParams = OverlapParams.new()
overlapParams.FilterType = Enum.RaycastFilterType.Include

local function trackTag(tag: string, list: { BasePart }, onChanged: (() -> ())?)
	local function add(instance: Instance)
		if instance:IsA("BasePart") and not table.find(list, instance) then
			table.insert(list, instance)
		elseif instance:IsA("Model") then
			for _, d in instance:GetDescendants() do
				if d:IsA("BasePart") and not table.find(list, d) then
					table.insert(list, d)
				end
			end
		end
		if onChanged then
			onChanged()
		end
	end
	local function remove(instance: Instance)
		for i = #list, 1, -1 do
			if list[i] == instance or list[i]:IsDescendantOf(instance) then
				table.remove(list, i)
			end
		end
		if onChanged then
			onChanged()
		end
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(remove)
	for _, instance in CollectionService:GetTagged(tag) do
		add(instance)
	end
end

-- Attribute lookup that also checks a tagged parent Model.
local function attr(part: BasePart, name: string, default: any): any
	local value = part:GetAttribute(name)
	if value == nil then
		local model = part:FindFirstAncestorOfClass("Model")
		if model then
			value = model:GetAttribute(name)
		end
	end
	if value == nil then
		return default
	end
	return value
end

local function isTagged(part: BasePart, tag: string): boolean
	if part:HasTag(tag) then
		return true
	end
	local model = part:FindFirstAncestorOfClass("Model")
	return model ~= nil and model:HasTag(tag)
end

--------------------------------------------------------------------------

local function checkBounce(root: BasePart)
	local ground = Movement.getGroundPart()
	if not ground or not isTagged(ground, Tags.Bouncy) then
		return
	end
	local t = os.clock()
	if t - lastBounceAt < cfg.Bouncy.Cooldown then
		return
	end
	-- Only when landing / standing, not while already flying upward.
	if root.AssemblyLinearVelocity.Y > 5 then
		return
	end
	lastBounceAt = t
	Movement.launch(attr(ground, "Power", cfg.Bouncy.DefaultPower))
end

local function checkKnockback(root: BasePart)
	if #knockbackParts == 0 then
		return
	end
	-- A box a bit larger than the body catches fast-moving obstacles.
	local hits = workspace:GetPartBoundsInBox(root.CFrame, Vector3.new(4.5, 6, 4.5), overlapParams)
	local t = os.clock()
	for _, part in hits do
		local last = lastKnockAt[part]
		if last and t - last < cfg.Knockback.Cooldown then
			continue
		end
		lastKnockAt[part] = t
		-- Push along the obstacle's motion at the contact point if it is
		-- moving (spinners, hammers); otherwise straight away from it.
		local away = MathUtil.flatUnit(root.Position - part.Position, -root.CFrame.LookVector)
		local motion = part:GetVelocityAtPosition(root.Position)
		local dir = if MathUtil.flat(motion).Magnitude > 4 then MathUtil.flatUnit(motion, away) else away
		local force = attr(part, "Force", cfg.Knockback.DefaultForce)
		local up = attr(part, "Up", cfg.Knockback.DefaultUp)
		Movement.applyKnockback(dir * force + Vector3.yAxis * up)
		break -- one hit per frame is plenty
	end
end

local function insideBox(part: BasePart, point: Vector3): boolean
	local p = part.CFrame:PointToObjectSpace(point)
	local h = part.Size * 0.5
	return math.abs(p.X) <= h.X and math.abs(p.Y) <= h.Y and math.abs(p.Z) <= h.Z
end

local function updateWind(root: BasePart)
	local total = Vector3.zero
	for _, zone in windZones do
		if insideBox(zone, root.Position) then
			local direction: Vector3 = attr(zone, "Direction", Vector3.new(1, 0, 0))
			if direction.Magnitude > 0 then
				direction = direction.Unit
			end
			-- Direction is in WORLD space so designers can reason about it.
			total += direction * attr(zone, "Strength", cfg.Wind.DefaultStrength)
		end
	end
	-- Strength is a drift speed in studs/s added to the player's own
	-- movement (run speed is ~23), so 14 slows you a lot without stopping you.
	Movement.setDrift("Wind", if total.Magnitude > 0 then total else nil)
end

-- Low gravity: a VectorForce on the root pushes up with part of the
-- character's weight. Made on the client because the client simulates its
-- own character; the server never needs to see it.
local liftForce: VectorForce? = nil
local function updateLowGravity(root: BasePart)
	local factor = 1
	for _, zone in lowGravityZones do
		if zone.Parent and insideBox(zone, root.Position) then
			factor = math.min(factor, attr(zone, "Gravity", cfg.LowGravity.DefaultGravity))
		end
	end
	if factor >= 1 then
		if liftForce then
			liftForce.Enabled = false
		end
		return
	end
	if not liftForce or liftForce.Parent ~= root then
		if liftForce then
			liftForce:Destroy()
		end
		local attachment = root:FindFirstChild("RootAttachment") :: Attachment?
		if not attachment then
			attachment = Instance.new("Attachment")
			attachment.Name = "LowGravityAttachment"
			attachment.Parent = root
		end
		local force = Instance.new("VectorForce")
		force.Name = "LowGravityLift"
		force.Attachment0 = attachment
		force.RelativeTo = Enum.ActuatorRelativeTo.World
		force.ApplyAtCenterOfMass = true
		force.Parent = root
		liftForce = force
	end
	local lift = liftForce :: VectorForce
	lift.Force = Vector3.new(0, root.AssemblyMass * workspace.Gravity * (1 - math.max(factor, 0)), 0)
	lift.Enabled = true
end

-- Sticky floors: slow running while standing on one. While airborne the
-- last floor still counts (bots work the same way), so hopping through
-- syrup doesn't dodge it.
local function updateSticky()
	local ground = Movement.getGroundPart()
	if not ground or not ground.Parent then
		return -- in the air: keep whatever the last floor said
	end
	local factor: number? = nil
	local model = ground:FindFirstAncestorOfClass("Model")
	if ground:HasTag(Tags.Sticky) or (model ~= nil and model:HasTag(Tags.Sticky)) then
		factor = attr(ground, "SpeedFactor", cfg.Sticky.DefaultSpeedFactor)
	end
	Movement.setSpeedScale("Sticky", factor)
end

function SurfaceEffects.init(movementController)
	Movement = movementController
	trackTag(Tags.Knockback, knockbackParts, function()
		overlapParams.FilterDescendantsInstances = knockbackParts
	end)
	trackTag(Tags.WindZone, windZones)
	trackTag(Tags.LowGravity, lowGravityZones)

	RunService.Heartbeat:Connect(function()
		local r = Movement.getRig()
		if not r or r.humanoid.Health <= 0 then
			return
		end
		checkBounce(r.root)
		checkKnockback(r.root)
		updateWind(r.root)
		updateLowGravity(r.root)
		updateSticky()
	end)
end

return SurfaceEffects
