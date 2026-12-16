--[[
	BotBody (server)
	================
	The physical side of a bot's character:
	  * senses: is it on the ground, what's under it, is there a gap or a
	    low bar ahead, which moving obstacles are close
	  * reactions players get from client-side SurfaceEffects, done here
	    for server-owned bots: Knockback (stumble), Bouncy (launch) and
	    WindZone drift (so bots get blown around exactly like players),
	    LowGravity lift and Sticky floors
	  * animations: the standard Roblox R15 walk/run/jump/fall/idle set
	    (Config.Bots.Animations), switched by Humanoid state

	BotBrain decides; BotBody does and reports.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local MathUtil = require(ReplicatedStorage.Shared.MathUtil)
local Tags = require(ReplicatedStorage.Shared.Tags)

local BotBody = {}
BotBody.__index = BotBody

local cfg = Config.Surfaces

-- Rays ignore every character (players' and bots') and the lobby props.
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true

local knockParams = OverlapParams.new()
knockParams.FilterType = Enum.RaycastFilterType.Include

-- WindZone and LowGravity parts, refreshed with the other shared filters.
local windZones: { BasePart } = {}
local lowGravityZones: { BasePart } = {}

local function refreshFilters()
	local exclude = {}
	local bots = workspace:FindFirstChild("BotCharacters")
	if bots then
		table.insert(exclude, bots)
	end
	for _, player in game:GetService("Players"):GetPlayers() do
		if player.Character then
			table.insert(exclude, player.Character)
		end
	end
	rayParams.FilterDescendantsInstances = exclude
	knockParams.FilterDescendantsInstances = CollectionService:GetTagged(Tags.Knockback)
	windZones = {}
	for _, zone in CollectionService:GetTagged(Tags.WindZone) do
		if zone:IsA("BasePart") then
			table.insert(windZones, zone)
		end
	end
	lowGravityZones = {}
	for _, zone in CollectionService:GetTagged(Tags.LowGravity) do
		if zone:IsA("BasePart") then
			table.insert(lowGravityZones, zone)
		end
	end
end

local lastFilterRefresh = 0
function BotBody.refreshShared(now: number)
	if now - lastFilterRefresh > 1 then
		lastFilterRefresh = now
		refreshFilters()
	end
end

local function isTagged(part: BasePart, tag: string): boolean
	if part:HasTag(tag) then
		return true
	end
	local model = part:FindFirstAncestorOfClass("Model")
	return model ~= nil and model:HasTag(tag)
end

local function attr(part: BasePart, name: string, default: any): any
	local value = part:GetAttribute(name)
	if value == nil then
		local model = part:FindFirstAncestorOfClass("Model")
		value = model and model:GetAttribute(name)
	end
	return if value == nil then default else value
end

function BotBody.new(character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart
	local self = setmetatable({
		character = character,
		humanoid = humanoid,
		root = root,
		stunnedUntil = 0,
		lastBounce = 0,
		lastKnock = setmetatable({}, { __mode = "k" }),
		tracks = {},
		current = nil :: AnimationTrack?,
		-- Bot.luau sets the bot's own run speed before the body exists.
		baseSpeed = humanoid.WalkSpeed,
		lift = nil :: VectorForce?,
		stickyFactor = 1, -- set in react() from the floor under the bot
	}, BotBody)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Swimming, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Seated, false)
	self:_loadAnimations()
	return self
end

--------------------------------------------------------------------------
-- Animations
--------------------------------------------------------------------------
function BotBody._loadAnimations(self: any)
	local animator = self.humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = self.humanoid
	end
	for name, id in Config.Bots.Animations do
		local animation = Instance.new("Animation")
		animation.AnimationId = id
		local ok, track = pcall(function()
			return animator:LoadAnimation(animation)
		end)
		if ok and track then
			track.Looped = name == "Run" or name == "Walk" or name == "Idle"
			self.tracks[name] = track
		end
	end
	self.humanoid.StateChanged:Connect(function(_, new)
		if new == Enum.HumanoidStateType.Jumping then
			self:_play("Jump", 0.1)
		elseif new == Enum.HumanoidStateType.Freefall then
			self:_play("Fall", 0.2)
		end
	end)
	self.humanoid.Running:Connect(function(speed)
		if speed > 12 then
			self:_play("Run", 0.15)
		elseif speed > 0.5 then
			self:_play("Walk", 0.15)
		else
			self:_play("Idle", 0.2)
		end
	end)
	self:_play("Idle", 0)
end

function BotBody._play(self: any, name: string, fade: number)
	local track = self.tracks[name]
	if not track or track == self.current then
		return
	end
	if self.current then
		self.current:Stop(fade)
	end
	self.current = track
	track:Play(fade)
end

--------------------------------------------------------------------------
-- Senses
--------------------------------------------------------------------------
function BotBody.alive(self: any): boolean
	return self.character.Parent ~= nil and self.humanoid.Health > 0 and self.root.Parent ~= nil
end

function BotBody.feetY(self: any): number
	return self.root.Position.Y - self.humanoid.HipHeight - self.root.Size.Y / 2
end

function BotBody.grounded(self: any): boolean
	return self.humanoid.FloorMaterial ~= Enum.Material.Air
end

-- The part under a point (within `depth` studs below the feet), or nil.
function BotBody.groundAt(self: any, point: Vector3, depth: number?): RaycastResult?
	local from = Vector3.new(point.X, self:feetY() + 2, point.Z)
	local result = workspace:Raycast(from, Vector3.new(0, -(depth or 12) - 2, 0), rayParams)
	if result and isTagged(result.Instance :: BasePart, Tags.Hazard) then
		return nil -- slime is not ground
	end
	-- A floor that is visibly about to hurt (Jungle Jump's glowing spike
	-- tiles) carries `Danger`; treat it like a gap, as a player would.
	if result and result.Instance:GetAttribute("Danger") == true then
		return nil
	end
	return result
end

-- Is there something solid to land on `distance` studs ahead?
function BotBody.gapAhead(self: any, direction: Vector3, distance: number): boolean
	local ahead = self.root.Position + direction * distance
	return self:groundAt(ahead, 10) == nil
end

-- A low thing in the way (hurdle, sweeper bar): true if a jump clears it.
-- Returns "low", "wall" or nil.
function BotBody.obstacleAhead(self: any, direction: Vector3, distance: number): string?
	local feet = self:feetY()
	local knee = Vector3.new(self.root.Position.X, feet + 1.2, self.root.Position.Z)
	local hit = workspace:Raycast(knee, direction * distance, rayParams)
	if not hit then
		return nil
	end
	local chest = Vector3.new(self.root.Position.X, feet + 4, self.root.Position.Z)
	local high = workspace:Raycast(chest, direction * distance, rayParams)
	return if high then "wall" else "low"
end

-- Is the way at a door's height clear? (Used to look for burst doors.)
function BotBody.clearAt(_self: any, from: Vector3, direction: Vector3, distance: number): boolean
	return workspace:Raycast(from, direction * distance, rayParams) == nil
end

-- Moving Knockback parts close by, with how they move relative to us.
-- Returns a list of { part, approaching: boolean, low: boolean }.
function BotBody.threats(self: any, radius: number): { any }
	local list = {}
	local feet = self:feetY()
	for _, part in workspace:GetPartBoundsInRadius(self.root.Position, radius, knockParams) do
		local velocity = part:GetVelocityAtPosition(self.root.Position)
		if MathUtil.flat(velocity).Magnitude > 2 then
			local toMe = MathUtil.flat(self.root.Position - part.Position)
			local approaching = velocity:Dot(toMe) > 0 or toMe.Magnitude < 3
			local bottom = part.Position.Y - part.Size.Y / 2
			local top = part.Position.Y + part.Size.Y / 2
			table.insert(list, {
				part = part,
				approaching = approaching,
				low = top < feet + 3.2,
				high = bottom > feet + 2.6,
			})
		end
	end
	return list
end

-- Same box test as the client's SurfaceEffects.
local function insideBox(part: BasePart, point: Vector3): boolean
	local p = part.CFrame:PointToObjectSpace(point)
	local h = part.Size * 0.5
	return math.abs(p.X) <= h.X and math.abs(p.Y) <= h.Y and math.abs(p.Z) <= h.Z
end

-- The wind pushing on us right now, as a drift speed (studs/s). Reads the
-- zone's Direction/Strength attributes every call, so gusts that a map
-- changes at runtime reach bots the same frame they reach players.
function BotBody.windDrift(self: any): Vector3
	local total = Vector3.zero
	local position = self.root.Position
	for _, zone in windZones do
		if zone.Parent and insideBox(zone, position) then
			local direction: Vector3 = attr(zone, "Direction", Vector3.new(1, 0, 0))
			if direction.Magnitude > 0 then
				direction = direction.Unit
			end
			total += direction * attr(zone, "Strength", cfg.Wind.DefaultStrength)
		end
	end
	return MathUtil.flat(total)
end

-- Fraction of normal gravity where the bot stands (1 outside LowGravity).
function BotBody.gravityFactor(self: any): number
	local factor = 1
	local position = self.root.Position
	for _, zone in lowGravityZones do
		if zone.Parent and insideBox(zone, position) then
			factor = math.min(factor, attr(zone, "Gravity", cfg.LowGravity.DefaultGravity))
		end
	end
	return math.max(factor, 0)
end

-- Same upward VectorForce the client puts on a player's character.
function BotBody._updateLift(self: any)
	local factor = self:gravityFactor()
	local lift = self.lift
	if factor >= 1 then
		if lift then
			lift.Enabled = false
		end
		return
	end
	if not lift then
		local attachment = self.root:FindFirstChild("RootAttachment") :: Attachment?
		if not attachment then
			attachment = Instance.new("Attachment")
			attachment.Name = "LowGravityAttachment"
			attachment.Parent = self.root
		end
		lift = Instance.new("VectorForce")
		lift.Name = "LowGravityLift"
		lift.Attachment0 = attachment
		lift.RelativeTo = Enum.ActuatorRelativeTo.World
		lift.ApplyAtCenterOfMass = true
		lift.Parent = self.root
		self.lift = lift
	end
	lift.Force = Vector3.new(0, self.root.AssemblyMass * workspace.Gravity * (1 - factor), 0)
	lift.Enabled = true
end

--------------------------------------------------------------------------
-- Actions
--------------------------------------------------------------------------
function BotBody.move(self: any, direction: Vector3)
	local humanoid = self.humanoid
	local wanted = if self:stunned() then Vector3.zero else MathUtil.flat(direction)
	-- Fold wind into the Humanoid's own movement, exactly like the client's
	-- MovementController does for players, so bots get no free pass.
	local drift = self:windDrift()
	local speed = self.baseSpeed * self.stickyFactor
	if drift.Magnitude > 0.01 then
		local desired = wanted * speed + drift
		local magnitude = desired.Magnitude
		if magnitude > 0.01 then
			humanoid.WalkSpeed = magnitude
			humanoid:Move(desired / magnitude)
			return
		end
	end
	humanoid.WalkSpeed = speed
	humanoid:Move(wanted)
end

function BotBody.jump(self: any)
	if not self:stunned() and self:grounded() then
		self.humanoid.Jump = true
	end
end

function BotBody.stunned(self: any): boolean
	return os.clock() < self.stunnedUntil
end

-- Physics reactions players get on their own client.
function BotBody.react(self: any, now: number)
	local root = self.root
	self:_updateLift()
	-- Bounce pads.
	local floor = self:groundAt(root.Position, 3)
	-- Sticky floors slow the bot like a player (kept while airborne).
	if floor then
		local part = floor.Instance :: BasePart
		self.stickyFactor = if isTagged(part, Tags.Sticky) then attr(part, "SpeedFactor", cfg.Sticky.DefaultSpeedFactor) else 1
	end
	if floor and isTagged(floor.Instance :: BasePart, Tags.Bouncy) and now - self.lastBounce > cfg.Bouncy.Cooldown then
		if root.AssemblyLinearVelocity.Y <= 5 then
			self.lastBounce = now
			self.humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
			local v = root.AssemblyLinearVelocity
			root.AssemblyLinearVelocity = Vector3.new(v.X, attr(floor.Instance :: BasePart, "Power", cfg.Bouncy.DefaultPower), v.Z)
		end
	end
	-- Knockback: same box and push direction as the client version.
	for _, part in workspace:GetPartBoundsInBox(root.CFrame, Vector3.new(4.5, 6, 4.5), knockParams) do
		local last = self.lastKnock[part]
		if last and now - last < cfg.Knockback.Cooldown then
			continue
		end
		self.lastKnock[part] = now
		local away = MathUtil.flatUnit(root.Position - part.Position, -root.CFrame.LookVector)
		local motion = part:GetVelocityAtPosition(root.Position)
		local dir = if MathUtil.flat(motion).Magnitude > 4 then MathUtil.flatUnit(motion, away) else away
		local force = attr(part, "Force", cfg.Knockback.DefaultForce)
		local up = attr(part, "Up", cfg.Knockback.DefaultUp)
		local push = MathUtil.clampMagnitude(dir * force + Vector3.yAxis * up, Config.Movement.Stumble.MaxImpulse)
		-- A real hit knocks the bot over for a moment, like a player.
		if push.Magnitude >= Config.Movement.Stumble.KnockOverThreshold then
			self.stunnedUntil = os.clock() + Config.Bots.StunTime
			self.humanoid:ChangeState(Enum.HumanoidStateType.FallingDown)
		else
			self.humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
		end
		root.AssemblyLinearVelocity += push
		break
	end
end

return BotBody
