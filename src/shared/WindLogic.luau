--[[
	WindLogic (shared, pure)
	========================
	Timing for gusts in wind maps. No Instances here, so it's unit-tested
	in tests/WindLogic.spec.luau. Maps turn these answers into WindZone
	attributes (Direction / Strength), which players' clients and the
	server-side bots both read every frame.

	cross(t, cycle, pause, warn)
	    A crosswind that blows one way, rests, blows the other way, rests.
	    Returns side (+1 / -1: which way it blows or will blow next),
	    on (blowing now) and warning (resting, and about to blow `side`).
	gust(t, calm, blow, ramp)
	    A headwind that rests for `calm` s, then blows for `blow` s,
	    easing in over `ramp` s. Returns strength 0..1 and warning.
	turning(t, period)
	    A wind that turns full circle every `period` s. Returns a flat
	    unit Vector3.
]]

local WindLogic = {}

function WindLogic.cross(t: number, cycle: number, pause: number, warn: number): (number, boolean, boolean)
	local half = cycle / 2
	local u = t % cycle
	local blowing = if u < half then 1 else -1
	local into = u % half
	local blowFor = half - pause
	if into < blowFor then
		return blowing, true, false
	end
	-- Resting: the next blow goes the other way.
	local warning = into >= half - warn
	return -blowing, false, warning
end

function WindLogic.gust(t: number, calm: number, blow: number, ramp: number): (number, boolean)
	local u = t % (calm + blow)
	if u < calm then
		return 0, u >= calm - 1
	end
	local into = u - calm
	if ramp <= 0 or into >= ramp then
		return 1, false
	end
	return into / ramp, false
end

function WindLogic.turning(t: number, period: number): Vector3
	local angle = (t / period) * math.pi * 2
	return Vector3.new(math.cos(angle), 0, math.sin(angle))
end

return WindLogic
