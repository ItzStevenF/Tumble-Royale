--[[
	CrownLogic (shared, pure)
	=========================
	The maths of Crown mode (GameModes/Crown.luau), kept pure so it can be
	unit-tested (tests/CrownLogic.spec.luau).

	Crown mode: a glowing gold circle (the crown zone) sits somewhere on the
	map and hops to a new spot every so often. Standing in it builds up
	your crown time. Reach the goal and you qualify. A crowded circle
	(more than CROWD_LIMIT people) fills everyone's time at half speed, so
	it pays to push people out. At time up the rest of the places go to
	whoever has the most crown time.
]]

local CrownLogic = {}

CrownLogic.CROWD_LIMIT = 4

export type Rand = () -> number

-- Is a point (offset from the zone centre) inside the zone? Flat distance
-- within `radius`, and between the zone floor and `height` above it.
function CrownLogic.inZone(offset: Vector3, radius: number, height: number): boolean
	if offset.Y < -1 or offset.Y > height then
		return false
	end
	return offset.X * offset.X + offset.Z * offset.Z <= radius * radius
end

-- How fast crown time fills (seconds per second) with `count` in the zone.
function CrownLogic.rate(count: number): number
	if count <= 0 then
		return 0
	end
	return if count > CrownLogic.CROWD_LIMIT then 0.5 else 1
end

-- Next spot index: any but the current one (if there is a choice).
function CrownLogic.nextSpot(count: number, current: number?, rand: Rand): number
	if count <= 1 then
		return 1
	end
	if not current then
		return math.floor(rand() * count) + 1
	end
	local pick = math.floor(rand() * (count - 1)) + 1
	if pick >= current then
		pick += 1
	end
	return pick
end

-- At time up: who takes the remaining `slots` places. `entries` is a list
-- of { key = any, score = number } in a stable order (ties keep it).
-- Nobody with zero crown time qualifies. Returns the keys, best first.
function CrownLogic.fill(entries: { { key: any, score: number } }, slots: number): { any }
	local ranked = table.clone(entries)
	for i, entry in ranked do
		(entry :: any)._order = i
	end
	table.sort(ranked, function(a: any, b: any)
		if a.score ~= b.score then
			return a.score > b.score
		end
		return a._order < b._order
	end)
	local out = {}
	for _, entry in ranked do
		if #out >= slots or entry.score <= 0 then
			break
		end
		table.insert(out, entry.key)
	end
	for _, entry in ranked do
		(entry :: any)._order = nil
	end
	return out
end

-- HUD counter text.
function CrownLogic.counterText(crowned: number, target: number): string
	return string.format("CROWNED %d / %d", crowned, target)
end

-- Hint text for one contestant.
function CrownLogic.hintText(time: number, goal: number): string
	return string.format("Stand in the gold circle! Your crown time: %.1f / %d s", math.min(time, goal), goal)
end

return CrownLogic
