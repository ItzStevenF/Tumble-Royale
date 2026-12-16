--[[ Tests for src/server/GameModes/Survival (pure logic, fake players) ]]

local Survival = require("../src/server/GameModes/Survival")

local function fakePlayers(n: number)
	local list = {}
	for i = 1, n do
		list[i] = { UserId = i, DisplayName = "P" .. i }
	end
	return list
end

local function makeCtx(players, target: number)
	local log = { qualified = {}, eliminated = {}, lobby = {}, counter = "" }
	local ctx = {
		contestants = players,
		qualifyTarget = target,
		isFinal = target == 1,
		qualify = function(p)
			table.insert(log.qualified, p)
			return #log.qualified
		end,
		eliminate = function(p)
			table.insert(log.eliminated, p)
		end,
		sendToLobby = function(p)
			table.insert(log.lobby, p)
		end,
		setCounter = function(text)
			log.counter = text
		end,
	}
	return ctx, log
end

return function(T)
	T.test("falls knock players out until the target is left", function()
		local players = fakePlayers(5)
		local ctx, log = makeCtx(players, 3)
		local mode = Survival.new(ctx)
		mode:start()
		T.eq(log.counter, "ALIVE 5 / 3")
		T.eq(mode:onFall(players[1], "Hazard"), true)
		T.eq(mode:isOver(), false)
		T.eq(mode:onFall(players[2], "Void"), true)
		T.eq(log.counter, "ALIVE 3 / 3")
		T.eq(mode:isOver(), true)
		local qualified, eliminated = mode:getResults()
		T.eq(#qualified, 3)
		T.eq(#eliminated, 2)
		T.eq(#log.lobby, 2)
	end)

	T.test("never knocks out below the target", function()
		local players = fakePlayers(3)
		local ctx, log = makeCtx(players, 2)
		local mode = Survival.new(ctx)
		mode:onFall(players[1], "Hazard")
		-- Round is ending; a second fall in the same frame is respawned instead.
		T.eq(mode:onFall(players[2], "Hazard"), false)
		T.eq(#log.eliminated, 1)
		T.eq(mode:isOver(), true)
	end)

	T.test("time up qualifies everyone still standing", function()
		local players = fakePlayers(6)
		local ctx = makeCtx(players, 2)
		local mode = Survival.new(ctx)
		mode:onFall(players[4], "Hazard")
		mode:timeUp()
		local qualified, eliminated = mode:getResults()
		T.eq(#qualified, 5)
		T.eq(#eliminated, 1)
	end)

	T.test("a falling player only counts once", function()
		local players = fakePlayers(4)
		local ctx, log = makeCtx(players, 1)
		local mode = Survival.new(ctx)
		mode:onFall(players[1], "Hazard")
		mode:onFall(players[1], "Void")
		T.eq(#log.eliminated, 1)
	end)

	T.test("leavers are not counted as alive", function()
		local players = fakePlayers(3)
		local ctx = makeCtx(players, 1)
		local mode = Survival.new(ctx)
		mode:onPlayerRemoved(players[1])
		mode:onFall(players[2], "Hazard")
		T.eq(mode:isOver(), true)
		local qualified = mode:getResults()
		T.eq(#qualified, 1)
		T.eq(qualified[1].UserId, 3)
	end)

	T.test("solo rounds end only when you fall or time runs out", function()
		local players = fakePlayers(1)
		local ctx, log = makeCtx(players, 1)
		local mode = Survival.new(ctx)
		T.eq(mode:isOver(), false)
		mode:onFall(players[1], "Hazard")
		T.eq(mode:isOver(), true)
		T.eq(#log.eliminated, 1)
		local qualified = mode:getResults()
		T.eq(#qualified, 0)
	end)
end
