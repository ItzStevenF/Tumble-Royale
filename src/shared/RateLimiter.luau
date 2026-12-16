--!strict
--[[
	RateLimiter
	===========
	A token bucket per key (usually per Player). Each key may make `burst`
	requests at once, refilled at `rate` per second. Pure (time is passed
	in), so it is unit-tested under Lune (tests/RateLimiter.spec).

		local limiter = RateLimiter.new(1, 3) -- 1 a second, bursts of 3
		if not RateLimiter.allow(limiter, player, os.clock()) then return end

	Call RateLimiter.forget(limiter, player) when the player leaves.
]]

local RateLimiter = {}

export type Limiter = {
	rate: number,
	burst: number,
	buckets: { [any]: { tokens: number, at: number } },
}

function RateLimiter.new(rate: number, burst: number): Limiter
	assert(rate > 0 and burst >= 1, "RateLimiter needs rate > 0 and burst >= 1")
	return { rate = rate, burst = burst, buckets = {} }
end

-- True (and uses a token) if `key` may make a request now.
function RateLimiter.allow(limiter: Limiter, key: any, now: number): boolean
	local bucket = limiter.buckets[key]
	if not bucket then
		bucket = { tokens = limiter.burst, at = now }
		limiter.buckets[key] = bucket
	end
	local elapsed = math.max(now - bucket.at, 0)
	bucket.tokens = math.min(limiter.burst, bucket.tokens + elapsed * limiter.rate)
	bucket.at = now
	if bucket.tokens >= 1 then
		bucket.tokens -= 1
		return true
	end
	return false
end

function RateLimiter.forget(limiter: Limiter, key: any)
	limiter.buckets[key] = nil
end

return RateLimiter
