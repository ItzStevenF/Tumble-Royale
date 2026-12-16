--[[
	ReadyService
	============
	The match queue. A player joins it by pressing PLAY in the menu
	(client fires Remotes.SetReady(true)) and leaves it with LEAVE QUEUE
	(false). The answer is stored on the player's `Ready` attribute, which
	MatchService reads when it picks contestants and the menu reads to
	label its buttons.

	Clients can only change their own flag, at most once per
	Config.Match.ReadyCooldown seconds, and only with a real boolean.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local MatchState = require(ReplicatedStorage.Shared.MatchState)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local ReadyService = {}

local Attr = MatchState.Attr
local lastRequest: { [Player]: number } = {}

-- True when this player should be picked for the next match.
function ReadyService.isReady(player: Player): boolean
	if not Config.Match.RequireReady then
		return true
	end
	return player:GetAttribute(Attr.Ready) == true
end

function ReadyService.setReady(player: Player, ready: boolean)
	player:SetAttribute(Attr.Ready, ready)
end

function ReadyService.init()
	local remote = Remotes.get("SetReady") :: RemoteEvent
	remote.OnServerEvent:Connect(function(player: Player, ready: any)
		if type(ready) ~= "boolean" then
			return
		end
		local now = os.clock()
		if now - (lastRequest[player] or 0) < Config.Match.ReadyCooldown then
			return
		end
		lastRequest[player] = now
		ReadyService.setReady(player, ready)
	end)
	Players.PlayerAdded:Connect(function(player)
		player:SetAttribute(Attr.Ready, false)
	end)
	for _, player in Players:GetPlayers() do
		if player:GetAttribute(Attr.Ready) == nil then
			player:SetAttribute(Attr.Ready, false)
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		lastRequest[player] = nil
	end)
end

return ReadyService
