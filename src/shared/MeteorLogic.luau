--[[
	MeteorLogic
	===========
	Rules for Meteor Meadow (survival): every so often a few floor tiles
	glow (a shadow grows on them), and WARN seconds later a meteor lands
	and the tile is gone. Waves come faster and bigger as the round goes
	on, but a few tiles are always left standing.

	Pure functions, no Roblox APIs (tests/MeteorLogic.spec.luau).
]]

local MeteorLogic = {}

MeteorLogic.WARN = 1.6 -- seconds a tile glows before its meteor lands
MeteorLogic.KEEP = 12 -- tiles that are never targeted (the round must end on solid ground)
MeteorLogic.FIRST = 4 -- seconds after GO before the first wave

type Rand = () -> number

-- Seconds between waves, `elapsed` seconds into the round.
function MeteorLogic.interval(elapsed: number): number
	return math.max(1.4, 3.2 - elapsed * 0.03)
end

-- How many tiles the next wave targets, leaving at least `keep` intact.
function MeteorLogic.waveSize(elapsed: number, intact: number, keep: number?): number
	local want = 1 + math.floor(elapsed / 15)
	return math.clamp(want, 0, math.max(0, intact - (keep or MeteorLogic.KEEP)))
end

-- `k` different indices from 1..n, in random order.
function MeteorLogic.pick(n: number, k: number, rand: Rand): { number }
	local pool = table.create(n)
	for i = 1, n do
		pool[i] = i
	end
	local out = {}
	for i = 1, math.min(k, n) do
		local j = i + math.floor(rand() * (n - i + 1))
		pool[i], pool[j] = pool[j], pool[i]
		table.insert(out, pool[i])
	end
	return out
end

-- How far the meteor has fallen (0 at the top, 1 on the tile) after `t`
-- of the warning: it speeds up as it falls, like something dropping.
function MeteorLogic.fall(t: number): number
	local x = math.clamp(t / MeteorLogic.WARN, 0, 1)
	return x * x
end

return MeteorLogic
