--[[
	SpectateService
	===============
	Server side of spectating. The camera itself is client-side
	(Controllers/SpectateController); the server only:

	  * checks a "Spectate" request: the watcher must NOT be playing a
	    round, and the target must be playing one (Contestant or Qualified)
	  * points the watcher's ReplicationFocus at the target, so with
	    streaming on the arena around the target loads for the watcher
	  * clears the focus when the watcher starts playing again, or the
	    target is gone

	Requests are rate limited (one per SPAM_GAP seconds per player).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchState = require(ReplicatedStorage.Shared.MatchState)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Contestants = require(script.Parent.Parent.Match.Contestants)

local SpectateService = {}

local SPAM_GAP = 0.2

local lastRequest: { [Player]: number } = {}
local watching: { [Player]: Player } = {}

local function clear(watcher: Player)
	watching[watcher] = nil
	watcher.ReplicationFocus = nil
end

local function onRequest(watcher: Player, targetUserId: any)
	local now = os.clock()
	if lastRequest[watcher] and now - lastRequest[watcher] < SPAM_GAP then
		return
	end
	lastRequest[watcher] = now

	if type(targetUserId) ~= "number" or targetUserId == 0 then
		clear(watcher)
		return
	end
	if MatchState.isInRound(watcher) then
		return -- players in a round can't spectate
	end
	local target = Contestants.byUserId(targetUserId) -- bots have negative ids
	if not target or target == watcher or not MatchState.isInRound(target) then
		return
	end
	local root = target.Character and target.Character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	watching[watcher] = target
	watcher.ReplicationFocus = root
end

function SpectateService.init() end

function SpectateService.start()
	local remote = Remotes.get("Spectate") :: RemoteEvent
	remote.OnServerEvent:Connect(onRequest)

	local function watchPlayer(player: Player)
		player:GetAttributeChangedSignal(MatchState.Attr.Status):Connect(function()
			-- Starting to play: stop spectating.
			if MatchState.isInRound(player) and watching[player] then
				clear(player)
			end
			-- Stopped playing: nobody should keep focusing on them.
			if not MatchState.isInRound(player) then
				for watcher, target in watching do
					if target == player then
						clear(watcher)
					end
				end
			end
		end)
	end
	Players.PlayerAdded:Connect(watchPlayer)
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastRequest[player] = nil
		watching[player] = nil
		for watcher, target in watching do
			if target == player then
				clear(watcher)
			end
		end
	end)
end

return SpectateService
