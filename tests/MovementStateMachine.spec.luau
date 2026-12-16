--[[ Tests for src/shared/MovementStateMachine ]]

local Config = require("../src/shared/Config")
local Machine = require("../src/shared/MovementStateMachine")

return function(T)
	local M = Config.Movement

	local function fresh()
		local changes = {}
		local m = Machine.new(M, 0)
		m.onChange = function(new, old)
			table.insert(changes, old .. ">" .. new)
		end
		return m, changes
	end

	T.test("starts Normal with control", function()
		local m = fresh()
		T.eq(m.state, "Normal")
		T.expect(m:hasControl())
	end)

	T.test("dive from ground, lands into slide, recovers to Normal", function()
		local m, changes = fresh()
		T.expect(m:tryDive(1, true), "dive accepted")
		T.eq(m.state, "Diving")
		-- Still on the ground on the launch frame: must not count as landed.
		m:update(1.02, true)
		T.eq(m.state, "Diving", "no instant landing")
		m:update(1.3, false)
		m:update(1.6, true)
		T.eq(m.state, "Sliding")
		m:update(1.6 + M.Dive.SlideTime + 0.01, true)
		T.eq(m.state, "Recovering")
		m:update(1.6 + M.Dive.SlideTime + M.Recover.Time + 0.02, true)
		T.eq(m.state, "Normal")
		T.eq(table.concat(changes, ","), "Normal>Diving,Diving>Sliding,Sliding>Recovering,Recovering>Normal")
	end)

	T.test("dive cooldown after recovering", function()
		local m = fresh()
		m:tryDive(0, true)
		m:update(0.5, true) -- slide
		m:update(1.0, true) -- recovering
		m:update(1.5, true) -- normal
		T.eq(m.state, "Normal")
		T.expect(not m:tryDive(1.5 + M.Dive.Cooldown * 0.5, true), "blocked during cooldown")
		T.expect(m:tryDive(1.5 + M.Dive.Cooldown + 0.01, true), "allowed after cooldown")
	end)

	T.test("only one dive per airtime", function()
		local m = fresh()
		T.expect(m:canDive(0, false), "air dive allowed")
		m.airDiveUsed = true
		T.expect(not m:canDive(0, false), "second air dive blocked")
		m:update(0.1, true) -- touched ground in Normal
		T.expect(m:canDive(0.1, false), "reset after landing")
	end)

	T.test("cannot dive while knocked over", function()
		local m = fresh()
		m:knockOver(0, 1)
		T.expect(not m:canDive(0.1, true))
		T.expect(not m:hasControl())
		T.expect(m:isKnockedOver())
	end)

	T.test("stumble clamps time and waits for ground", function()
		local m = fresh()
		m:knockOver(0, 99)
		T.near(m.stumbleEndsAt, M.Stumble.MaxTime, 1e-9, "clamped to MaxTime")
		m:update(M.Stumble.MaxTime + 0.01, false)
		T.eq(m.state, "Stumbling", "still airborne")
		m:update(M.Stumble.MaxTime + 0.2, true)
		T.eq(m.state, "Recovering")
	end)

	T.test("stumble in air forever has a safety exit", function()
		local m = fresh()
		m:knockOver(0, M.Stumble.MinTime)
		m:update(M.Stumble.MinTime + 2.1, false)
		T.eq(m.state, "Recovering")
	end)

	T.test("mashing jump shortens stun but not below MinTime", function()
		local m = fresh()
		m:knockOver(0, M.Stumble.MaxTime)
		for _ = 1, 50 do
			m:mashJump(0.1)
		end
		T.near(m.stumbleEndsAt, M.Stumble.MinTime, 1e-9)
	end)

	T.test("grace period after getting up blocks chain stuns", function()
		local m = fresh()
		m:knockOver(0, M.Stumble.MinTime)
		m:update(M.Stumble.MinTime, true) -- recovering
		local upAt = M.Stumble.MinTime + M.Recover.Time + 0.01
		m:update(upAt, true)
		T.eq(m.state, "Normal")
		T.expect(not m:knockOver(upAt + 0.1, 1), "ignored in grace")
		T.expect(m:knockOver(upAt + M.Stumble.GraceTime + 0.01, 1), "accepted after grace")
	end)

	T.test("second hit while down extends, never shortens", function()
		local m = fresh()
		m:knockOver(0, 1.2)
		m:knockOver(0.1, 0.5)
		T.near(m.stumbleEndsAt, 1.2)
		m:knockOver(0.5, 1.2)
		T.near(m.stumbleEndsAt, 1.7)
	end)

	T.test("knocked out of a dive", function()
		local m = fresh()
		m:tryDive(0, true)
		T.expect(m:knockOver(0.2, 0.6))
		T.eq(m.state, "Stumbling")
	end)

	T.test("hard landing staggers then returns to Normal", function()
		local m = fresh()
		T.expect(m:hardLanding(0))
		T.eq(m.state, "Staggered")
		T.expect(m:hasControl(), "staggered keeps control")
		m:update(M.HardLanding.Time + 0.01, true)
		T.eq(m.state, "Normal")
	end)

	T.test("reset returns to Normal from anywhere", function()
		local m = fresh()
		m:knockOver(0, 1)
		m:reset(0.2)
		T.eq(m.state, "Normal")
		T.expect(m:canDive(0.2, true))
	end)
end
