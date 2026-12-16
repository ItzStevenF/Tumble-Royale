--!strict
--[[
	PadLogic
	========
	Pure rules for Pad Grab mode (GameModes/Pads.luau). No Roblox services,
	so the unit tests can run them outside Studio (tests/PadLogic.spec.luau).

	How a round works: everyone roams while the pads are dark. Then some
	pads light up ("GRAB!"), fewer pads than players. Stand on a lit pad to
	claim it (one contestant per pad; step off and you lose it). When the
	grab time ends, anyone without a pad is out. Repeat until only the
	qualify target is left.

	padsFor(alive, target, cutShare) -> number
	    How many pads light up: about `cutShare` of the players miss out
	    (at least 1), but never fewer pads than the qualify target.
	choosePads(total, count, rand) -> { number }
	    Which pad indices light up (a random set of `count`).
	onPad(padTop, padRadius, root) -> boolean
	    Is a character's root part standing on this pad?
	claim(pads, owners, order, positions, radius) -> owners
	    Update who holds which lit pad. `pads` is { Vector3 } (pad top
	    centres, lit pads only), `owners` maps pad index -> key, `order`
	    lists everyone still in (ties go to whoever comes first), and
	    `positions` maps key -> root position. Holders who stepped off lose
	    their pad; free pads go to the closest contestant standing on them
	    who has no pad yet.
	knockOuts(order, owners, positions, pads, maxOut) -> { key }
	    Who is out when the grab ends: everyone without a pad, farthest
	    from any lit pad first, but no more than `maxOut` (so the round
	    never drops below its target).
	counterText / hintText: HUD strings.
]]

local PadLogic = {}

PadLogic.REACH_HEIGHT = 6 -- root part may be up to this far above the pad top

type Rand = () -> number

function PadLogic.padsFor(alive: number, target: number, cutShare: number): number
	if alive <= 0 then
		return 0
	end
	local cut = math.max(1, math.ceil(alive * cutShare))
	return math.max(math.min(target, alive - 1), alive - cut, 1)
end

function PadLogic.choosePads(total: number, count: number, rand: Rand): { number }
	local indices = {}
	for i = 1, total do
		indices[i] = i
	end
	-- Fisher-Yates shuffle, then take the first `count`.
	for i = total, 2, -1 do
		local j = math.floor(rand() * i) + 1
		indices[i], indices[j] = indices[j], indices[i]
	end
	local out = {}
	for i = 1, math.min(count, total) do
		table.insert(out, indices[i])
	end
	table.sort(out)
	return out
end

local function flatDistance(a: Vector3, b: Vector3): number
	local dx, dz = a.X - b.X, a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz)
end

function PadLogic.onPad(padTop: Vector3, padRadius: number, root: Vector3): boolean
	local dy = root.Y - padTop.Y
	return dy >= -1 and dy <= PadLogic.REACH_HEIGHT and flatDistance(padTop, root) <= padRadius
end

function PadLogic.claim(
	pads: { Vector3 },
	owners: { [number]: any },
	order: { any },
	positions: { [any]: Vector3 },
	radius: number
): { [number]: any }
	local result = {}
	local holding = {}
	-- Keep holders who are still on their pad.
	for index, key in owners do
		local pad = pads[index]
		local pos = positions[key]
		if pad and pos and PadLogic.onPad(pad, radius, pos) and not holding[key] then
			result[index] = key
			holding[key] = true
		end
	end
	-- Hand out free pads, closest first.
	for index, pad in pads do
		if result[index] == nil then
			local best, bestDistance = nil, math.huge
			for _, key in order do
				local pos = positions[key]
				if not holding[key] and pos and PadLogic.onPad(pad, radius, pos) then
					local d = flatDistance(pad, pos)
					if d < bestDistance then
						best, bestDistance = key, d
					end
				end
			end
			if best ~= nil then
				result[index] = best
				holding[best] = true
			end
		end
	end
	return result
end

function PadLogic.knockOuts(
	order: { any },
	owners: { [number]: any },
	positions: { [any]: Vector3 },
	pads: { Vector3 },
	maxOut: number
): { any }
	local safe = {}
	for _, key in owners do
		safe[key] = true
	end
	local out = {}
	for i, key in order do
		if not safe[key] then
			local nearest = math.huge
			local pos = positions[key]
			if pos then
				for _, pad in pads do
					nearest = math.min(nearest, flatDistance(pad, pos))
				end
			end
			table.insert(out, { key = key, distance = nearest, order = i })
		end
	end
	table.sort(out, function(a, b)
		if a.distance ~= b.distance then
			return a.distance > b.distance
		end
		return a.order > b.order
	end)
	local keys = {}
	for i = 1, math.min(#out, math.max(maxOut, 0)) do
		table.insert(keys, out[i].key)
	end
	return keys
end

function PadLogic.counterText(state: string, alive: number, pads: number): string
	if state == "grab" then
		return string.format("PADS %d  ·  PLAYERS %d", pads, alive)
	end
	return string.format("ALIVE %d", alive)
end

function PadLogic.hintText(state: string, hasPad: boolean): string
	if state == "grab" then
		if hasPad then
			return "You've got a pad! Stay on it until time runs out."
		end
		return "GRAB A PAD! Stand on a glowing pad before time runs out."
	end
	return "Move around. When the pads light up, grab one!"
end

return PadLogic
