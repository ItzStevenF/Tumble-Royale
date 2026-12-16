--!strict
--[[
	GustLogic
	=========
	Pure timing for Weathervane Hill (Maps/WeathervaneHill.luau): gusts of
	wind that come from a new compass direction each time, after a
	warning, and grow a little stronger each time. No Roblox APIs, so it
	runs in the Lune tests.

	GustLogic.at(t, options) -> (state, index, strength)
	    state     "calm" | "warn" | "blow"
	    index     which gust this is (0 before the first warning, then
	              1, 2, 3, ...); the warning and the calm after a blow
	              share the blow's index
	    strength  the wind's drift speed (studs/s) while blowing, else 0

	GustLogic.direction(index, seed) -> Vector3
	    Which way gust `index` blows: one of 8 compass directions, a flat
	    unit vector. Two gusts in a row never blow the same way, and every
	    8 gusts use all 8 directions once.
]]

export type Options = {
	firstCalm: number, -- seconds of calm before the first warning
	warn: number, -- warning length (the vane swings round)
	blow: number, -- how long a gust blows
	calm: number, -- calm after each gust
	base: number, -- first gust's strength
	step: number, -- added per gust
	max: number, -- strength never goes above this
}

local GustLogic = {}

GustLogic.DEFAULT = {
	firstCalm = 6,
	warn = 2,
	blow = 4,
	calm = 3,
	base = 6,
	step = 1.2,
	max = 15,
} :: Options

function GustLogic.strength(index: number, options: Options): number
	if index < 1 then
		return 0
	end
	return math.min(options.base + options.step * (index - 1), options.max)
end

function GustLogic.at(t: number, options: Options?): (string, number, number)
	local o = options or GustLogic.DEFAULT
	if t < o.firstCalm then
		return "calm", 0, 0
	end
	local cycle = o.warn + o.blow + o.calm
	local u = t - o.firstCalm
	local index = math.floor(u / cycle) + 1
	local into = u - (index - 1) * cycle
	if into < o.warn then
		return "warn", index, 0
	elseif into < o.warn + o.blow then
		return "blow", index, GustLogic.strength(index, o)
	end
	return "calm", index, 0
end

function GustLogic.direction(index: number, seed: number?): Vector3
	-- Stepping by 5 round 8 slots visits every slot once per 8 steps and
	-- never repeats a slot twice in a row.
	local slot = (index * 5 + (seed or 0)) % 8
	local angle = math.rad(slot * 45)
	return Vector3.new(math.cos(angle), 0, math.sin(angle))
end

return GustLogic
