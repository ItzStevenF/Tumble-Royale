--[[
	BombLogic (shared, pure)
	========================
	Rules for the Hot Bomb mode (GameModes/Bomb.luau) and the bots that play
	it. No Instances here; unit-tested in tests/BombLogic.spec.luau.

	bombCount(n, target) -> number
	    How many bombs to hand out: enough that the holders at the end are
	    the ones knocked out (n - target), but never more than half the
	    players, so there is always someone to pass to. 0 when n < 2.
	canGive(now, receivedAt) / canTake(now, gaveAt) -> boolean
	    A new holder must keep the bomb for GIVE_GRACE s before passing it
	    on, and someone who just passed one can't be handed one back for
	    NO_RETURN s (no instant ping-pong).
	closest(from, candidates, range) -> key?
	    The nearest candidate { key, pos } within `range` flat studs and a
	    small height band; nil if none.
	blinkPeriod(timeLeft) -> seconds
	    How fast the bomb's fuse light blinks: faster near the end.
	pickChase(me, targets, profile, rand) -> index?
	    Which bomb-free player a bot holding a bomb goes after: usually the
	    nearest, but weaker bots often pick a worse one.
	fleePoint(me, threats, center, radius, step) -> Vector3
	    Where a bomb-free bot runs to: away from nearby bomb holders
	    (closer ones count more), kept inside the arena circle.
]]

local BombLogic = {}

BombLogic.GIVE_GRACE = 0.6
BombLogic.NO_RETURN = 1.5
BombLogic.PASS_RANGE = 4.5
BombLogic.HEIGHT_BAND = 4

type Profile = { skill: number }
type Rand = () -> number

function BombLogic.bombCount(n: number, target: number): number
	if n < 2 then
		return 0
	end
	return math.clamp(n - target, 1, math.floor(n / 2))
end

function BombLogic.canGive(now: number, receivedAt: number): boolean
	return now - receivedAt >= BombLogic.GIVE_GRACE
end

function BombLogic.canTake(now: number, gaveAt: number?): boolean
	return gaveAt == nil or now - gaveAt >= BombLogic.NO_RETURN
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

function BombLogic.closest(from: Vector3, candidates: { { key: any, pos: Vector3 } }, range: number): any?
	local best, bestDistance = nil, range
	for _, c in candidates do
		if math.abs(c.pos.Y - from.Y) <= BombLogic.HEIGHT_BAND then
			local d = flat(c.pos - from).Magnitude
			if d <= bestDistance then
				best, bestDistance = c.key, d
			end
		end
	end
	return best
end

function BombLogic.blinkPeriod(timeLeft: number): number
	if timeLeft > 20 then
		return 1
	elseif timeLeft > 10 then
		return 0.5
	elseif timeLeft > 5 then
		return 0.25
	end
	return 0.12
end

function BombLogic.pickChase(me: Vector3, targets: { Vector3 }, p: Profile, rand: Rand): number?
	if #targets == 0 then
		return nil
	end
	if rand() < 0.5 + p.skill * 0.45 then
		local best, bestDistance = 1, math.huge
		for i, pos in targets do
			local d = flat(pos - me).Magnitude
			if d < bestDistance then
				best, bestDistance = i, d
			end
		end
		return best
	end
	return math.clamp(math.floor(rand() * #targets) + 1, 1, #targets)
end

function BombLogic.fleePoint(me: Vector3, threats: { Vector3 }, center: Vector3, radius: number, step: number): Vector3
	local away = Vector3.zero
	for _, t in threats do
		local offset = flat(me - t)
		local d = math.max(offset.Magnitude, 0.5)
		away += offset.Unit * (1 / (d * d))
	end
	if away.Magnitude < 1e-6 then
		-- No threats (or standing right on one): head for the middle.
		away = flat(center - me)
		if away.Magnitude < 1e-6 then
			away = Vector3.new(1, 0, 0)
		end
	end
	local dir = away.Unit
	local flatCenter = Vector3.new(center.X, me.Y, center.Z)
	local function inside(p: Vector3): boolean
		return flat(p - flatCenter).Magnitude <= radius
	end
	local straight = me + dir * step
	if inside(straight) then
		return straight
	end
	-- Against the edge: slide along it, whichever side keeps us inside and
	-- is further from the threats.
	local left = Vector3.new(-dir.Z, 0, dir.X)
	local options = { me + left * step, me - left * step }
	local best, bestScore = nil, -math.huge
	for _, option in options do
		if inside(option) then
			local score = 0
			for _, t in threats do
				score += flat(option - t).Magnitude
			end
			if score > bestScore then
				best, bestScore = option, score
			end
		end
	end
	if best then
		return best
	end
	-- Nowhere good: step toward the middle.
	return me + flat(flatCenter - me).Unit * step
end

return BombLogic
