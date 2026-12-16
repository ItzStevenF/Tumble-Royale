local VolcanoLogic = require("../src/shared/VolcanoLogic")

local FLOW = { delay = 10, startZ = -20, v0 = 3, v1 = 7, ramp = 50, maxZ = 200 }

return function(T)
	T.test("lava waits, then creeps forward faster and faster", function()
		T.eq(VolcanoLogic.front(0, FLOW), -20)
		T.eq(VolcanoLogic.front(10, FLOW), -20)
		-- 10 s in: 3*10 + 4*100/100 = 34 studs.
		T.near(VolcanoLogic.front(20, FLOW), 14, 1e-6)
		local a = VolcanoLogic.front(30, FLOW) - VolcanoLogic.front(29, FLOW)
		local b = VolcanoLogic.front(50, FLOW) - VolcanoLogic.front(49, FLOW)
		T.expect(b > a, "lava should speed up")
	end)

	T.test("lava keeps a steady top speed after the ramp and stops at maxZ", function()
		local long = table.clone(FLOW)
		long.maxZ = 1000
		local a = VolcanoLogic.front(65, long) - VolcanoLogic.front(64, long)
		T.near(a, 7, 1e-6)
		-- Continuous at the end of the ramp.
		T.near(VolcanoLogic.front(60, long), VolcanoLogic.front(60.0001, long), 1e-3)
		T.eq(VolcanoLogic.front(500, FLOW), 200)
	end)

	T.test("geyser: idle, then warns, then erupts, every cycle", function()
		-- period 5, warn 1.2, burst 1.2: idle 0..2.6, warn 2.6..3.8, erupt 3.8..5
		T.eq(VolcanoLogic.geyser(1, 5, 0, 1.2, 1.2), "idle")
		T.eq(VolcanoLogic.geyser(3, 5, 0, 1.2, 1.2), "warn")
		T.eq(VolcanoLogic.geyser(4.5, 5, 0, 1.2, 1.2), "erupt")
		T.eq(VolcanoLogic.geyser(6, 5, 0, 1.2, 1.2), "idle")
		-- Phase shifts the cycle: half a cycle later it's erupting at t = 2.
		T.eq(VolcanoLogic.geyser(2, 5, 0.5, 1.2, 1.2), "erupt")
	end)

	T.test("geyser always warns before it erupts", function()
		local last = "idle"
		for i = 0, 400 do
			local state = VolcanoLogic.geyser(i * 0.05, 4, 0.3, 1, 1)
			if state == "erupt" and last ~= "erupt" then
				T.eq(last, "warn", "erupted without warning")
			end
			last = state
		end
	end)
end
