--[[
	MatchService
	============
	The server-authoritative match loop (Phase 2):

	  Lobby ──enough players──▶ Intermission countdown ──▶ match:
	    for each round in MatchRules.plan(#contestants):
	      pick map (MapRotation) ─▶ load (MapLoader) ─▶ put players on spawns
	      Intro (frozen) ─▶ Countdown (frozen) ─▶ Playing (mode decides)
	      ─▶ Results (qualified stay, eliminated go back to the lobby)
	  ─▶ Champion celebration ─▶ everyone back to the Lobby, repeat.

	Everything that matters (who qualified, who is out, who won) is decided
	here and in the game mode, never by a client. Clients only read the
	state published on ReplicatedStorage.MatchState (see Shared/MatchState)
	and the MatchEvent remote.

	Players who join mid-match wait in the lobby (status "Waiting") and play
	the next match. Players who leave are simply dropped; the round rules
	adapt (MatchRules.targetFor). In Studio a single player can play the
	whole loop (Config.Match.StudioMinPlayers).

	Phase 8: a contestant can be a Player or an AI bot (Match/Contestants).
	When the lobby countdown ends, BotService fills the empty spots
	(MatchmakingService says how many). Bots get the same rounds, rules,
	checkpoints and results as players, and are removed after the match.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local MapRotation = require(ReplicatedStorage.Shared.MapRotation)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local MatchState = require(ReplicatedStorage.Shared.MatchState)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Signal = require(ReplicatedStorage.Shared.Signal)

local Server = script.Parent.Parent
local GameModes = require(Server.GameModes)
local BotService = require(script.Parent.BotService)
local CelebrationService = require(script.Parent.CelebrationService)
local Contestants = require(Server.Match.Contestants)
local LobbyBuilder = require(script.Parent.LobbyBuilder)
local MapLoader = require(Server.Match.MapLoader)
local MapRegistry = require(Server.Match.MapRegistry)
local MatchmakingService = require(script.Parent.MatchmakingService)
local ReadyService = require(script.Parent.ReadyService)
local RespawnService = require(script.Parent.RespawnService)

local MatchService = {}

-- Fired after every round: { qualified, eliminated, mode, isFinal }.
MatchService.RoundEnded = Signal.new()
-- Fired when a match ends, before the celebration:
-- { contestants (who started), champion (Player?) }.
MatchService.MatchEnded = Signal.new()

local M = Config.Match
local Phase = MatchState.Phase
local Status = MatchState.Status
local Attr = MatchState.Attr

local folder: Folder
local matchEvent: RemoteEvent
local currentMode: any = nil
local recentMaps: { string } = {}
local lastMode: string? = nil -- mode of the previous round (for variety)
-- Players still in the current match (for final placings: the first one
-- knocked out of 24 places 24th).
local aliveInMatch = 0
local matchRunning = false

--------------------------------------------------------------------------
-- Small helpers
--------------------------------------------------------------------------
local function serverNow(): number
	return workspace:GetServerTimeNow()
end

local function setState(values: { [string]: any })
	for key, value in values do
		folder:SetAttribute(key, value)
	end
end

local function setPhase(phase: string, duration: number?, message: string?)
	setState({
		Phase = phase,
		PhaseEndsAt = if duration then serverNow() + duration else 0,
		Message = message or "",
	})
end

local function setStatus(player: Player, status: string)
	player:SetAttribute(Attr.Status, status)
end

-- Final placing in this match. Set BEFORE the status changes so the HUD
-- can show "14th of 24" the moment it sees ELIMINATED.
local function setPlace(player: Player, place: number)
	player:SetAttribute(Attr.MatchPlace, place)
end

-- Still in the server? (Works for players and bots.)
local function isInGame(player: Player): boolean
	return Contestants.isPresent(player)
end

local function stillHere(list: { Player }): { Player }
	local result = {}
	for _, player in list do
		if isInGame(player) then
			table.insert(result, player)
		end
	end
	return result
end

local function minPlayers(): number
	return MatchmakingService.minPlayers()
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- Hold a player still (intro / countdown). The client also reads the
-- Frozen attribute and stops running/jumping/diving.
local function freeze(player: Player, frozen: boolean)
	player:SetAttribute(Attr.Frozen, frozen)
	local root = rootOf(player)
	if root then
		root.Anchored = frozen
	end
end

local function sendToLobby(player: Player, spot: CFrame?)
	freeze(player, false)
	RespawnService.clearCheckpoint(player)
	RespawnService.teleport(player, spot or LobbyBuilder.randomSpot())
end

-- Wait until the phase ends, the player list empties or `stop()` says so.
local function waitFor(duration: number, stop: (() -> boolean)?)
	local endsAt = os.clock() + duration
	while os.clock() < endsAt do
		if stop and stop() then
			return
		end
		task.wait(0.1)
	end
end

local function fire(kind: string, data: { [string]: any })
	matchEvent:FireAllClients(kind, data)
end

--------------------------------------------------------------------------
-- Lobby
--------------------------------------------------------------------------

-- Returns the contestants for the next match once the lobby countdown ends.
local function runLobby(): { Player }
	for _, player in Players:GetPlayers() do
		setStatus(player, Status.Lobby)
		player:SetAttribute(Attr.FinishPlace, 0)
	end
	setState({ Round = 0, TotalRounds = 0, IsFinal = false, MapName = "", ModeName = "", Objective = "" })

	-- Players who pressed PLAY (or everyone, if RequireReady is off).
	local function readyPlayers(): { Player }
		local list = {}
		for _, player in Players:GetPlayers() do
			if ReadyService.isReady(player) then
				table.insert(list, player)
			end
		end
		return list
	end

	while true do
		local count = #readyPlayers()
		local needed = minPlayers()
		if count < needed then
			local message = if M.RequireReady
				then string.format("Press PLAY to join! (%d/%d ready)", count, needed)
				else string.format("Waiting for players (%d/%d)", count, needed)
			setPhase(Phase.Lobby, nil, message)
			task.wait(0.5)
		else
			-- Intermission countdown; restarts if players drop below minimum.
			local duration = if count >= M.MaxContestants then M.FullLobbyIntermission else M.IntermissionTime
			local endsAt = os.clock() + duration
			setPhase(Phase.Intermission, duration, "Match starting soon!")
			local cancelled = false
			while os.clock() < endsAt do
				task.wait(0.25)
				local now = #readyPlayers()
				if now < needed then
					cancelled = true
					break
				end
				-- Lobby filled up: shorten the wait.
				if now >= M.MaxContestants and endsAt - os.clock() > M.FullLobbyIntermission then
					endsAt = os.clock() + M.FullLobbyIntermission
					setPhase(Phase.Intermission, M.FullLobbyIntermission, "Lobby full! Starting...")
				end
			end
			if not cancelled then
				local contestants = {}
				for _, player in readyPlayers() do
					if #contestants < M.MaxContestants then
						table.insert(contestants, player)
					else
						setStatus(player, Status.Waiting)
					end
				end
				if #contestants >= needed then
					-- Fill the empty spots with AI contestants.
					local botCount = math.min(MatchmakingService.botsFor(#contestants), M.MaxContestants - #contestants)
					if botCount > 0 then
						setPhase(Phase.Intermission, 0, "Adding AI contestants...")
						for _, bot in BotService.fill(botCount) do
							table.insert(contestants, bot)
						end
					end
					return contestants
				end
			end
		end
	end
end

--------------------------------------------------------------------------
-- One round
--------------------------------------------------------------------------
type RoundResult = { qualified: { Player }, eliminated: { Player } }

local function placeOnSpawns(players: { Player }, spawns: { CFrame })
	-- Shuffle so the same player isn't always at the front.
	local order = table.clone(players)
	for i = #order, 2, -1 do
		local j = math.random(1, i)
		order[i], order[j] = order[j], order[i]
	end
	for i, player in order do
		local spawn = spawns[((i - 1) % #spawns) + 1]
		-- More players than spawns: nudge the extras sideways.
		local extra = math.floor((i - 1) / #spawns)
		if extra > 0 then
			spawn = spawn * CFrame.new(extra * 2.5, 0, 0)
		end
		RespawnService.setCheckpoint(player, spawn, 0, true)
		freeze(player, false)
		RespawnService.teleport(player, spawn)
		freeze(player, true)
	end
end

local function runRound(roundIndex: number, totalRounds: number, round: MatchRules.Round, alive: { Player }): RoundResult
	local target = MatchRules.targetFor(round, #alive)
	local def = MapRotation.pick(MapRegistry.all(), {
		playerCount = #alive,
		isFinal = round.isFinal,
		recent = recentMaps,
		lastMode = lastMode,
	}, math.random)
	assert(def, "No maps registered (src/server/Maps)")
	MapRotation.remember(recentMaps, def.id, M.RecentMapMemory)
	lastMode = def.mode
	local modeModule = GameModes.get(def.mode)

	local loaded = MapLoader.load(def, Config.Places.ArenaOrigin)
	local objective = string.gsub(modeModule.objective or "", "{n}", tostring(target))
	setState({
		Round = roundIndex,
		TotalRounds = totalRounds,
		IsFinal = round.isFinal,
		MapName = def.displayName or def.id,
		ModeName = modeModule.displayName or def.mode,
		Objective = if round.isFinal then "FINAL! " .. objective else objective,
		QualifyTarget = target,
		QualifiedCount = 0,
		ContestantCount = #alive,
		CounterText = "",
	})
	for _, player in alive do
		setStatus(player, Status.Contestant)
		player:SetAttribute(Attr.FinishPlace, 0)
	end

	placeOnSpawns(alive, loaded.spawns)
	BotService.startRound(loaded, def)
	setPhase(Phase.Intro, M.IntroTime, def.description or "")
	waitFor(M.IntroTime)
	setPhase(Phase.Countdown, M.CountdownTime)
	waitFor(M.CountdownTime)

	-- Build the mode with its round context.
	local qualifiedCount = 0
	local ctx = {
		map = loaded,
		contestants = stillHere(alive),
		qualifyTarget = target,
		isFinal = round.isFinal,
		now = serverNow,
		qualify = function(player: Player): number
			qualifiedCount += 1
			setStatus(player, Status.Qualified)
			player:SetAttribute(Attr.FinishPlace, qualifiedCount)
			setState({ QualifiedCount = qualifiedCount })
			fire("Qualified", { name = player.DisplayName, userId = player.UserId, place = qualifiedCount })
			CelebrationService.qualifyBurst(player)
			return qualifiedCount
		end,
		eliminate = function(player: Player)
			local place = aliveInMatch
			aliveInMatch = math.max(aliveInMatch - 1, 0)
			setPlace(player, place)
			CelebrationService.poof(player)
			setStatus(player, Status.Eliminated)
			fire("Eliminated", { name = player.DisplayName, userId = player.UserId, place = place })
		end,
		-- Move a player out of the arena right away (e.g. knocked out of a
		-- survival round). Phase 5 replaces this with spectating.
		sendToLobby = function(player: Player)
			task.defer(sendToLobby, player)
		end,
		-- Replace the HUD counter ("QUALIFIED 3 / 8") with custom text,
		-- e.g. "ALIVE 7". Empty string restores the default.
		setCounter = function(text: string)
			setState({ CounterText = text })
		end,
	}
	local mode = modeModule.new(ctx)
	currentMode = mode
	RespawnService.setFallPolicy(function(player, reason)
		if MatchState.isInRound(player) then
			return mode:onFall(player, reason)
		end
		return false
	end)

	local timeLimit = def.timeLimit or M.DefaultRoundTime
	for _, player in ctx.contestants do
		freeze(player, false)
	end
	setPhase(Phase.Playing, timeLimit)
	mode:start()

	-- Optional map behaviour (rising slime, speeding-up spinners...): a map
	-- definition may have start(loaded, ctx) returning { update(dt)?, cleanup()? }.
	local runtime: any = nil
	if def.start then
		local ok, result = pcall(def.start, loaded, ctx)
		if ok then
			runtime = result
		else
			warn("[MatchService] map start failed:", result)
		end
	end

	local endsAt = os.clock() + timeLimit
	while true do
		local dt = RunService.Heartbeat:Wait()
		local ok, err = pcall(mode.update, mode, dt)
		if not ok then
			warn("[MatchService] mode update failed:", err)
		end
		if runtime and runtime.update then
			local mapOk, mapErr = pcall(runtime.update, dt)
			if not mapOk then
				warn("[MatchService] map update failed:", mapErr)
				runtime = nil
			end
		end
		if mode:isOver() then
			break
		end
		if os.clock() >= endsAt then
			if mode.timeUp then
				mode:timeUp()
			end
			break
		end
	end

	if runtime and runtime.cleanup then
		pcall(runtime.cleanup)
	end
	BotService.endRound()
	local qualified, eliminated = mode:getResults()
	mode:cleanup()
	currentMode = nil
	RespawnService.setFallPolicy(nil)

	qualified = stillHere(qualified)
	eliminated = stillHere(eliminated)
	-- Everyone knocked out at the end of a round shares the next place
	-- (e.g. 16 of 24 qualified: the other 8 all place 17th).
	local sharedPlace = #qualified + 1
	for _, player in eliminated do
		if MatchState.getStatus(player) ~= Status.Eliminated then
			setPlace(player, sharedPlace)
			setStatus(player, Status.Eliminated)
			fire("Eliminated", { name = player.DisplayName, userId = player.UserId, place = sharedPlace })
		end
	end
	aliveInMatch = #qualified
	MatchService.RoundEnded:Fire({
		qualified = qualified,
		eliminated = eliminated,
		mode = def.mode,
		isFinal = round.isFinal,
	})
	fire("RoundOver", { qualified = #qualified, eliminated = #eliminated })
	local message = if round.isFinal
		then (if #qualified > 0 then qualified[1].DisplayName .. " wins!" else "Nobody made it!")
		else string.format("%d qualified, %d eliminated", #qualified, #eliminated)
	setPhase(Phase.Results, M.ResultsTime, message)
	waitFor(M.ResultsTime)

	for _, player in eliminated do
		sendToLobby(player)
	end
	MapLoader.unload(loaded)
	return { qualified = qualified, eliminated = eliminated }
end

--------------------------------------------------------------------------
-- One match
--------------------------------------------------------------------------
local function runMatch(contestants: { Player })
	matchRunning = true
	CelebrationService.clearCrowns()
	aliveInMatch = #contestants
	-- Clear last match's placement for everyone (watchers included).
	for _, player in Players:GetPlayers() do
		player:SetAttribute(Attr.MatchPlace, 0)
		player:SetAttribute(Attr.MatchSize, 0)
	end
	for _, player in contestants do
		player:SetAttribute(Attr.MatchSize, #contestants)
	end
	local plan = MatchRules.plan(#contestants, M.QualifyRatios, M.SoloRounds)
	local alive = contestants
	local champion: Player? = nil

	local planIndex = 1
	local extraFinals = 0
	while planIndex <= #plan do
		local round = plan[planIndex]
		local roundIndex = planIndex + extraFinals
		alive = stillHere(alive)
		if #alive == 0 then
			break
		end
		-- Everyone else left: the last player standing wins.
		if #alive == 1 and #contestants > 1 then
			champion = alive[1]
			break
		end
		local ok, result = pcall(runRound, roundIndex, #plan + extraFinals, round, alive)
		if not ok then
			warn("[MatchService] round failed:", result)
			RespawnService.setFallPolicy(nil)
			currentMode = nil
			break
		end
		alive = result.qualified
		if round.isFinal and #alive > 1 and extraFinals < M.MaxExtraFinals then
			-- Several survived the final: they play it again.
			extraFinals += 1
			fire("ExtraFinal", { count = #alive })
		else
			if round.isFinal then
				champion = alive[1]
			end
			planIndex += 1
		end
	end

	-- Champion celebration ----------------------------------------------------
	for _, player in Contestants.all() do
		if player ~= champion then
			sendToLobby(player)
		end
	end
	if champion and isInGame(champion) then
		setPlace(champion, 1)
		setStatus(champion, Status.Champion)
		sendToLobby(champion, LobbyBuilder.podiumSpot())
		CelebrationService.crown(champion)
		CelebrationService.confetti(LobbyBuilder.podiumSpot(), M.ChampionTime)
		setState({ ChampionName = champion.DisplayName })
		fire("Champion", { name = champion.DisplayName, userId = champion.UserId })
		setPhase(Phase.Champion, M.ChampionTime, champion.DisplayName .. " is the champion!")
	else
		setPhase(Phase.Champion, M.ChampionTime, "No champion this time!")
	end
	-- Rewards, stats and challenges (ProgressionService listens).
	local ok, err = pcall(function()
		MatchService.MatchEnded:Fire({ contestants = stillHere(contestants), champion = champion })
	end)
	if not ok then
		warn("[MatchService] MatchEnded handler failed:", err)
	end
	local arena = workspace:FindFirstChild("Arena")
	if arena then
		arena:ClearAllChildren()
	end
	waitFor(M.ChampionTime)
	BotService.clear()
	matchRunning = false
end

--------------------------------------------------------------------------

function MatchService.init()
	folder = MatchState.getFolder()
	matchEvent = Remotes.get("MatchEvent") :: RemoteEvent
	setState({ ChampionName = "" })
	setPhase(Phase.Lobby, nil, "Waiting for players")
end

function MatchService.start()
	Players.PlayerAdded:Connect(function(player)
		setStatus(player, if matchRunning then Status.Waiting else Status.Lobby)
	end)
	for _, player in Players:GetPlayers() do
		setStatus(player, Status.Lobby)
	end

	Players.PlayerRemoving:Connect(function(player)
		if currentMode then
			local ok, err = pcall(currentMode.onPlayerRemoved, currentMode, player)
			if not ok then
				warn("[MatchService] onPlayerRemoved failed:", err)
			end
		end
	end)

	-- A character that respawns while frozen (e.g. reset during the
	-- countdown) must be frozen again once RespawnService has placed it.
	local function watchCharacter(player: Player)
		player.CharacterAdded:Connect(function(character)
			local root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
			task.wait(0.2)
			if root and player:GetAttribute(Attr.Frozen) then
				root.Anchored = true
			end
		end)
	end
	Players.PlayerAdded:Connect(watchCharacter)
	for _, player in Players:GetPlayers() do
		watchCharacter(player)
	end

	-- The loop. A crash inside a match is caught so the server never stalls.
	while true do
		local contestants = runLobby()
		local ok, err = pcall(runMatch, contestants)
		if not ok then
			warn("[MatchService] match failed:", err)
			matchRunning = false
			RespawnService.setFallPolicy(nil)
			BotService.clear()
			for _, player in Players:GetPlayers() do
				sendToLobby(player)
			end
			task.wait(2)
		end
	end
end

return MatchService
