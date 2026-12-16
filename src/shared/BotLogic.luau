--[[
	BotLogic (shared, pure)
	=======================
	The decision-making parts of AI contestants that don't touch the world,
	so they can be unit-tested with Lune (tests/BotLogic.spec.luau).

	Every function that needs randomness takes `rand: () -> number`
	(0 <= n < 1), e.g. `function() return rng:NextNumber() end`.

	A bot's profile:
	  skill         0..1   how good it is overall
	  reaction      s      delay before it reacts to a gap or a beam
	  speedFactor   0..1   share of the top run speed it uses
	  mistakeChance 0..1   chance a reaction comes late or not at all
	  laneBias     -1..1   where across the course it likes to run
	  risk          0..1   how much it likes risky shortcuts
	  patience      s      how long it tries a blocked door or spot

	A map's bot route (map definition `botRoute`, offsets from the map
	origin, every race runs toward +Z):
	  { x = 0, z = 40, spread = 12 }           run to here (spread = lane width)
	  { branch = { { risk = 0.2, points = {...} }, { risk = 0.7, points = {...} } } }
	  { doors = { z = 32, xs = { -17, -10, ... } } }   a wall of doors
	  { pads = { z = 26, xs = { -18, -9, 0, 9, 18 } } } a row of stepping pads
	planRoute() turns that into a flat list of steps for one bot.
]]

local BotLogic = {}

export type Rand = () -> number

export type Profile = {
	skill: number,
	reaction: number,
	speedFactor: number,
	mistakeChance: number,
	laneBias: number,
	risk: number,
	patience: number,
}

export type Step = {
	kind: string, -- "point" | "doors" | "pads"
	x: number,
	z: number,
	spread: number,
	xs: { number }?,
}

--------------------------------------------------------------------------
-- Names (all original, built from two halves)
--------------------------------------------------------------------------
local FIRST = {
	"Wobble", "Jelly", "Bouncy", "Squish", "Tumble", "Noodle", "Pudding", "Bubble",
	"Pickle", "Waffle", "Sprinkle", "Puffin", "Doodle", "Marsh", "Gummy", "Zippy",
	"Fizzy", "Biscuit", "Muffin", "Turbo", "Wiggle", "Sock", "Pebble", "Sunny",
}
local SECOND = {
	"bean", "bop", "toes", "nugget", "pants", "flop", "sprout", "muffin",
	"zoom", "puff", "noggin", "boots", "wink", "tater", "dash", "biscuit",
	"jiggle", "bun", "skip", "mitt",
}

