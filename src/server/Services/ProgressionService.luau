--[[
	ProgressionService
	==================
	Turns matches into XP, coins, stats, crowns and challenge progress,
	and keeps each client's copy of its profile up to date.

	  * Listens to MatchService.RoundEnded / MatchEnded. Counts each
	    player's rounds survived (by mode) and whether they reached the
	    final, then at the end of the match pays out
	    Progression.matchRewards, records Challenges stats and updates
	    lifetime stats. Rewards go to the player through MatchRewards.
	  * Publishes Coins, Level, Crowns as player attributes and in
	    leaderstats (the Roblox player list).
	  * Sends a profile snapshot through ProfileUpdate whenever the data
	    changes (throttled).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Challenges = require(ReplicatedStorage.Shared.Challenges)
local Config = require(ReplicatedStorage.Shared.Config)
local MatchState = require(ReplicatedStorage.Shared.MatchState)
local Progression = require(ReplicatedStorage.Shared.Progression)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local DataService = require(script.Parent.DataService)
local MatchService = require(script.Parent.MatchService)
local Contestants = require(script.Parent.Parent.Match.Contestants)

local ProgressionService = {}

local Attr = MatchState.Attr

type Tally = { rounds: number, race: number, survival: number, reachedFinal: boolean }
local tallies: { [Player]: Tally } = {}

local profileRemote: RemoteEvent
local rewardsRemote: RemoteEvent
local pushPending: { [Player]: boolean } = {}
local lastPush: { [Player]: number } = {}

-- What the client gets. Only what the UI needs; nothing secret.
function ProgressionService.snapshot(player: Player, data: { [string]: any }): { [string]: any }
	local info = Progression.levelInfo(data.xp)
	local owned = {}
	for id in data.owned do
		table.insert(owned, id)
	end
	table.sort(owned)
	return {
		coins = data.coins,
		xp = data.xp,
		level = info.level,
		levelInto = info.into,
		levelNeeded = info.needed,
		crowns = data.crowns,
		stats = table.clone(data.stats),
		owned = owned,
		equipped = table.clone(data.equipped),
		settings = table.clone(data.settings),
		challenges = Challenges.view(data.challenges, os.time()),
		saved = DataService.isPersistent(player),
	}
end

local function leaderstat(player: Player, name: string): IntValue
	local folder = player:FindFirstChild("leaderstats")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "leaderstats"
		folder.Parent = player
	end
	local value = folder:FindFirstChild(name) :: IntValue?
	if not value then
		local created = Instance.new("IntValue")
		created.Name = name
		created.Parent = folder
		value = created
	end
	return value :: IntValue
end

local function publish(player: Player, data: { [string]: any })
	local level = Progression.levelInfo(data.xp).level
	player:SetAttribute(Attr.Coins, data.coins)
	player:SetAttribute(Attr.Level, level)
	player:SetAttribute(Attr.Crowns, data.crowns)
	leaderstat(player, "Crowns").Value = data.crowns
	leaderstat(player, "Level").Value = level
end

local function schedulePush(player: Player)
	if pushPending[player] then
		return
	end
	pushPending[player] = true
	local wait = Config.Data.ProfilePushInterval - (os.clock() - (lastPush[player] or 0))
	task.delay(math.max(wait, 0), function()
		pushPending[player] = nil
		if player.Parent ~= Players then
			return
		end
		local data = DataService.get(player)
		if data then
			lastPush[player] = os.clock()
			profileRemote:FireClient(player, ProgressionService.snapshot(player, data))
		end
	end)
end

-- Send the profile now (e.g. when the client asks after a purchase).
function ProgressionService.push(player: Player)
	schedulePush(player)
end

local function tallyFor(player: Player): Tally
	local t = tallies[player]
	if not t then
		t = { rounds = 0, race = 0, survival = 0, reachedFinal = false }
		tallies[player] = t
	end
	return t
end

local function onRoundEnded(info: any)
	for _, player in info.qualified do
		if Contestants.isBot(player) then
			continue -- bots earn nothing and save nothing
		end
		local t = tallyFor(player)
		t.rounds += 1
		if info.mode == "Race" then
			t.race += 1
		elseif info.mode == "Survival" then
			t.survival += 1
		end
	end
	if info.isFinal then
		for _, list in { info.qualified, info.eliminated } do
			for _, player in list do
				if Contestants.isBot(player) then
					continue
				end
				tallyFor(player).reachedFinal = true
			end
		end
	end
end

local function onMatchEnded(info: any)
	for _, player in info.contestants do
		if Contestants.isBot(player) then
			continue
		end
		local t = tallyFor(player)
		local won = player == info.champion
		local place = if won then 1 else (player:GetAttribute(Attr.MatchPlace) or 0)
		local size = player:GetAttribute(Attr.MatchSize) or #info.contestants
		local reward = Progression.matchRewards({
			roundsQualified = t.rounds,
			reachedFinal = t.reachedFinal or won,
			won = won,
			place = place,
			size = size,
		})
		local topHalf = place > 0 and place <= math.ceil(size / 2)
		local levelBefore, levelAfter = 1, 1
		DataService.update(player, function(data)
			levelBefore = Progression.levelInfo(data.xp).level
			data.xp += reward.xp
			data.coins += reward.coins
			data.stats.matches += 1
			data.stats.roundsQualified += t.rounds
			data.stats.raceQualified += t.race
			data.stats.survivalQualified += t.survival
			if t.reachedFinal or won then
				data.stats.finals += 1
			end
			if topHalf then
				data.stats.topHalf += 1
			end
			if won then
				data.stats.wins += 1
				data.crowns += 1
			end
			data.challenges = Challenges.record(data.challenges, {
				matches = 1,
				roundsQualified = t.rounds,
				raceQualified = t.race,
				survivalQualified = t.survival,
				finals = if t.reachedFinal or won then 1 else 0,
				wins = if won then 1 else 0,
				topHalf = if topHalf then 1 else 0,
			}, os.time())
			levelAfter = Progression.levelInfo(data.xp).level
		end)
		rewardsRemote:FireClient(player, {
			xp = reward.xp,
			coins = reward.coins,
			lines = reward.lines,
			levelBefore = levelBefore,
			levelAfter = levelAfter,
		})
	end
	table.clear(tallies)
end

function ProgressionService.init()
	profileRemote = Remotes.get("ProfileUpdate") :: RemoteEvent
	rewardsRemote = Remotes.get("MatchRewards") :: RemoteEvent

	DataService.Loaded:Connect(function(player, data)
		data.challenges = Challenges.refresh(data.challenges, os.time())
		publish(player, data)
		schedulePush(player)
	end)
	DataService.Changed:Connect(function(player, data)
		publish(player, data)
		schedulePush(player)
	end)
	MatchService.RoundEnded:Connect(onRoundEnded)
	MatchService.MatchEnded:Connect(onMatchEnded)

	Players.PlayerRemoving:Connect(function(player)
		tallies[player] = nil
		pushPending[player] = nil
		lastPush[player] = nil
	end)

	-- A new day or week: refresh everyone's challenge list.
	task.spawn(function()
		local day = Challenges.dayKey(os.time())
		while true do
			task.wait(60)
			local now = Challenges.dayKey(os.time())
			if now ~= day then
				day = now
				for _, player in Players:GetPlayers() do
					DataService.update(player, function(data)
						data.challenges = Challenges.refresh(data.challenges, os.time())
					end)
				end
			end
		end
	end)
end

return ProgressionService
