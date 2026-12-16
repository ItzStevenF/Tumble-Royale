local BotLogic = require("../src/shared/BotLogic")

local function lcg(seed: number)
	local state = seed
	return function()
		state = (state * 1103515245 + 12345) % 2147483648
		return state / 2147483648
	end
end

return function(t)
	t.test("names are unique and non-empty", function()
		local names = BotLogic.names(30, lcg(7))
		t.eq(#names, 30)
		local seen = {}
		for _, n in names do
			t.expect(#n > 0, "empty name")
			t.expect(not seen[n], "duplicate " .. n)
			seen[n] = true
		end
	end)

	t.test("skills stay in range and vary", function()
		local rand = lcg(3)
		local low, high = 1, 0
		for _ = 1, 200 do
			local s = BotLogic.skillFor(rand)
			t.expect(s >= 0.05 and s <= 0.98, "skill out of range")
			low = math.min(low, s)
			high = math.max(high, s)
		end
		t.expect(high - low > 0.4, "skills too similar")
	end)

	t.test("better bots react faster and run faster", function()
		local good = BotLogic.profile(0.95, function()
			return 0.5
		end)
		local bad = BotLogic.profile(0.1, function()
			return 0.5
		end)
		t.expect(good.reaction < bad.reaction, "reaction")
		t.expect(good.speedFactor > bad.speedFactor, "speed")
		t.expect(good.mistakeChance < bad.mistakeChance, "mistakes")
	end)

	t.test("reactionDelay can miss for clumsy bots only sometimes", function()
		local p = BotLogic.profile(0.1, lcg(1))
		local rand = lcg(11)
		local missed, hit = 0, 0
		for _ = 1, 500 do
			if BotLogic.reactionDelay(p, rand) then
				hit += 1
			else
				missed += 1
			end
		end
		t.expect(missed > 0, "never missed")
		t.expect(hit > missed * 5, "missed too often")
	end)

	t.test("planRoute flattens branches and doors", function()
		local route = {
			{ x = 0, z = 10, spread = 10 },
			{ branch = { { risk = 0.1, points = { { x = -5, z = 20 } } }, { risk = 0.9, points = { { x = 5, z = 20 }, { x = 5, z = 30 } } } } },
			{ doors = { z = 40, xs = { -3, 3 } } },
			{ x = 0, z = 50 },
		}
		local p = BotLogic.profile(0.5, lcg(5))
		local steps = BotLogic.planRoute(route, p, lcg(9))
		t.expect(#steps == 4 or #steps == 5, "unexpected step count " .. #steps)
		t.eq(steps[1].kind, "point")
		t.expect(math.abs(steps[1].x) <= 5, "lane offset outside spread")
		t.eq(steps[#steps - 1].kind, "doors")
		t.eq(steps[#steps].z, 50)
	end)

	t.test("resumeIndex finds the next step ahead", function()
		local steps = {
			{ kind = "point", x = 0, z = 10, spread = 0 },
			{ kind = "point", x = 0, z = 30, spread = 0 },
			{ kind = "point", x = 0, z = 60, spread = 0 },
		}
		t.eq(BotLogic.resumeIndex(steps, 0), 1)
		t.eq(BotLogic.resumeIndex(steps, 35), 3)
		t.eq(BotLogic.resumeIndex(steps, 100), 4)
	end)

	t.test("chooseDoor prefers open doors and skips tried ones", function()
		local xs = { -10, 0, 10 }
		local sharp = BotLogic.profile(0.98, lcg(2))
		local pickedOpen = 0
		local rand = lcg(4)
		for _ = 1, 100 do
			if BotLogic.chooseDoor(xs, { false, false, true }, { false, false, false }, -10, sharp, rand) == 3 then
				pickedOpen += 1
			end
		end
		t.expect(pickedOpen > 80, "sharp bot ignored the open door")
		for _ = 1, 50 do
			local i = BotLogic.chooseDoor(xs, { false, false, false }, { true, true, false }, 0, sharp, rand)
			t.eq(i, 3)
		end
	end)

	t.test("wanderPoint stays inside the safe circle", function()
		local p = BotLogic.profile(0.5, lcg(8))
		local rand = lcg(13)
		for _ = 1, 200 do
			local x, z = BotLogic.wanderPoint(10, -5, 25, 6, p, rand)
			local d = math.sqrt((x - 10) ^ 2 + (z + 5) ^ 2)
			t.expect(d <= 19 + 1e-6, "too close to the edge: " .. d)
		end
	end)

	t.test("stuckFor grows until progress is made", function()
		local progress = BotLogic.newProgress(0, 0)
		t.eq(BotLogic.stuckFor(progress, 0.5, 1, 1), 1)
		t.eq(BotLogic.stuckFor(progress, 0.8, 2.5, 1), 2.5)
		t.eq(BotLogic.stuckFor(progress, 3, 3, 1), 0)
		t.eq(BotLogic.stuckFor(progress, 3.2, 4, 1), 1)
	end)

	t.test("choosePad follows footprints and skips gone pads", function()
		local xs = { -18, -9, 0, 9, 18 }
		local sharp = BotLogic.profile(0.98, lcg(2))
		local rand = lcg(11)
		local onPrint = 0
		for _ = 1, 100 do
			local pick = BotLogic.choosePad(xs, { false, false, false, false, false }, { false, false, false, true, false }, 0, sharp, rand)
			if pick == 4 then
				onPrint += 1
			end
		end
		t.expect(onPrint > 75, "sharp bot ignored the footprint")
		local weak = BotLogic.profile(0.05, lcg(3))
		for _ = 1, 100 do
			local pick = BotLogic.choosePad(xs, { true, true, false, true, true }, { false, false, false, false, false }, -18, weak, rand)
			t.eq(pick, 3)
		end
		t.eq(BotLogic.choosePad(xs, { true, true, true, true, true }, { false, false, false, false, false }, 0, weak, rand), nil)
	end)

	t.test("waitsAtGap: good bots wait for wind and landings more often", function()
		local rand = lcg(21)
		local sharp = BotLogic.profile(0.95, lcg(4))
		local weak = BotLogic.profile(0.05, lcg(5))
		local sharpWaits, weakWaits = 0, 0
		for _ = 1, 200 do
			if BotLogic.waitsAtGap(15, true, sharp, rand) then
				sharpWaits += 1
			end
			if BotLogic.waitsAtGap(0, false, weak, rand) then
				weakWaits += 1
			end
			t.expect(not BotLogic.waitsAtGap(3, true, sharp, rand), "stopped with nothing to wait for")
		end
		t.expect(sharpWaits > weakWaits + 60, "skill made no difference")
		t.expect(weakWaits > 20, "weak bots never wait")
	end)
end
