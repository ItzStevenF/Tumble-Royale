--[[
	GameModes
	=========
	Each child module is one game mode (Race, Survival, ...). A map names
	its mode by module name; MatchService asks this registry for it.

	A mode module returns:
		{
			id = "Race",
			displayName = "Race",
			objective = "Reach the finish! Top {n} qualify.",  -- {n} = qualify target
			new = function(ctx: RoundContext) -> ModeInstance,
		}

	RoundContext (built by MatchService, see Services/MatchService.luau):
		map            LoadedMap from Match/MapLoader (model, origin, spawns)
		contestants    { Player } playing this round
		qualifyTarget  how many should qualify (1 in the final)
		isFinal        boolean
		qualify(p)     call when a player qualifies; returns their place
		eliminate(p)   call when a player is knocked out mid-round
		sendToLobby(p) move a player out of the arena now
		setCounter(s)  custom HUD counter text ("ALIVE 7"); "" = default
		now()          server time in seconds

	Maps can add their own behaviour on top of the mode: a map definition
	may have `start(loaded, ctx)` (called at GO) returning a table with
	optional `update(dt)` and `cleanup()`. Slime Escape uses it to raise
	the slime, Jump Frenzy to speed up its beams.

	ModeInstance methods (all required unless marked optional):
		start()                     -- round begins (after the countdown)
		update(dt)                  -- every Heartbeat while playing
		isOver(): boolean           -- true ends the round early
		onPlayerRemoved(p)          -- player left the game
		onFall(p, reason): boolean  -- true if the mode handled the fall
		getResults(): (qualified: {Player}, eliminated: {Player})
		cleanup()                   -- disconnect everything
		timeUp?()                   -- optional: the round timer ran out

	To add a mode: create GameModes/MyMode.luau. Nothing else changes.
]]

local GameModes = {}

function GameModes.get(id: string): { [string]: any }
	local module = script:FindFirstChild(id)
	assert(module and module:IsA("ModuleScript"), "Unknown game mode: " .. tostring(id))
	return require(module) :: any
end

return GameModes
