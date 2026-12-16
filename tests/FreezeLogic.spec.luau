--[[ Tests for src/shared/FreezeLogic ]]

local FreezeLogic = require("../src/shared/FreezeLogic")

return function(T)
	T.test("a few frosters, always at least one runner", function()
		T.eq(FreezeLogic.frosterCount(24, 0.2), 5)
		T.eq(FreezeLogic.frosterCount(10, 0.2), 2)
		T.eq(FreezeLogic.frosterCount(3, 0.2), 1)
		T.eq(FreezeLogic.frosterCount(2, 0.2), 1)
		T.eq(FreezeLogic.frosterCount(2, 0.9), 1) -- never every player
		T.eq(FreezeLogic.frosterCount(1, 0.2), 0) -- solo test: no frosters
	end)

	T.test("thawing grows with help and drains without it", function()
		local p, done = FreezeLogic.thaw(0, 1, true, 2)
		T.near(p, 0.5, 1e-6)
		T.expect(not done, "not yet")
		p, done = FreezeLogic.thaw(p, 1, true, 2)
		T.near(p, 1, 1e-6)
		T.expect(done, "thawed")
		p = FreezeLogic.thaw(0.5, 0.5, false, 2)
		T.near(p, 0, 1e-6) -- drains twice as fast
		p = FreezeLogic.thaw(0, 5, false, 2)
		T.eq(p, 0) -- never below zero
	end)

	T.test("all frozen only counts when there were runners", function()
		T.expect(FreezeLogic.allFrozen({ a = "froster", b = "frozen", c = "frozen" }), "all frozen")
		T.expect(not FreezeLogic.allFrozen({ a = "froster", b = "frozen", c = "runner" }), "one free")
		T.expect(not FreezeLogic.allFrozen({ a = "froster" }), "no runners at all")
	end)

	T.test("time up: free runners qualify, frosters and frozen are out", function()
		local order = { "f", "r1", "r2", "r3" }
		local q, e = FreezeLogic.outcome(order, { f = "froster", r1 = "runner", r2 = "frozen", r3 = "runner" })
		T.eq(table.concat(q, ","), "r1,r3")
		T.eq(table.concat(e, ","), "f,r2")
	end)

	T.test("everyone frozen: the frosters qualify", function()
		local order = { "f1", "r1", "f2", "r2" }
		local q, e = FreezeLogic.outcome(order, { f1 = "froster", r1 = "frozen", f2 = "froster", r2 = "frozen" })
		T.eq(table.concat(q, ","), "f1,f2")
		T.eq(table.concat(e, ","), "r1,r2")
	end)

	T.test("players who left are skipped; frosters win if no runners stayed", function()
		local q, e = FreezeLogic.outcome({ "f", "gone" }, { f = "froster" })
		T.eq(table.concat(q, ","), "f")
		T.eq(#e, 0)
	end)

	T.test("solo runner qualifies at time up", function()
		local q = FreezeLogic.outcome({ "me" }, { me = "runner" })
		T.eq(table.concat(q, ","), "me")
	end)

	T.test("texts", function()
		T.eq(FreezeLogic.counterText(7, 3), "FREE 7  ·  FROZEN 3")
		T.expect(string.find(FreezeLogic.hintText("froster"), "FROSTER") ~= nil, "froster hint")
		T.expect(string.find(FreezeLogic.hintText("frozen", 0.42), "42%%") ~= nil, "thaw percent")
		T.expect(string.find(FreezeLogic.hintText("runner"), "thaw") ~= nil, "runner hint")
	end)
end
