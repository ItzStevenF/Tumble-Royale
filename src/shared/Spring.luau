--!strict
--[[
	Spring
	======
	Critically damped scalar spring. Used for camera FOV and shake so values
	glide instead of snapping. Pure (unit tested).

		local s = Spring.new(70, 10)
		s.target = 80
		s:step(dt) -- s.value moves smoothly toward 80
]]

export type Spring = {
	value: number,
	velocity: number,
	target: number,
	speed: number,
	step: (self: Spring, dt: number) -> number,
}

local Spring = {}
Spring.__index = Spring

function Spring.new(initial: number, speed: number): Spring
	local self = setmetatable({
		value = initial,
		velocity = 0,
		target = initial,
		speed = speed,
	}, Spring)
	return (self :: any) :: Spring
end

-- Exact solution of a critically damped spring over dt.
function Spring.step(self: Spring, dt: number): number
	local w = self.speed
	local x0 = self.value - self.target
	local v0 = self.velocity
	local e = math.exp(-w * dt)
	local x = (x0 + (v0 + w * x0) * dt) * e
	local v = (v0 - w * (v0 + w * x0) * dt) * e
	self.value = self.target + x
	self.velocity = v
	return self.value
end

return Spring
