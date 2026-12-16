--!strict
--[[
	MovementCheck
	=============
	Pure anti-cheat maths used by Services/MovementValidator. No Roblox
	services, so it is unit-tested under Lune (tests/MovementCheck.spec).

	Each player's character is simulated by their own computer (network
	ownership), so a cheat can move it anywhere. The server samples every
	character's position a few times a second and asks `step` whether the
	move since the last sample was believable:

	  "ok"        normal movement; the position becomes the last good one
	  "teleport"  moved further in one sample than any legit push allows
	  "speeding"  above SuspiciousSpeed for longer than SustainTime
	  "grace"     the server itself just moved the character (respawn,
	              round start, teleport pad); accepted, nothing learnt

	Only horizontal distance counts: falling and bounce pads are vertical.
	Knockbacks, conveyors and spinners are short spikes well under the
	limits (see Config.Validation).

	Strikes: every non-ok verdict adds one; they fade (StrikeDecay seconds
	each). The validator rubber-bands on every strike and can kick at
	KickStrikes (0 = never kick, the default until tuned in Studio).
]]

local MovementCheck = {}

export type Settings = {
	SuspiciousSpeed: number, -- studs/s held for SustainTime = speeding
	SustainTime: number,
	TeleportSpeed: number, -- studs/s in one sample = teleport
	MinTeleportDistance: number, -- never call a jump shorter than this a teleport
	GraceTime: number, -- seconds after a server move to wait for it to land
	GraceRadius: number, -- how close to the server's target counts as landed
	StrikeDecay: number, -- seconds for one strike to fade
}

export type State = {
	lastGood: Vector3?, -- last position under the speed limit
	prev: Vector3?, -- last sample that moved (speed is measured from here)
	prevTime: number,
	overSince: number?,
	graceUntil: number,
	graceTarget: Vector3?,
	strikes: number,
	strikeTime: number,
}

function MovementCheck.newState(): State
	return { lastGood = nil, prev = nil, prevTime = 0, overSince = nil, graceUntil = 0, graceTarget = nil, strikes = 0, strikeTime = 0 }
end

-- The server is about to move this character to `target` on purpose.
-- For GraceTime seconds the character may be at its old spot (the move
-- hasn't reached the client yet) or near the target; anywhere else is
-- still a teleport, so the window can't be used to cheat.
function MovementCheck.expectMove(state: State, now: number, settings: Settings, target: Vector3)
	state.graceUntil = now + settings.GraceTime
	state.graceTarget = target
	state.overSince = nil
end

local function flatDistance(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

-- Forget the last position (new character, left the game).
function MovementCheck.reset(state: State)
	state.lastGood = nil
	state.prev = nil
	state.overSince = nil
end

local function fade(state: State, now: number, settings: Settings)
	if state.strikes > 0 and settings.StrikeDecay > 0 then
		local faded = math.floor((now - state.strikeTime) / settings.StrikeDecay)
		if faded > 0 then
			state.strikes = math.max(state.strikes - faded, 0)
			state.strikeTime += faded * settings.StrikeDecay
		end
	end
end

local function strike(state: State, now: number, settings: Settings)
	fade(state, now, settings)
	if state.strikes == 0 then
		state.strikeTime = now
	end
	state.strikes += 1
end

-- Judge the move since the previous sample. Returns the verdict and the
-- horizontal speed. On "teleport" and "speeding" the caller puts the
-- character back at `state.lastGood`.
--
-- Lag: if a player's connection stalls, the server sees them frozen and
-- then catching up in one jump. A sample that hasn't moved at all doesn't
-- restart the clock, so the catch-up is spread over the whole stall.
function MovementCheck.step(state: State, position: Vector3, now: number, settings: Settings): (string, number)
	fade(state, now, settings)
	local prev = state.prev
	if not prev or not state.lastGood then
		-- First sample of this character: trust where it starts.
		state.lastGood = position
		state.prev = position
		state.prevTime = now
		state.overSince = nil
		return "ok", 0
	end
	local target = state.graceTarget
	if target and now < state.graceUntil then
		if flatDistance(position, target) <= settings.GraceRadius then
			-- The server's move has landed: start again from here.
			state.lastGood = position
			state.prev = position
			state.prevTime = now
			state.graceTarget = nil
			state.graceUntil = 0
			return "grace", 0
		end
		if flatDistance(position, prev) <= settings.MinTeleportDistance then
			return "grace", 0 -- not landed yet; still near the old spot
		end
		-- Neither: fall through and judge it like any other move.
	elseif target then
		state.graceTarget = nil -- window over
	end
	if position == prev then
		return "ok", 0 -- frozen (standing still, or a replication stall)
	end
	local dt = now - state.prevTime
	state.prevTime = now
	local flat = Vector3.new(position.X - prev.X, 0, position.Z - prev.Z).Magnitude
	local speed = flat / math.max(dt, 1 / 240)
	if flat > settings.MinTeleportDistance and speed > settings.TeleportSpeed then
		strike(state, now, settings)
		state.overSince = nil
		state.prev = state.lastGood
		return "teleport", speed
	end
	if speed > settings.SuspiciousSpeed then
		state.overSince = state.overSince or now
		if now - (state.overSince :: number) >= settings.SustainTime then
			strike(state, now, settings)
			state.overSince = nil
			state.prev = state.lastGood
			return "speeding", speed
		end
		-- Over the limit, but not for long yet: follow it, don't trust it.
		state.prev = position
		return "ok", speed
	end
	state.overSince = nil
	state.lastGood = position
	state.prev = position
	return "ok", speed
end

return MovementCheck
