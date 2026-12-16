--[[ Tests for src/shared/MovementCheck ]]

local MovementCheck = require("../src/shared/MovementCheck")

local S = {
	SuspiciousSpeed = 75,
	SustainTime = 1,
	TeleportSpeed = 190,
	MinTeleportDistance = 20,
	GraceTime = 1.5,
	GraceRadius = 30,
	StrikeDecay = 10,
}

local function v(x: number, z: number)
	return Vector3.new(x, 0, z)
end

return function(T)
	T.test("normal running is ok and remembered", function()
		local st = MovementCheck.newState()
		T.eq((MovementCheck.step(st, v(0, 0), 0, S)), "ok")
		T.eq((MovementCheck.step(st, v(0, 8), 0.25, S)), "ok")
		T.eq(st.lastGood, v(0, 8))
		T.eq(st.strikes, 0)
	end)

	T.test("a big jump in one sample is a teleport and is not learnt", function()
		local st = MovementCheck.newState()
		MovementCheck.step(st, v(0, 0), 0, S)
		local verdict = MovementCheck.step(st, v(0, 200), 0.25, S)
		T.eq(verdict, "teleport")
		T.eq(st.lastGood, v(0, 0))
		T.eq(st.strikes, 1)
	end)

	T.test("a knockback burst is not a teleport", function()
		local st = MovementCheck.newState()
		MovementCheck.step(st, v(0, 0), 0, S)
		-- 70 studs/s for one sample = 17.5 studs: under MinTeleportDistance.
		T.eq((MovementCheck.step(st, v(17.5, 0), 0.25, S)), "ok")
	end)

	T.test("falling does not count", function()
		local st = MovementCheck.newState()
		MovementCheck.step(st, Vector3.new(0, 100, 0), 0, S)
		T.eq((MovementCheck.step(st, Vector3.new(0, 0, 0), 0.25, S)), "ok")
	end)

	T.test("server moves get a grace window", function()
		local st = MovementCheck.newState()
		MovementCheck.step(st, v(0, 0), 0, S)
		MovementCheck.expectMove(st, 0.2, S, v(500, 500))
		-- Not landed yet: still at the old spot.
		T.eq((MovementCheck.step(st, v(0, 1), 0.25, S)), "grace")
		-- Landed at the target.
		T.eq((MovementCheck.step(st, v(500, 501), 0.5, S)), "grace")
		T.eq(st.lastGood, v(500, 501))
		T.eq((MovementCheck.step(st, v(500, 505), 0.75, S)), "ok")
		T.eq(st.strikes, 0)
	end)

	T.test("the grace window can't be used to teleport elsewhere", function()
		local st = MovementCheck.newState()
		MovementCheck.step(st, v(0, 0), 0, S)
		MovementCheck.expectMove(st, 0.2, S, v(0, 100))
		T.eq((MovementCheck.step(st, v(0, 900), 0.25, S)), "teleport")
		T.eq(st.strikes, 1)
	end)

	T.test("sustained speeding is caught after SustainTime", function()
		local st = MovementCheck.newState()
		MovementCheck.step(st, v(0, 0), 0, S)
		local z, t, verdict = 0, 0, "ok"
		for _ = 1, 6 do
			z += 25 -- 100 studs/s
			t += 0.25
			verdict = MovementCheck.step(st, v(0, z), t, S)
			if verdict ~= "ok" then
				break
			end
		end
		T.eq(verdict, "speeding")
		T.eq(st.strikes, 1)
		T.eq(st.lastGood, v(0, 0)) -- pulled back to where it started speeding
	end)

	T.test("short speed spikes are forgiven", function()
		local st = MovementCheck.newState()
		MovementCheck.step(st, v(0, 0), 0, S)
		T.eq((MovementCheck.step(st, v(0, 22), 0.25, S)), "ok") -- 88/s
		T.eq((MovementCheck.step(st, v(0, 26), 0.5, S)), "ok")
		T.eq(st.overSince, nil)
		T.eq(st.strikes, 0)
	end)

	T.test("catching up after a lag stall is not a teleport", function()
		local st = MovementCheck.newState()
		MovementCheck.step(st, v(0, 0), 0, S)
		MovementCheck.step(st, v(0, 7), 0.25, S)
		-- Frozen for 2 seconds (no replication), then 60 studs further on.
		for i = 1, 8 do
			T.eq((MovementCheck.step(st, v(0, 7), 0.25 + i * 0.25, S)), "ok")
		end
		T.eq((MovementCheck.step(st, v(0, 67), 2.5, S)), "ok")
		T.eq(st.strikes, 0)
	end)

	T.test("strikes fade over time", function()
		local st = MovementCheck.newState()
		MovementCheck.step(st, v(0, 0), 0, S)
		MovementCheck.step(st, v(0, 300), 0.25, S)
		MovementCheck.step(st, v(0, 300), 0.5, S)
		T.eq(st.strikes, 2)
		MovementCheck.step(st, v(0, 1), 11, S)
		T.eq(st.strikes, 1)
		MovementCheck.step(st, v(0, 2), 21, S)
		T.eq(st.strikes, 0)
	end)
end
