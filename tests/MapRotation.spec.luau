--[[ Tests for src/shared/MapRotation ]]

local MapRotation = require("../src/shared/MapRotation")

local MAPS = {
	{ id = "A", rounds = true },
	{ id = "B", rounds = true, minPlayers = 6 },
	{ id = "C", rounds = true, final = true },
	{ id = "D", final = true, maxPlayers = 5 },
	{ id = "E", rounds = true, enabled = false },
}

local function ids(list): string
	local out = {}
	for _, m in list do
		table.insert(out, m.id)
	end
	table.sort(out)
	return table.concat(out, ",")
end

-- Deterministic "random" that cycles through fixed values.
local function sequence(values)
	local i = 0
	return function()
		i = i % #values + 1
		return values[i]
	end
end

return function(T)
	T.test("filters by round type, player count and enabled", function()
		T.eq(ids(MapRotation.candidates(MAPS, { playerCount = 10, isFinal = false })), "A,B,C")
		T.eq(ids(MapRotation.candidates(MAPS, { playerCount = 4, isFinal = false })), "A,C")
		T.eq(ids(MapRotation.candidates(MAPS, { playerCount = 4, isFinal = true })), "C,D")
		T.eq(ids(MapRotation.candidates(MAPS, { playerCount = 8, isFinal = true })), "C")
	end)

	T.test("falls back to any fitting map when none match the round type", function()
		local maps = { { id = "OnlyRounds", rounds = true } }
		T.eq(ids(MapRotation.candidates(maps, { playerCount = 3, isFinal = true })), "OnlyRounds")
	end)

	T.test("avoids recent maps while alternatives exist", function()
		local recent = { "A", "B" }
		for _ = 1, 20 do
			local m = MapRotation.pick(MAPS, { playerCount = 10, isFinal = false, recent = recent }, math.random)
			T.eq(m and m.id, "C")
		end
	end)

	T.test("prefers a different mode than last round", function()
		local maps = {
			{ id = "R1", rounds = true, mode = "Race" },
			{ id = "R2", rounds = true, mode = "Race" },
			{ id = "S1", rounds = true, mode = "Survival" },
		}
		for _ = 1, 20 do
			local m = MapRotation.pick(maps, { playerCount = 8, isFinal = false, lastMode = "Race" }, math.random)
			T.eq(m and m.id, "S1")
		end
	end)

	T.test("falls back to the same mode when it is the only one", function()
		local maps = { { id = "R1", rounds = true, mode = "Race" } }
		local m = MapRotation.pick(maps, { playerCount = 8, isFinal = false, lastMode = "Race" }, math.random)
		T.eq(m and m.id, "R1")
	end)

	T.test("fresh maps beat mode variety", function()
		local maps = {
			{ id = "R1", rounds = true, mode = "Race" },
			{ id = "S1", rounds = true, mode = "Survival" },
		}
		local m = MapRotation.pick(maps, { playerCount = 8, isFinal = false, recent = { "S1" }, lastMode = "Race" }, math.random)
		T.eq(m and m.id, "R1")
	end)

	T.test("uses recent maps when nothing else fits", function()
		local m = MapRotation.pick(MAPS, { playerCount = 8, isFinal = true, recent = { "C" } }, math.random)
		T.eq(m and m.id, "C")
	end)

	T.test("weights change how often a map comes up", function()
		local maps = { { id = "Heavy", rounds = true, weight = 3 }, { id = "Light", rounds = true, weight = 1 } }
		local random = sequence({ 0.1, 0.5, 0.7, 0.8 })
		local got = {}
		for _ = 1, 4 do
			local m = MapRotation.pick(maps, { playerCount = 5, isFinal = false }, random)
			table.insert(got, m and m.id or "nil")
		end
		-- total weight 4: rolls 0.4, 2.0, 2.8 land on Heavy; 3.2 lands on Light
		T.eq(table.concat(got, ","), "Heavy,Heavy,Heavy,Light")
	end)

	T.test("returns nil when no map fits", function()
		T.eq(MapRotation.pick({}, { playerCount = 3, isFinal = false }, math.random), nil)
	end)

	T.test("remember keeps a bounded history", function()
		local recent = {}
		for _, id in { "A", "B", "C", "D" } do
			MapRotation.remember(recent, id, 3)
		end
		T.eq(table.concat(recent, ","), "B,C,D")
	end)
end
