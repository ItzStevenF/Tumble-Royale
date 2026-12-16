--[[
	StatueLogic
	===========
	Rules for the "freeze when it looks" race (Midnight Museum). A watcher
	at the far end cycles through three lights:

	  go    green: it's looking away, run
	  warn  amber: it's about to turn round (always WARN seconds)
	  stop  red: it's watching. Anyone still moving faster than MOVE_LIMIT
	        once GRACE seconds of red have passed is caught and sent back
	        to their last checkpoint.

	Pure functions, no Roblox APIs, so they're unit-tested
	(tests/StatueLogic.spec.luau). The map runs the cycle; bots read the
	same light a player sees (BotBrain._obeyLight).
]]

local StatueLogic = {}

StatueLogic.MOVE_LIMIT = 4 -- studs per second; walking is about 23
StatueLogic.GRACE = 0.35 -- seconds of red before anyone can be caught
StatueLogic.WARN = 0.9 -- seconds of amber before red
StatueLogic.IMMUNE = 2 -- seconds after being caught before you can be caught again

export type Phase = "go" | "warn" | "stop"
type Rand = () -> number

-- How long the first green lasts after GO (a fair head start).
function StatueLogic.firstGo(rand: Rand): number
	return 3.5 + rand() * 2
end

-- The phase after `phase`, and how long it lasts.
function StatueLogic.nextPhase(phase: Phase, rand: Rand): (Phase, number)
	if phase == "go" then
		return "warn", StatueLogic.WARN
	elseif phase == "warn" then
		return "stop", 2 + rand() * 1.5
	end
	-- Back to green: sometimes short, so you can't just count.
	return "go", 1.5 + rand() * 3.5
end

-- Is someone moving at `speed` (horizontal, studs/s) caught, `sinceStop`
-- seconds into a red light?
function StatueLogic.isCaught(speed: number, sinceStop: number, immune: boolean?): boolean
	if immune then
		return false
	end
	return sinceStop >= StatueLogic.GRACE and speed > StatueLogic.MOVE_LIMIT
end

-- The bot side: when to stop and when to go again, from what it sees.
-- `delay` is the bot's reaction time to this change (nil = it missed it).
-- Returns how long after the change the bot reacts.
function StatueLogic.botReaction(phase: Phase, delay: number?): number
	if phase == "warn" then
		-- Missed the amber: it only stops once it sees red, a little late.
		return delay or (StatueLogic.WARN + 0.6)
	elseif phase == "stop" then
		return delay or 0.6
	end
	return delay or 0.5 -- back to green: a beat before running again
end

return StatueLogic
