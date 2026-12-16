--!strict
--[[
	MovementStateMachine
	====================
	The pure "brain" of character movement. It only decides WHICH state the
	character is in and WHEN to change state. It never touches Roblox
	instances, so it can be unit tested with Lune (tests/MovementStateMachine.spec.luau).

	The client's MovementController owns one of these per character and does
	the physical side effects (velocities, tilting the body, humanoid states)
	whenever the state changes.

	States
	------
	Normal      Running / jumping / falling. Regular Humanoid control.
	Diving      Committed forward lunge in the air, little steering.
	Sliding     Short belly slide after a dive lands.
	Stumbling   Knocked over by an obstacle or player; no control.
	Recovering  Getting back up (short); no control.
	Staggered   Brief slow-down after a very hard landing; reduced control.

	All times are passed in (`now`), so tests can fake the clock.
]]

export type StateName = "Normal" | "Diving" | "Sliding" | "Stumbling" | "Recovering" | "Staggered"

export type MovementConfig = {
	Dive: {
		Cooldown: number,
		OnePerAirtime: boolean,
		SlideTime: number,
		MaxDiveTime: number,
	},
	Stumble: {
		MinTime: number,
		MaxTime: number,
		MashReduce: number,
		GraceTime: number,
	},
	Recover: { Time: number },
	HardLanding: { Time: number },
}

export type Machine = {
	state: StateName,
	enteredAt: number,
	previous: StateName,

	-- internal timers
	diveReadyAt: number,
	airDiveUsed: boolean,
	stumbleEndsAt: number,
	graceUntil: number,
	cameFromStumble: boolean,

	config: MovementConfig,
	-- Called as onChange(newState, oldState) whenever state changes.
	onChange: ((StateName, StateName) -> ())?,

	timeInState: (self: Machine, now: number) -> number,
	canDive: (self: Machine, now: number, grounded: boolean) -> boolean,
	tryDive: (self: Machine, now: number, grounded: boolean) -> boolean,
	knockOver: (self: Machine, now: number, stunTime: number) -> boolean,
	mashJump: (self: Machine, now: number) -> (),
	hardLanding: (self: Machine, now: number) -> boolean,
	hasControl: (self: Machine) -> boolean,
	isKnockedOver: (self: Machine) -> boolean,
	update: (self: Machine, now: number, grounded: boolean) -> (),
	reset: (self: Machine, now: number) -> (),
}

local MovementStateMachine = {}
MovementStateMachine.__index = MovementStateMachine

-- Small delay so a dive launched from the ground doesn't instantly count
-- as "landed" on the first frame.
local DIVE_LAND_GRACE = 0.1
-- Safety: never stay knocked over in the air forever (e.g. stuck on a wall).
local STUMBLE_AIR_SAFETY = 2.0

function MovementStateMachine.new(config: MovementConfig, now: number): Machine
	local self = setmetatable({
		state = "Normal" :: StateName,
		previous = "Normal" :: StateName,
		enteredAt = now,
		diveReadyAt = now,
		airDiveUsed = false,
		stumbleEndsAt = 0,
		graceUntil = 0,
		cameFromStumble = false,
		config = config,
		onChange = nil,
	}, MovementStateMachine)
	return (self :: any) :: Machine
end

local function setState(self: Machine, newState: StateName, now: number)
	if self.state == newState then
		return
	end
	local old = self.state
	self.previous = old
	self.state = newState
	self.enteredAt = now
	if self.onChange then
		self.onChange(newState, old)
	end
end

function MovementStateMachine.timeInState(self: Machine, now: number): number
	return now - self.enteredAt
end

-- Can the player start a dive right now?
function MovementStateMachine.canDive(self: Machine, now: number, grounded: boolean): boolean
	if self.state ~= "Normal" and self.state ~= "Staggered" then
		return false
	end
	if now < self.diveReadyAt then
		return false
	end
	if self.config.Dive.OnePerAirtime and not grounded and self.airDiveUsed then
		return false
	end
	return true
