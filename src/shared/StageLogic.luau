--[[
	StageLogic (shared, pure)
	=========================
	The rules for Spotlight Stage (Maps/SpotlightStage.luau), kept pure so
	they can be unit-tested (tests/StageLogic.spec.luau).

	The stage is a round floor cut into rings, and each ring into equal
	slices (tiles). Two things take tiles away:
	  * blackouts: every few seconds the lights go out over a slice of the
	    stage (a pie wedge). The tiles in it glow red for a moment, then
	    drop. Blackouts come faster as the round goes on.
	  * curtain calls: at set times the whole outermost ring that is left
	    folds away, so the stage shrinks.
	The centre disc never drops.
]]

local StageLogic = {}

export type Rand = () -> number
export type Ring = { inner: number, outer: number, slices: number }
export type Tile = {
	ring: number,
	slice: number,
	angle: number, -- radians, centre of the slice
	radius: number, -- middle of the ring
	width: number, -- across the slice, at the ring's outer edge (so tiles meet)
	depth: number, -- outer - inner
	x: number,
	z: number,
	alive: boolean,
}

local TAU = math.pi * 2

-- Every tile of the given rings, ring by ring, slice by slice. Slices in
-- odd rings are turned half a slice so the seams don't line up.
function StageLogic.layout(rings: { Ring }): { Tile }
	local tiles = {}
	for r, ring in rings do
		local step = TAU / ring.slices
		local offset = if r % 2 == 1 then step / 2 else 0
		local mid = (ring.inner + ring.outer) / 2
		for s = 1, ring.slices do
			local a = (s - 1) * step + offset
			table.insert(tiles, {
				ring = r,
				slice = s,
				angle = a,
				radius = mid,
				width = 2 * ring.outer * math.sin(step / 2),
				depth = ring.outer - ring.inner,
				x = math.cos(a) * mid,
				z = math.sin(a) * mid,
				alive = true,
			})
		end
	end
	return tiles
end

-- Smallest difference between two angles, in radians (0..pi).
function StageLogic.angleGap(a: number, b: number): number
	local d = (a - b) % TAU
	return math.min(d, TAU - d)
end

-- Live tiles whose centre is within `halfWidth` radians of `angle`.
function StageLogic.wedgeHits(tiles: { Tile }, angle: number, halfWidth: number): { number }
	local hit = {}
	for i, tile in tiles do
		if tile.alive and StageLogic.angleGap(tile.angle, angle) <= halfWidth then
			table.insert(hit, i)
		end
	end
	return hit
end

local function aliveCount(tiles: { Tile }): number
	local n = 0
	for _, tile in tiles do
		if tile.alive then
			n += 1
		end
	end
	return n
end

-- A blackout: a random wedge that takes at least one tile but no more than
-- `maxShare` of the live tiles (so one wave never clears the stage).
-- Tries a few angles; returns the tile indexes, or nil if none fit.
function StageLogic.pickBlackout(tiles: { Tile }, halfWidth: number, maxShare: number, rand: Rand): { number }?
	local alive = aliveCount(tiles)
	if alive == 0 then
		return nil
	end
	local cap = math.max(1, math.floor(alive * maxShare))
	for _ = 1, 8 do
		local hit = StageLogic.wedgeHits(tiles, rand() * TAU, halfWidth)
		if #hit > 0 and #hit <= cap then
			return hit
		end
	end
	return nil
end

-- Seconds until the next blackout, `elapsed` seconds in: eases from
-- `slow` down to `fast` by `rampTime`.
function StageLogic.interval(elapsed: number, slow: number, fast: number, rampTime: number): number
	local t = math.clamp(elapsed / rampTime, 0, 1)
	return slow + (fast - slow) * t
end

-- The outermost ring that still has a live tile, or nil.
function StageLogic.outermostRing(tiles: { Tile }): number?
	local best = nil
	for _, tile in tiles do
		if tile.alive and (best == nil or tile.ring > best) then
			best = tile.ring
		end
	end
	return best
end

-- Live tiles of one ring.
function StageLogic.ringTiles(tiles: { Tile }, ring: number): { number }
	local out = {}
	for i, tile in tiles do
		if tile.alive and tile.ring == ring then
			table.insert(out, i)
		end
	end
	return out
end

-- How many curtain calls are due by `elapsed` seconds, given their times.
function StageLogic.curtainsDue(elapsed: number, times: { number }): number
	local n = 0
	for _, t in times do
		if elapsed >= t then
			n += 1
		end
	end
	return n
end

return StageLogic
