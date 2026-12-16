--!strict
--[[
	MathUtil
	========
	Small pure helpers. No Roblox services, so they can be unit tested
	with Lune (see tests/).
]]

local MathUtil = {}

-- Frame-rate independent smoothing toward a target.
-- rate: how fast (higher = snappier). Returns the blend factor 0..1.
function MathUtil.expAlpha(rate: number, dt: number): number
	return 1 - math.exp(-rate * dt)
end

function MathUtil.lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

function MathUtil.clamp01(x: number): number
	return math.clamp(x, 0, 1)
end

-- Move `current` toward `target` by at most `maxDelta`.
function MathUtil.approach(current: number, target: number, maxDelta: number): number
	if current < target then
		return math.min(current + maxDelta, target)
	end
	return math.max(current - maxDelta, target)
end

-- Horizontal (XZ) part of a vector.
function MathUtil.flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Unit horizontal direction, or `fallback` if v is (almost) vertical/zero.
function MathUtil.flatUnit(v: Vector3, fallback: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	if f.Magnitude < 1e-4 then
		return fallback
	end
	return f.Unit
end

-- Clamp a vector's length.
function MathUtil.clampMagnitude(v: Vector3, maxLength: number): Vector3
	local m = v.Magnitude
	if m > maxLength and m > 0 then
		return v * (maxLength / m)
	end
	return v
end

-- Map a knockback strength to a stun duration between minTime and maxTime.
-- strength at `threshold` gives minTime, at `maxImpulse` gives maxTime.
function MathUtil.stunTimeFor(
	strength: number,
	threshold: number,
	maxImpulse: number,
	minTime: number,
	maxTime: number
): number
	local t = MathUtil.clamp01((strength - threshold) / math.max(maxImpulse - threshold, 1e-3))
	return MathUtil.lerp(minTime, maxTime, t)
end

return MathUtil
