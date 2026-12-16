--[[
	MovementController (client)
	===========================
	Drives the local player's character. Roblox gives every player network
	ownership of their own character, so movement is simulated HERE for
	instant response; the server only validates (MovementValidator).

	Built on the standard Humanoid (reliable on PC, mobile and console, with
	Roblox's own touch thumbstick, jump button and gamepad support) plus a
	small state machine (Shared/MovementStateMachine) for the party-game
	moves: dive, belly slide, stumble, recover, stagger.

	What it does every frame (RenderStep, right after Roblox's input):
	  1. Ground check.
	  2. State machine update (timers -> state changes).
	  3. Normal: speed ramp (momentum), coyote time, jump buffer,
	     external drift (wind) folded into the Humanoid's move.
	  4. Diving / Sliding / Stumbling: the Humanoid is put in the Physics
	     state and we drive the body ourselves.

	Public API (used by other client controllers):
	  MovementController.requestDive()
	  MovementController.applyKnockback(velocityChange: Vector3)
	  MovementController.launch(upSpeed: number)          -- bounce pads
	  MovementController.setDrift(source: string, velocity: Vector3?)
	  MovementController.getGroundPart(): BasePart?
	  MovementController.getState(): string
	  MovementController.StateChanged    Signal(newState, oldState)
	  MovementController.Knocked         Signal(strength)
	  MovementController.HardLanded      Signal(speed)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local MathUtil = require(ReplicatedStorage.Shared.MathUtil)
local MovementStateMachine = require(ReplicatedStorage.Shared.MovementStateMachine)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Signal = require(ReplicatedStorage.Shared.Signal)

local player = Players.LocalPlayer
local M = Config.Movement

local MovementController = {}
MovementController.StateChanged = Signal.new()
MovementController.Knocked = Signal.new()
MovementController.HardLanded = Signal.new()

-- Per-character runtime data. Reset on every respawn.
type Rig = {
	character: Model,
	humanoid: Humanoid,
	root: BasePart,
	machine: any,
	align: AlignOrientation,
	attachment: Attachment,
	connections: { RBXScriptConnection },
	rayParams: RaycastParams,

	grounded: boolean,
	groundPart: BasePart?,
	lastGroundedAt: number,
	jumpedSinceGrounded: boolean,
	bufferedJumpAt: number,
	runTime: number,
	lastFallSpeed: number,
	facing: Vector3,
	drift: { [string]: Vector3 },
	speedScale: { [string]: number }, -- named slow-downs (sticky floors), multiplied
	frozen: boolean, -- server holds us still (round intro / countdown)
}

local rig: Rig? = nil

local function now(): number
	return os.clock()
end

--------------------------------------------------------------------------
-- Ground check
--------------------------------------------------------------------------
-- A short spherecast below the root. Used in custom states (the Humanoid's
-- FloorMaterial isn't updated in the Physics state) and to find what part
-- we're standing on (bounce pads etc.).
local GROUND_PROBE_RADIUS = 0.9

local function probeGround(r: Rig): (boolean, BasePart?)
	local standingDistance = r.humanoid.HipHeight + r.root.Size.Y * 0.5
	local distance = standingDistance + 0.75
	local origin = r.root.Position
	local result = workspace:Spherecast(origin, GROUND_PROBE_RADIUS, Vector3.new(0, -distance, 0), r.rayParams)
	if result and result.Normal.Y > 0.5 then
		return true, result.Instance :: BasePart
	end
	return false, nil
end

--------------------------------------------------------------------------
-- Entering / leaving states (physical side effects)
--------------------------------------------------------------------------
local function setUpright(r: Rig)
	r.align.Enabled = true
	r.align.CFrame = CFrame.lookAlong(Vector3.zero, r.facing)
end

local function enterPhysics(r: Rig)
	r.humanoid.AutoRotate = false
	r.humanoid:ChangeState(Enum.HumanoidStateType.Physics)
end

local function leavePhysics(r: Rig)
	r.humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	r.humanoid.AutoRotate = true
end

local function onStateChanged(r: Rig, newState: string, oldState: string)
	local root = r.root
	local look = MathUtil.flatUnit(root.CFrame.LookVector, r.facing)

	if newState == "Diving" then
		r.facing = look
		enterPhysics(r)
		local v = root.AssemblyLinearVelocity
		local upSpeed = if r.grounded then M.Dive.UpSpeed else math.max(v.Y, 0) + M.Dive.AirUpSpeed
		-- Keep sideways momentum a little, but the dive is mostly forward.
		local horizontal = look * M.Dive.ForwardSpeed + MathUtil.flat(v) * 0.25
		horizontal = MathUtil.clampMagnitude(horizontal, M.Dive.ForwardSpeed * 1.1)
		root.AssemblyLinearVelocity = Vector3.new(horizontal.X, upSpeed, horizontal.Z)
		root.AssemblyAngularVelocity = Vector3.zero
		r.align.Enabled = true
		r.align.Responsiveness = 35
	elseif newState == "Sliding" then
		r.align.Enabled = true
	elseif newState == "Stumbling" then
		-- Diving/Sliding are already in the Physics state; everything else
		-- (Normal, Staggered, Recovering) has to enter it.
		if oldState ~= "Diving" and oldState ~= "Sliding" then
			enterPhysics(r)
		end
		-- Let the body tumble freely, it's funnier and reads clearly.
		r.align.Enabled = false
	elseif newState == "Recovering" then
		r.facing = look
		r.align.Responsiveness = 60
		setUpright(r)
		leavePhysics(r)
	elseif newState == "Normal" then
		r.align.Enabled = false
		r.lastFallSpeed = 0
		r.humanoid.AutoRotate = true
	end
	-- "Staggered" needs no setup: the step scales speed down while in it.

	MovementController.StateChanged:Fire(newState, oldState)
end

--------------------------------------------------------------------------
-- Per-frame step
--------------------------------------------------------------------------
local function totalDrift(r: Rig): Vector3
	local sum = Vector3.zero
	for _, v in r.drift do
		sum += v
	end
	return sum
end

local function step(dt: number)
	local r = rig
	if not r or r.humanoid.Health <= 0 then
		return
	end
	local t = now()
	local machine = r.machine
	local state = machine.state
	local humanoid = r.humanoid
	local root = r.root

	-- 0. Frozen by the server (round intro / countdown): no running,
	-- jumping or diving until the attribute clears.
	local frozen = player:GetAttribute("Frozen") == true
	if frozen ~= r.frozen then
		r.frozen = frozen
		humanoid.JumpHeight = if frozen then 0 else M.JumpHeight
		if frozen then
			MovementController.resetState()
		end
	end
	if frozen then
		humanoid.WalkSpeed = 0
		r.runTime = 0
		return
	end

	-- 1. Ground check ---------------------------------------------------
	local grounded, groundPart
	if machine:hasControl() then
		grounded = humanoid.FloorMaterial ~= Enum.Material.Air
		local _, part = probeGround(r)
		groundPart = if grounded then part else nil
	else
		grounded, groundPart = probeGround(r)
	end
	r.grounded = grounded
	r.groundPart = groundPart
	if grounded then
		r.lastGroundedAt = t
		if machine:hasControl() and humanoid:GetState() ~= Enum.HumanoidStateType.Jumping then
			r.jumpedSinceGrounded = false
		end
	end

	-- 2. State machine timers ------------------------------------------------
	machine:update(t, grounded)
	state = machine.state

	-- 3. State behaviour -------------------------------------------------
	if state == "Normal" or state == "Staggered" then
		local moveDir = humanoid.MoveDirection
		local moving = moveDir.Magnitude > 0.1
		if moving and grounded then
			r.runTime = math.min(r.runTime + dt, M.RampTime)
		elseif not moving then
			r.runTime = math.max(r.runTime - dt * 3, 0)
		end
		local speed = MathUtil.lerp(M.StartSpeed, M.MaxSpeed, r.runTime / M.RampTime)
		if state == "Staggered" then
			speed *= M.HardLanding.SlowFactor
		end
		for _, scale in r.speedScale do
			speed *= scale
		end

		-- Fold external drift (wind) into the Humanoid's own movement so
		-- the Humanoid doesn't fight it.
		local drift = totalDrift(r)
		if drift.Magnitude > 0.01 then
			local desired = moveDir * speed + drift
			local mag = desired.Magnitude
			if mag > 0.01 then
				humanoid.WalkSpeed = mag
				humanoid:Move(desired / mag, false)
			end
		else
			humanoid.WalkSpeed = speed
		end

		-- Remember facing for dives that start without input.
		if moving then
			r.facing = MathUtil.flatUnit(moveDir, r.facing)
		end
		-- Track fall speed for hard-landing detection.
		local vy = root.AssemblyLinearVelocity.Y
		if not grounded then
			r.lastFallSpeed = math.max(r.lastFallSpeed, -vy)
		end
	elseif state == "Diving" then
		-- Light air steering toward the stick direction.
		local input = humanoid.MoveDirection
		local v = root.AssemblyLinearVelocity
		local flat = MathUtil.flat(v)
		if input.Magnitude > 0.1 then
			flat += input * M.Dive.AirSteer * dt
			flat = MathUtil.clampMagnitude(flat, M.Dive.ForwardSpeed * 1.1)
		end
		flat += totalDrift(r) * dt
		root.AssemblyLinearVelocity = Vector3.new(flat.X, v.Y, flat.Z)
		r.facing = MathUtil.flatUnit(flat, r.facing)
		-- Pitch the body forward along the travel direction.
		r.align.CFrame = CFrame.lookAlong(Vector3.zero, r.facing) * CFrame.Angles(-math.rad(M.Dive.PitchDegrees), 0, 0)
	elseif state == "Sliding" then
		local v = root.AssemblyLinearVelocity
		local flat = MathUtil.flat(v) * math.exp(-M.Dive.SlideFriction * dt)
		root.AssemblyLinearVelocity = Vector3.new(flat.X, v.Y, flat.Z)
		r.align.CFrame = CFrame.lookAlong(Vector3.zero, r.facing) * CFrame.Angles(-math.rad(M.Dive.PitchDegrees), 0, 0)
	elseif state == "Recovering" then
		setUpright(r)
	end
end

--------------------------------------------------------------------------
-- Jump helpers: coyote time, jump buffer, mash-to-recover
--------------------------------------------------------------------------
local function onJumpRequest()
	local r = rig
	if not r then
		return
	end
	local t = now()
	local machine = r.machine
	if machine.state == "Stumbling" then
		machine:mashJump(t)
		return
	end
	if not machine:hasControl() then
		return
	end
	local humanoidState = r.humanoid:GetState()
	local airborne = humanoidState == Enum.HumanoidStateType.Freefall
	if airborne then
		if not r.jumpedSinceGrounded and t - r.lastGroundedAt <= M.CoyoteTime then
			-- Coyote jump: just walked off a ledge, still allowed to jump.
			r.jumpedSinceGrounded = true
			r.humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
		else
			r.bufferedJumpAt = t
		end
	end
end

local function onHumanoidStateChanged(r: Rig, _old: Enum.HumanoidStateType, new: Enum.HumanoidStateType)
	if new == Enum.HumanoidStateType.Jumping then
		r.jumpedSinceGrounded = true
	elseif new == Enum.HumanoidStateType.Landed or new == Enum.HumanoidStateType.Running then
		local t = now()
		local fall = r.lastFallSpeed
		r.lastFallSpeed = 0
		if r.machine.state == "Normal" then
			if fall >= M.HardLanding.SpeedThreshold then
				r.machine:hardLanding(t)
				MovementController.HardLanded:Fire(fall)
			elseif t - r.bufferedJumpAt <= M.JumpBufferTime then
				r.bufferedJumpAt = -math.huge
				r.humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
			end
		end
	end
end

--------------------------------------------------------------------------
-- Character lifecycle
--------------------------------------------------------------------------
local function cleanup()
	local r = rig
	if not r then
		return
	end
	for _, c in r.connections do
		c:Disconnect()
	end
	if r.align.Parent then
		r.align:Destroy()
	end
	if r.attachment.Parent then
		r.attachment:Destroy()
	end
	rig = nil
end

local function onCharacterAdded(character: Model)
	cleanup()
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local root = character:WaitForChild("HumanoidRootPart") :: BasePart

	-- The owner (this client) is the side that simulates states, so
	-- disable unused ones here.
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Swimming, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Seated, false)
	humanoid.UseJumpPower = false
	humanoid.JumpHeight = M.JumpHeight
	humanoid.WalkSpeed = M.StartSpeed

	local attachment = Instance.new("Attachment")
	attachment.Name = "TumbleAlignAttachment"
	attachment.Parent = root

	-- Tilts the whole body for dives and stands it back up after falls.
	local align = Instance.new("AlignOrientation")
	align.Name = "TumbleAlign"
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = attachment
	align.MaxTorque = 1e6
	align.MaxAngularVelocity = 40
	align.Responsiveness = 35
	align.Enabled = false
	align.Parent = root

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { character }
	rayParams.CollisionGroup = "Contestants"

	local t = now()
	local machine = MovementStateMachine.new(M, t)

	local r: Rig = {
		character = character,
		humanoid = humanoid,
		root = root,
		machine = machine,
		align = align,
		attachment = attachment,
		connections = {},
		rayParams = rayParams,
		grounded = false,
		groundPart = nil,
		lastGroundedAt = t,
		jumpedSinceGrounded = false,
		bufferedJumpAt = -math.huge,
		runTime = 0,
		lastFallSpeed = 0,
		facing = MathUtil.flatUnit(root.CFrame.LookVector, Vector3.zAxis),
		drift = {},
		speedScale = {},
		frozen = false,
	}
	machine.onChange = function(newState, oldState)
		onStateChanged(r, newState, oldState)
	end

	table.insert(
		r.connections,
		humanoid.StateChanged:Connect(function(old, new)
			onHumanoidStateChanged(r, old, new)
		end)
	)
	table.insert(r.connections, humanoid.Died:Connect(cleanup))
	rig = r
end

--------------------------------------------------------------------------
-- Public API
--------------------------------------------------------------------------
function MovementController.requestDive()
	local r = rig
	if not r or r.humanoid.Health <= 0 or r.frozen then
		return
	end
	r.machine:tryDive(now(), r.grounded)
end

-- Add a velocity change. Big enough hits knock the character over.
function MovementController.applyKnockback(velocityChange: Vector3)
	local r = rig
	if not r or r.humanoid.Health <= 0 then
		return
	end
	local S = M.Stumble
	velocityChange = MathUtil.clampMagnitude(velocityChange, S.MaxImpulse)
	local strength = velocityChange.Magnitude
	local t = now()
	local knocked = false
	if strength >= S.KnockOverThreshold then
		local stun = MathUtil.stunTimeFor(strength, S.KnockOverThreshold, S.MaxImpulse, S.MinTime, S.MaxTime)
		knocked = r.machine:knockOver(t, stun)
		if not knocked and t < r.machine.graceUntil then
			-- In the grace period: still pushed, but softer and stays up.
			velocityChange *= 0.5
		end
	end
	local v = r.root.AssemblyLinearVelocity + velocityChange
	if not knocked and r.machine:hasControl() then
		-- A grounded Humanoid cancels sideways pushes almost instantly, so
		-- pop it into the air briefly to let the push carry.
		v = Vector3.new(v.X, math.max(v.Y, 12), v.Z)
		r.humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
	end
	r.root.AssemblyLinearVelocity = v
	if knocked then
		-- A little spin so tumbles look different every time.
		r.root.AssemblyAngularVelocity = Vector3.new(math.random(-6, 6), math.random(-4, 4), math.random(-6, 6))
	end
	MovementController.Knocked:Fire(strength, knocked)
end

-- Bounce pads / launchers: set upward speed (keeps horizontal speed).
function MovementController.launch(upSpeed: number)
	local r = rig
	if not r or r.humanoid.Health <= 0 then
		return
	end
	if r.machine:hasControl() then
		r.humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
		r.jumpedSinceGrounded = true
	end
	local v = r.root.AssemblyLinearVelocity
	r.root.AssemblyLinearVelocity = Vector3.new(v.X, upSpeed, v.Z)
	r.lastFallSpeed = 0
end

-- Named external drift velocities (wind zones, currents). nil removes.
function MovementController.setDrift(source: string, velocity: Vector3?)
	local r = rig
	if not r then
		return
	end
	r.drift[source] = velocity
end

-- Named speed multipliers (sticky floors). nil removes.
function MovementController.setSpeedScale(source: string, scale: number?)
	local r = rig
	if not r then
		return
	end
	r.speedScale[source] = scale
end

function MovementController.getGroundPart(): BasePart?
	return rig and rig.groundPart
end

function MovementController.getState(): string
	return if rig then rig.machine.state else "None"
end

function MovementController.getRig(): Rig?
	return rig
end

-- Teleports / round starts call this to clear any knocked-over state.
function MovementController.resetState()
	local r = rig
	if not r then
		return
	end
	local wasPhysics = not r.machine:hasControl()
	r.machine:reset(now())
	if wasPhysics then
		leavePhysics(r)
	end
	r.align.Enabled = false
end

function MovementController.init()
	player.CharacterAdded:Connect(onCharacterAdded)
	player.CharacterRemoving:Connect(cleanup)
	if player.Character then
		task.spawn(onCharacterAdded, player.Character)
	end

	UserInputService.JumpRequest:Connect(onJumpRequest)

	-- Server-initiated knockbacks (e.g. future player grabs, explosions).
	local knockRemote = Remotes.get("Knockback") :: RemoteEvent
	knockRemote.OnClientEvent:Connect(function(velocityChange)
		if typeof(velocityChange) == "Vector3" then
			MovementController.applyKnockback(velocityChange)
		end
	end)

	-- The server moved us (checkpoint respawn, round start): stand up.
	local teleportRemote = Remotes.get("Teleported") :: RemoteEvent
	teleportRemote.OnClientEvent:Connect(function()
		MovementController.resetState()
		local r = rig
		if r then
			r.lastFallSpeed = 0
			r.runTime = 0
		end
	end)

	-- Runs right after Roblox's ControlModule has read input this frame.
	RunService:BindToRenderStep("TumbleMovement", Enum.RenderPriority.Input.Value + 1, step)
end

return MovementController
