--[[
	IceLogic (shared, pure)
	=======================
	Crack waves for Ice Breaker (Maps/IceBreaker.luau), kept pure so they
	can be unit-tested (tests/IceLogic.spec.luau).

	Every few seconds a straight crack runs across the frozen pond. Slabs
	close to the line crack (a warning everyone can see), then break and
	sink. The waves come faster as the round goes on.
]]

local IceLogic = {}

export type Rand = () -> number

-- Seconds until the next wave, `elapsed` seconds into the round: starts
-- at `slow` and eases down to `fast` by `rampTime`.
function IceLogic.waveInterval(elapsed: number, slow: number, fast: number, rampTime: number): number
	local t = math.clamp(elapsed / rampTime, 0, 1)
	return slow + (fast - slow) * t
end

-- Distance on the ground (X/Z) from point (px, pz) to the infinite line
-- through (ox, oz) at `angle` radians.
function IceLogic.distanceToLine(px: number, pz: number, ox: number, oz: number, angle: number): number
	local dx, dz = math.cos(angle), math.sin(angle)
	-- Cross product of the line direction with the offset.
	return math.abs((px - ox) * dz - (pz - oz) * dx)
end

-- A random crack line: a point within `radius` of the centre and an angle.
function IceLogic.randomLine(radius: number, rand: Rand): (number, number, number)
	local r = math.sqrt(rand()) * radius
	local a = rand() * math.pi * 2
	return math.cos(a) * r, math.sin(a) * r, rand() * math.pi
end

-- Which slabs a crack hits. `slabs` is a list of { x, z, alive: boolean };
-- returns the indexes of live slabs within `halfWidth` of the line.
function IceLogic.hits(slabs: { { x: number, z: number, alive: boolean } }, ox: number, oz: number, angle: number, halfWidth: number): { number }
	local out = {}
	for i, slab in slabs do
		if slab.alive and IceLogic.distanceToLine(slab.x, slab.z, ox, oz, angle) <= halfWidth then
			table.insert(out, i)
		end
	end
	return out
end

-- Pick a crack that breaks something but never more than `maxShare` of the
-- slabs still standing. Tries a few random lines; nil if none fits.
function IceLogic.pickCrack(
	slabs: { { x: number, z: number, alive: boolean } },
	radius: number,
	halfWidth: number,
	maxShare: number,
	rand: Rand
): { number }?
	local alive = 0
	for _, slab in slabs do
		if slab.alive then
			alive += 1
		end
	end
	if alive == 0 then
		return nil
	end
	for _ = 1, 12 do
		local ox, oz, angle = IceLogic.randomLine(radius, rand)
		local hit = IceLogic.hits(slabs, ox, oz, angle, halfWidth)
		if #hit > 0 and #hit <= math.max(1, math.floor(alive * maxShare)) then
			return hit
		end
	end
	return nil
end

return IceLogic
