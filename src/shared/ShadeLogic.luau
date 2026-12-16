--[[
	ShadeLogic (shared, pure)
	=========================
	The rules for Shade Shift (Maps/ShadeShift.luau), kept pure so they can
	be unit-tested (tests/ShadeLogic.spec.luau).

	The floor is a grid of coloured tiles. Each call:
	  1. the tiles get fresh random colours (every colour in play appears
	     at least a few times, so there is always somewhere to go)
	  2. a big board shows one colour, by colour and by name
	  3. when the countdown ends, every tile of any other colour drops away
	     for a moment, then the floor comes back for the next call
	Calls get quicker, and more colours come into play, as the round goes.
]]

local ShadeLogic = {}

export type Rand = () -> number

-- The palette, in the order colours come into play. Names are shown on the
-- board too, so the game doesn't rely on telling colours apart.
ShadeLogic.Shades = {
	{ name = "RED", color = Color3.fromRGB(235, 80, 80) },
	{ name = "BLUE", color = Color3.fromRGB(70, 140, 240) },
	{ name = "YELLOW", color = Color3.fromRGB(250, 215, 70) },
	{ name = "GREEN", color = Color3.fromRGB(90, 200, 110) },
	{ name = "PURPLE", color = Color3.fromRGB(170, 110, 230) },
	{ name = "ORANGE", color = Color3.fromRGB(250, 150, 60) },
}

-- How many colours are in play on call number `call` (1, 2, 3, ...).
function ShadeLogic.colorsFor(call: number): number
	return math.clamp(3 + math.floor((call - 1) / 2), 3, #ShadeLogic.Shades)
end

-- Seconds the board shows the colour before the drop, on call `call`.
-- Starts at `slow`, loses `step` each call, never below `fast`.
function ShadeLogic.showTime(call: number, slow: number, fast: number, step: number): number
	return math.max(fast, slow - (call - 1) * step)
end

-- Fresh colours for `count` tiles using colours 1..`colors`. Each colour
-- gets at least `minEach` tiles (when there are enough tiles), the rest
-- are random. Returns a list of colour indexes, one per tile.
function ShadeLogic.deal(count: number, colors: number, minEach: number, rand: Rand): { number }
	local deck = {}
	local guaranteed = math.min(minEach, math.floor(count / colors))
	for c = 1, colors do
		for _ = 1, guaranteed do
			table.insert(deck, c)
		end
	end
	while #deck < count do
		table.insert(deck, math.clamp(math.floor(rand() * colors) + 1, 1, colors))
	end
	-- Shuffle (Fisher-Yates) so the guaranteed ones are spread about.
	for i = #deck, 2, -1 do
		local j = math.clamp(math.floor(rand() * i) + 1, 1, i)
		deck[i], deck[j] = deck[j], deck[i]
	end
	return deck
end

-- The colour to call: one of 1..`colors` that is on the floor, and not the
-- same as `last` when there is another choice.
function ShadeLogic.pickCall(dealt: { number }, colors: number, last: number?, rand: Rand): number
	local present = {}
	for _, c in dealt do
		present[c] = true
	end
	local options = {}
	for c = 1, colors do
		if present[c] and c ~= last then
			table.insert(options, c)
		end
	end
	if #options == 0 then
		for c = 1, colors do
			if present[c] then
				table.insert(options, c)
			end
		end
	end
	if #options == 0 then
		return 1
	end
	return options[math.clamp(math.floor(rand() * #options) + 1, 1, #options)]
end

-- Indexes of tiles that drop on this call (every tile not of `call`).
function ShadeLogic.dropping(dealt: { number }, call: number): { number }
	local out = {}
	for i, c in dealt do
		if c ~= call then
			table.insert(out, i)
		end
	end
	return out
end

return ShadeLogic
