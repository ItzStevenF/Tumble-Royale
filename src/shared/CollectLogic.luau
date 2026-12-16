--[[
	CollectLogic (shared, pure)
	===========================
	Rules for Collection mode (GameModes/Collect.luau) and the bots that
	play it. No Instances here; unit-tested in tests/CollectLogic.spec.luau.

	freeSpots(total, busy) -> { index }
	    Spot indices (1..total) that have no item on them now.
	pickSpot(total, busy, avoid, rand) -> index?
	    A random free spot, avoiding `avoid` (where an item was just taken)
	    when there is any other choice.
	inReach(offset, radius, height) -> boolean
	    Is a player whose root is `offset` away from an item close enough
	    to grab it?
	fill(entries, slots) -> { key }
	    At time up: who takes the remaining places, most items first, ties
	    by entry order; nobody with zero items qualifies.
	pickItem(me, items, maxRise, profile, rand) -> index?
	    Which item a bot heads for: only items it could walk to (no more
	    than `maxRise` above or below its feet); usually the nearest, but
	    weaker bots often pick a worse one.
	counterText / hintText: HUD strings.
]]

local CollectLogic = {}

CollectLogic.REACH = 3.5
CollectLogic.REACH_HEIGHT = 5

type Rand = () -> number
type Profile = { skill: number }

function CollectLogic.freeSpots(total: number, busy: { [number]: boolean }): { number }
	local out = {}
	for i = 1, total do
		if not busy[i] then
			table.insert(out, i)
		end
	end
	return out
end

function CollectLogic.pickSpot(total: number, busy: { [number]: boolean }, avoid: number?, rand: Rand): number?
	local free = CollectLogic.freeSpots(total, busy)
	if #free == 0 then
		return nil
	end
	if avoid and #free > 1 then
		for i, index in free do
			if index == avoid then
				table.remove(free, i)
				break
			end
		end
	end
	return free[math.clamp(math.floor(rand() * #free) + 1, 1, #free)]
end

function CollectLogic.inReach(offset: Vector3, radius: number?, height: number?): boolean
	local r = radius or CollectLogic.REACH
	if math.abs(offset.Y) > (height or CollectLogic.REACH_HEIGHT) then
		return false
	end
	return offset.X * offset.X + offset.Z * offset.Z <= r * r
end

function CollectLogic.fill(entries: { { key: any, score: number } }, slots: number): { any }
	local ranked = {}
	for i, entry in entries do
		table.insert(ranked, { key = entry.key, score = entry.score, order = i })
	end
	table.sort(ranked, function(a, b)
		if a.score ~= b.score then
			return a.score > b.score
		end
		return a.order < b.order
	end)
	local out = {}
	for _, entry in ranked do
		if #out >= slots or entry.score <= 0 then
			break
		end
		table.insert(out, entry.key)
	end
	return out
end

function CollectLogic.pickItem(me: Vector3, items: { Vector3 }, maxRise: number, p: Profile, rand: Rand): number?
	local reachable = {}
	for i, pos in items do
		if math.abs(pos.Y - me.Y) <= maxRise then
			table.insert(reachable, i)
		end
	end
	if #reachable == 0 then
		return nil
	end
	if rand() < 0.45 + p.skill * 0.5 then
		local best, bestDistance = reachable[1], math.huge
		for _, i in reachable do
			local offset = items[i] - me
			local d = offset.X * offset.X + offset.Z * offset.Z
			if d < bestDistance then
				best, bestDistance = i, d
			end
		end
		return best
	end
	return reachable[math.clamp(math.floor(rand() * #reachable) + 1, 1, #reachable)]
end

function CollectLogic.counterText(done: number, target: number): string
	return string.format("DONE %d / %d", done, target)
end

function CollectLogic.hintText(have: number, goal: number): string
	return string.format("Grab the glowing stars! You have %d / %d", math.min(have, goal), goal)
end

return CollectLogic