function BotLogic.name(rand: Rand): string
	local first = FIRST[math.floor(rand() * #FIRST) + 1]
	local second = SECOND[math.floor(rand() * #SECOND) + 1]
	if string.lower(first) == second then
		second = "bop"
	end
	return first .. second
end

-- `count` different names.
function BotLogic.names(count: number, rand: Rand): { string }
	local list, used = {}, {}
	local tries = 0
	while #list < count and tries < count * 50 do
		tries += 1
		local n = BotLogic.name(rand)
		if not used[n] then
			used[n] = true
			table.insert(list, n)
		end
	end
	-- Fallback if the name space ran out: number them.
	while #list < count do
		table.insert(list, "Tumbler" .. #list + 1)
	end
	return list
end

--------------------------------------------------------------------------
-- Skill
--------------------------------------------------------------------------

-- A believable mix: a few strong, most average, a few clumsy.
-- `average` (0..1) moves the whole field up or down.
function BotLogic.skillFor(rand: Rand, average: number?): number
	local avg = average or 0.55
	-- Sum of three randoms is bell-shaped around 0.5.
	local bell = (rand() + rand() + rand()) / 3
	return math.clamp(avg + (bell - 0.5) * 1.1, 0.05, 0.98)
end

function BotLogic.profile(skill: number, rand: Rand): Profile
	local s = math.clamp(skill, 0, 1)
	return {
		skill = s,
		reaction = 0.12 + (1 - s) * 0.42 + rand() * 0.08,
		speedFactor = 0.86 + s * 0.14,
		mistakeChance = 0.03 + (1 - s) * 0.22,
		laneBias = rand() * 2 - 1,
		risk = math.clamp(s * 0.6 + rand() * 0.4, 0, 1),
		patience = 0.8 + (1 - s) * 1.2 + rand() * 0.4,
	}
end

--------------------------------------------------------------------------
-- Reactions
--------------------------------------------------------------------------

-- How long to wait before reacting (jumping a gap, hopping a beam).
-- Returns nil when the bot misses it altogether.
function BotLogic.reactionDelay(p: Profile, rand: Rand): number?
	local roll = rand()
	if roll < p.mistakeChance * 0.35 then
		return nil -- didn't notice
	end
	local delay = p.reaction * (0.7 + rand() * 0.6)
	if roll < p.mistakeChance then
		delay *= 2 -- noticed late
	end
	return delay
end

-- Occasionally a bot hesitates for a moment (looks around, then goes).
function BotLogic.hesitation(p: Profile, rand: Rand): number
	if rand() < p.mistakeChance * 0.25 then
		return 0.3 + rand() * 0.6
	end
	return 0
end

--------------------------------------------------------------------------
-- Routes
--------------------------------------------------------------------------

-- Pick a branch: risk-takers prefer risky ones, but nobody always does.
function BotLogic.chooseBranch(options: { { risk: number? } }, p: Profile, rand: Rand): number
	local best, bestScore = 1, -math.huge
	for i, option in options do
		local risk = option.risk or 0.5
		local score = -math.abs(risk - p.risk) + rand() * 0.5
		if score > bestScore then
			best, bestScore = i, score
		end
	end
	return best
end

local function addPoint(steps: { Step }, point: any, p: Profile, rand: Rand)
	local spread = point.spread or 0
	-- Lane: mostly the bot's own bias, plus a little wobble per point.
	local offset = (p.laneBias * 0.8 + (rand() * 2 - 1) * 0.2) * spread / 2
	table.insert(steps, { kind = "point", x = point.x + offset, z = point.z, spread = spread })
end

function BotLogic.planRoute(route: { any }, p: Profile, rand: Rand): { Step }
	local steps: { Step } = {}
	for _, entry in route do
		if entry.branch then
			local option = entry.branch[BotLogic.chooseBranch(entry.branch, p, rand)]
			for _, point in option.points do
				addPoint(steps, point, p, rand)
			end
		elseif entry.doors then
			table.insert(steps, { kind = "doors", x = 0, z = entry.doors.z, spread = 0, xs = entry.doors.xs })
		elseif entry.pads then
			table.insert(steps, { kind = "pads", x = 0, z = entry.pads.z, spread = 0, xs = entry.pads.xs })
		else
			addPoint(steps, entry, p, rand)
		end
	end
	return steps
end

-- After a respawn: the first step still ahead of local z.
function BotLogic.resumeIndex(steps: { Step }, z: number): number
	for i, step in steps do
		if step.z > z + 1 then
			return i
		end
	end
	return #steps + 1
end

--------------------------------------------------------------------------
-- Doors
--------------------------------------------------------------------------

-- Choose which door to try. `looksOpen[i]` is what the bot can see (a
-- burst door is gone); `tried[i]` are doors it already bumped into.
-- Sharp bots spot open doors; others pick near their lane.
function BotLogic.chooseDoor(xs: { number }, looksOpen: { boolean }, tried: { boolean }, myX: number, p: Profile, rand: Rand): number
	if rand() < 0.35 + p.skill * 0.6 then
		local nearest, nearestDist = nil, math.huge
		for i, x in xs do
			if looksOpen[i] and math.abs(x - myX) < nearestDist then
				nearest, nearestDist = i, math.abs(x - myX)
			end
		end
		if nearest then
			return nearest
		end
	end
	-- Untried doors, nearer ones more likely.
	local weights, total = {}, 0
	for i, x in xs do
		local w = if tried[i] then 0 else 1 / (1 + math.abs(x - myX) / 6)
		weights[i] = w
		total += w
	end
	if total <= 0 then
		return math.floor(rand() * #xs) + 1
	end
	local roll = rand() * total
	for i, w in weights do
		roll -= w
		if roll <= 0 then
			return i
		end
	end
	return #xs
end

--------------------------------------------------------------------------
-- Waiting at gaps (wind, moving landings)
--------------------------------------------------------------------------

-- At the edge of a gap, does the bot wait (true) or jump now (false)?
-- It waits only for things a player would notice too: wind blowing in its
-- face (headwind, studs/s) or nothing to land on yet (a ship or platform
-- that hasn't come round). Rolled again every half second while it
-- waits, so even patient bots sometimes lose patience and jump anyway.
function BotLogic.waitsAtGap(headwind: number, landingSeen: boolean, p: Profile, rand: Rand): boolean
	if headwind < 6 and landingSeen then
		return false -- nothing to wait for
	end
	return rand() < 0.3 + p.skill * 0.6
end

--------------------------------------------------------------------------
-- Stepping pads (False Footing)
--------------------------------------------------------------------------

-- Choose which pad in a row to hop to. `gone[i]` = the bot can see the pad
-- has dropped away; `stepped[i]` = it can see someone's glowing footprint
-- on it (so it held). Both are things a player can see too. Sharp bots
-- follow footprints; the rest pick a pad near their line, with a lean
-- toward pads straight ahead. Returns nil if every pad is gone.
function BotLogic.choosePad(xs: { number }, gone: { boolean }, stepped: { boolean }, myX: number, p: Profile, rand: Rand): number?
	if rand() < 0.25 + p.skill * 0.65 then
		local nearest, nearestDist = nil, math.huge
		for i, x in xs do
			if stepped[i] and not gone[i] and math.abs(x - myX) < nearestDist then
				nearest, nearestDist = i, math.abs(x - myX)
			end
		end
		-- Footprints too far to the side aren't worth a risky long hop.
		if nearest and nearestDist <= 12 then
			return nearest
		end
	end
	local weights, total = {}, 0
	for i, x in xs do
		local w = if gone[i] then 0 else 1 / (1 + (math.abs(x - myX) / 5) ^ 2)
		weights[i] = w
		total += w
	end
	if total <= 0 then
		return nil
	end
	local roll = rand() * total
	for i, w in weights do
		roll -= w
		if roll <= 0 and w > 0 then
			return i
		end
	end
	for i = #xs, 1, -1 do
		if weights[i] > 0 then
			return i
		end
	end
	return nil
end

--------------------------------------------------------------------------
-- Survival wandering
--------------------------------------------------------------------------

-- A point to move to inside a circle (radius) around (cx, cz), kept away
-- from the edge by `margin`. Cautious bots stay nearer the middle.
function BotLogic.wanderPoint(cx: number, cz: number, radius: number, margin: number, p: Profile, rand: Rand): (number, number)
	local usable = math.max(radius - margin, 1)
	local reach = usable * (0.45 + 0.55 * (1 - p.risk * 0.5))
	local r = math.sqrt(rand()) * reach
	local a = rand() * math.pi * 2
	return cx + math.cos(a) * r, cz + math.sin(a) * r
end

--------------------------------------------------------------------------
-- Stuck detection
--------------------------------------------------------------------------
export type Progress = { lastValue: number, lastTime: number }

function BotLogic.newProgress(value: number, now: number): Progress
	return { lastValue = value, lastTime = now }
end

-- Feed the bot's forward progress (e.g. local z). Returns how long it has
-- gone without gaining `minGain` studs.
function BotLogic.stuckFor(progress: Progress, value: number, now: number, minGain: number): number
	if value > progress.lastValue + minGain then
		progress.lastValue = value
		progress.lastTime = now
		return 0
	end
	return now - progress.lastTime
end

return BotLogic