end

function MovementStateMachine.tryDive(self: Machine, now: number, grounded: boolean): boolean
	if not self:canDive(now, grounded) then
		return false
	end
	-- Any dive uses up the one-per-airtime allowance until we land in Normal.
	self.airDiveUsed = true
	setState(self, "Diving", now)
	return true
end

-- Knock the character over for `stunTime` seconds.
-- Returns false if ignored (e.g. during the post-recovery grace period).
function MovementStateMachine.knockOver(self: Machine, now: number, stunTime: number): boolean
	if now < self.graceUntil then
		return false
	end
	local cfg = self.config.Stumble
	stunTime = math.clamp(stunTime, cfg.MinTime, cfg.MaxTime)
	if self.state == "Stumbling" then
		-- Already down: extend, never shorten.
		self.stumbleEndsAt = math.max(self.stumbleEndsAt, now + stunTime)
		return true
	end
	self.stumbleEndsAt = now + stunTime
	self.cameFromStumble = true
	setState(self, "Stumbling", now)
	return true
end

-- Jump pressed while knocked over: get up a little sooner.
function MovementStateMachine.mashJump(self: Machine, _now: number)
	if self.state ~= "Stumbling" then
		return
	end
	local cfg = self.config.Stumble
	-- Can never cut below the minimum stun time measured from the hit.
	local earliest = self.enteredAt + cfg.MinTime
	self.stumbleEndsAt = math.max(earliest, self.stumbleEndsAt - cfg.MashReduce)
end

-- Very hard landing: short stagger. Only from Normal.
function MovementStateMachine.hardLanding(self: Machine, now: number): boolean
	if self.state ~= "Normal" then
		return false
	end
	setState(self, "Staggered", now)
	return true
end

-- Does the player steer with the normal Humanoid controls right now?
function MovementStateMachine.hasControl(self: Machine): boolean
	return self.state == "Normal" or self.state == "Staggered"
end

function MovementStateMachine.isKnockedOver(self: Machine): boolean
	return self.state == "Stumbling" or self.state == "Recovering"
end

-- Call every frame. Handles all timer-driven transitions.
function MovementStateMachine.update(self: Machine, now: number, grounded: boolean)
	local cfg = self.config
	local t = self:timeInState(now)
	local state = self.state

	if state == "Normal" then
		if grounded then
			self.airDiveUsed = false
		end
	elseif state == "Staggered" then
		if t >= cfg.HardLanding.Time then
			setState(self, "Normal", now)
		end
	elseif state == "Diving" then
		if grounded and t >= DIVE_LAND_GRACE then
			setState(self, "Sliding", now)
		elseif t >= cfg.Dive.MaxDiveTime then
			self.cameFromStumble = false
			setState(self, "Recovering", now)
		end
	elseif state == "Sliding" then
		if t >= cfg.Dive.SlideTime then
			self.cameFromStumble = false
			setState(self, "Recovering", now)
		end
	elseif state == "Stumbling" then
		local timeUp = now >= self.stumbleEndsAt
		if (timeUp and grounded) or now >= self.stumbleEndsAt + STUMBLE_AIR_SAFETY then
			setState(self, "Recovering", now)
		end
	elseif state == "Recovering" then
		if t >= cfg.Recover.Time then
			if self.cameFromStumble then
				self.graceUntil = now + cfg.Stumble.GraceTime
			end
			self.cameFromStumble = false
			self.diveReadyAt = now + cfg.Dive.Cooldown
			setState(self, "Normal", now)
		end
	end
end

-- Back to a clean Normal state (respawn, round start, teleport).
function MovementStateMachine.reset(self: Machine, now: number)
	self.diveReadyAt = now
	self.airDiveUsed = false
	self.stumbleEndsAt = 0
	self.graceUntil = 0
	self.cameFromStumble = false
	setState(self, "Normal", now)
end

return MovementStateMachine
