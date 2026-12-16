--[[ Tests for src/shared/MathUtil and src/shared/Spring ]]

local MathUtil = require("../src/shared/MathUtil")
local Spring = require("../src/shared/Spring")

return function(T)
	T.test("expAlpha is frame-rate independent", function()
		local a1 = MathUtil.expAlpha(5, 1 / 30)
		local a2 = MathUtil.expAlpha(5, 1 / 60)
		-- two 60fps steps == one 30fps step
		T.near(1 - (1 - a2) ^ 2, a1, 1e-9)
	end)

	T.test("approach never overshoots", function()
		T.eq(MathUtil.approach(0, 10, 3), 3)
		T.eq(MathUtil.approach(9, 10, 3), 10)
		T.eq(MathUtil.approach(10, 0, 4), 6)
	end)

	T.test("flatUnit uses fallback for vertical vectors", function()
		local fb = Vector3.new(0, 0, 1)
		local r = MathUtil.flatUnit(Vector3.new(0, 5, 0), fb)
		T.eq(r, fb)
		local u = MathUtil.flatUnit(Vector3.new(3, 9, 4), fb)
		T.near(u.Magnitude, 1, 1e-6)
		T.near(u.Y, 0)
	end)

	T.test("clampMagnitude", function()
		local v = MathUtil.clampMagnitude(Vector3.new(30, 40, 0), 10)
		T.near(v.Magnitude, 10, 1e-4)
		local w = MathUtil.clampMagnitude(Vector3.new(1, 0, 0), 10)
		T.near(w.X, 1)
	end)

	T.test("stunTimeFor maps linearly between min and max", function()
		T.near(MathUtil.stunTimeFor(28, 28, 120, 0.45, 1.4), 0.45)
		T.near(MathUtil.stunTimeFor(120, 28, 120, 0.45, 1.4), 1.4)
		T.near(MathUtil.stunTimeFor(500, 28, 120, 0.45, 1.4), 1.4)
		T.near(MathUtil.stunTimeFor(74, 28, 120, 0.45, 1.4), 0.925)
	end)

	T.test("spring settles on target without overshoot", function()
		local s = Spring.new(70, 10)
		s.target = 80
		local maxSeen = 0
		for _ = 1, 120 do
			s:step(1 / 60)
			maxSeen = math.max(maxSeen, s.value)
		end
		T.near(s.value, 80, 0.01)
		T.expect(maxSeen <= 80.0001, "critically damped: no overshoot")
	end)
end
