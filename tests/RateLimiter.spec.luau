--[[ Tests for src/shared/RateLimiter ]]

local RateLimiter = require("../src/shared/RateLimiter")

return function(T)
	T.test("allows a burst then blocks", function()
		local l = RateLimiter.new(1, 3)
		T.eq(RateLimiter.allow(l, "a", 0), true)
		T.eq(RateLimiter.allow(l, "a", 0), true)
		T.eq(RateLimiter.allow(l, "a", 0), true)
		T.eq(RateLimiter.allow(l, "a", 0), false)
	end)

	T.test("refills over time, never above the burst", function()
		local l = RateLimiter.new(2, 2)
		RateLimiter.allow(l, "a", 0)
		RateLimiter.allow(l, "a", 0)
		T.eq(RateLimiter.allow(l, "a", 0.2), false)
		T.eq(RateLimiter.allow(l, "a", 0.5), true) -- 0.5 s * 2/s = 1 token
		T.eq(RateLimiter.allow(l, "a", 100), true)
		T.eq(RateLimiter.allow(l, "a", 100), true)
		T.eq(RateLimiter.allow(l, "a", 100), false)
	end)

	T.test("keys are separate and can be forgotten", function()
		local l = RateLimiter.new(1, 1)
		T.eq(RateLimiter.allow(l, "a", 0), true)
		T.eq(RateLimiter.allow(l, "b", 0), true)
		T.eq(RateLimiter.allow(l, "a", 0), false)
		RateLimiter.forget(l, "a")
		T.eq(RateLimiter.allow(l, "a", 0), true)
	end)
end
