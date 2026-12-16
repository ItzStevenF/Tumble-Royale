--[[
	VolcanoLogic (shared, pure)
	===========================
	Timing for Volcano Run. No Instances here; unit-tested in
	tests/VolcanoLogic.spec.luau.

	front(t, cfg) -> z
	    Where the lava flow's front edge is `t` seconds after GO. It waits
	    `delay` s at `startZ`, then moves forward, speeding up from `v0` to
	    `v1` studs/s over `ramp` s, and stops at `maxZ`.
	geyser(t, period, phase, warn, burst) -> "idle" | "warn" | "erupt"
	    One vent's state. Each cycle of `period` s ends with `warn` s of
	    glowing, then `burst` s of eruption. `phase` (0..1) shifts the cycle.
]]

local VolcanoLogic = {}

export type FlowConfig = {
	delay: number,
	startZ: number,
	v0: number,
	v1: number,
	ramp: number,
	maxZ: number,
}

function VolcanoLogic.front(t: number, cfg: FlowConfig): number
	local moving = t - cfg.delay
	if moving <= 0 then
		return cfg.startZ
	end
	-- Speed rises linearly from v0 to v1 over `ramp` s, then stays at v1.
	local distance
	if cfg.ramp <= 0 then
		distance = cfg.v1 * moving
	elseif moving <= cfg.ramp then
		distance = cfg.v0 * moving + (cfg.v1 - cfg.v0) * moving * moving / (2 * cfg.ramp)
	else
		distance = (cfg.v0 + cfg.v1) / 2 * cfg.ramp + cfg.v1 * (moving - cfg.ramp)
	end
	return math.min(cfg.startZ + distance, cfg.maxZ)
end

function VolcanoLogic.geyser(t: number, period: number, phase: number, warn: number, burst: number): string
	local u = (t / period + phase) % 1 * period
	if u >= period - burst then
		return "erupt"
	elseif u >= period - burst - warn then
		return "warn"
	end
	return "idle"
end

return VolcanoLogic
