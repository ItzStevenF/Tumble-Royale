--!strict
--[[
	FreezeLogic
	===========
	Pure rules for Freeze Tag mode (GameModes/Freeze.luau). No Roblox
	services, so the unit tests can run them outside Studio
	(tests/FreezeLogic.spec.luau).

	How a round works: a few contestants are Frosters (they glow icy
	blue); everyone else is a Runner. A Froster who touches a Runner
	freezes them in a block of ice. A Runner who stands next to a frozen
	Runner for a moment thaws them out. If the Frosters freeze every
	Runner, the Frosters qualify and the Runners are out. If the timer runs
	out first, every Runner still free qualifies and the Frosters and the
	frozen Runners are out.

	frosterCount(players, share) -> number
	    How many Frosters: about `share` of the players, at least 1, and
	    always at least one Runner. A solo round has no Frosters.
	thaw(progress, dt, helped, thawTime) -> (number, boolean)
	    A frozen Runner's thaw progress (0..1) after `dt` seconds: it grows
	    while a free Runner stands close (`helped`) and drains back twice
	    as fast when nobody does. The boolean is true when it reaches 1.
	outcome(order, roles) -> (qualified, eliminated)
	    Who goes through when the round ends. `order` lists everyone in a
	    stable order; `roles` maps each to "froster", "runner" or "frozen".
	allFrozen(roles) -> boolean
	    True when there were Runners and none of them is still free.
	counterText(free, frozen) -> string
	hintText(role, thawShare) -> string
]]

local FreezeLogic = {}

function FreezeLogic.frosterCount(players: number, share: number): number
	if players <= 1 then
		return 0
	end
	return math.clamp(math.ceil(players * share), 1, players - 1)
end

function FreezeLogic.thaw(progress: number, dt: number, helped: boolean, thawTime: number): (number, boolean)
	local rate = 1 / math.max(thawTime, 0.01)
	if helped then
		progress += dt * rate
	else
		progress -= dt * rate * 2
	end
	progress = math.clamp(progress, 0, 1)
	return progress, progress >= 1
end

function FreezeLogic.allFrozen(roles: { [any]: string }): boolean
	local runners, free = 0, 0
	for _, role in roles do
		if role == "runner" then
			runners += 1
			free += 1
		elseif role == "frozen" then
			runners += 1
		end
	end
	return runners > 0 and free == 0
end

function FreezeLogic.outcome(order: { any }, roles: { [any]: string }): ({ any }, { any })
	local qualified, eliminated = {}, {}
	local frostersWin = FreezeLogic.allFrozen(roles)
	-- If every Runner left the game, the Frosters win too.
	local anyRunner = false
	for _, key in order do
		local role = roles[key]
		if role == "runner" or role == "frozen" then
			anyRunner = true
		end
	end
	if not anyRunner then
		frostersWin = true
	end
	for _, key in order do
		local role = roles[key]
		if role == nil then
			continue
		end
		local through = if role == "froster" then frostersWin else role == "runner"
		table.insert(if through then qualified else eliminated, key)
	end
	return qualified, eliminated
end

function FreezeLogic.counterText(free: number, frozen: number): string
	return string.format("FREE %d  ·  FROZEN %d", free, frozen)
end

function FreezeLogic.hintText(role: string, thawShare: number?): string
	if role == "froster" then
		return "You're a FROSTER! Touch runners to freeze them. Freeze them all to qualify."
	elseif role == "frozen" then
		local share = thawShare or 0
		if share > 0 then
			return string.format("Frozen! A runner is thawing you out... %d%%", math.floor(share * 100))
		end
		return "Frozen! Wait for a runner to stand next to you and thaw you out."
	end
	return "Run from the icy-blue Frosters! Stand next to a frozen runner to thaw them."
end

return FreezeLogic
