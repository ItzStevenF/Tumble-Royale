--[[
	MatchmakingService
	==================
	Decides who can start a match on this server and how many AI bots
	fill it (Phase 8). Published on the MatchState folder so every client
	can show it:

	  ServerType     "Public" or "Private"
	  PrivateOwner   user id of the private server's owner (0 if none)
	  BotsEnabled    fill empty spots with AI contestants
	  BotFillTo      contestants per match once bots fill (humans + bots)

	Public servers use Config.Bots. A private server (bought by a player
	on the game page) starts with Config.Matchmaking defaults, needs only
	Config.Matchmaking.PrivateMinPlayers to start, and its owner can turn
	bots on or off and pick the size from the Friends panel. Changes count
	from the next match.

	In Studio every player counts as the owner, so the panel can be tried.

	Cross-server matchmaking (a queue across many servers with
	MemoryStoreService) is not built: Roblox already fills public servers,
	and bots cover quiet times. See docs/05-known-issues.md.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local MatchState = require(ReplicatedStorage.Shared.MatchState)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local MatchmakingService = {}

local MM = Config.Matchmaking
local settings = {
	botsEnabled = Config.Bots.Enabled,
	fillTo = Config.Bots.FillTo,
}
local lastRequest: { [Player]: number } = {}

local function isPrivate(): boolean
	return game.PrivateServerId ~= "" and game.PrivateServerOwnerId ~= 0
end

local function publish()
	local folder = MatchState.getFolder()
	folder:SetAttribute("ServerType", if isPrivate() then "Private" else "Public")
	folder:SetAttribute("PrivateOwner", if isPrivate() then game.PrivateServerOwnerId else 0)
	folder:SetAttribute("BotsEnabled", settings.botsEnabled)
	folder:SetAttribute("BotFillTo", settings.fillTo)
end

function MatchmakingService.isPrivate(): boolean
	return isPrivate()
end

-- May this player change the match settings?
function MatchmakingService.isOwner(player: Player): boolean
	if RunService:IsStudio() then
		return true
	end
	return isPrivate() and player.UserId == game.PrivateServerOwnerId
end

-- Players needed in the lobby before a match can start.
function MatchmakingService.minPlayers(): number
	if RunService:IsStudio() then
		return Config.Match.StudioMinPlayers
	end
	if isPrivate() then
		return MM.PrivateMinPlayers
	end
	if settings.botsEnabled then
		return Config.Bots.MinHumans
	end
	return Config.Match.MinPlayers
end

-- How many bots to add for a match with `humans` real players.
function MatchmakingService.botsFor(humans: number): number
	if not settings.botsEnabled then
		return 0
	end
	local target = math.min(settings.fillTo, Config.Match.MaxContestants)
	return math.max(0, target - humans)
end

function MatchmakingService.getSettings(): { botsEnabled: boolean, fillTo: number }
	return table.clone(settings)
end

local function onRequest(player: Player, key: any, value: any)
	local now = os.clock()
	if lastRequest[player] and now - lastRequest[player] < MM.SettingsCooldown then
		return
	end
	lastRequest[player] = now
	if not MatchmakingService.isOwner(player) then
		return
	end
	if key == "BotsEnabled" and type(value) == "boolean" then
		settings.botsEnabled = value
	elseif key == "BotFillTo" and type(value) == "number" and table.find(MM.PrivateFillToChoices, value) then
		settings.fillTo = value
		settings.botsEnabled = value > 0
	else
		return
	end
	publish()
end

function MatchmakingService.init()
	if isPrivate() then
		settings.botsEnabled = MM.PrivateBotsDefault
	end
	publish()
end

function MatchmakingService.start()
	(Remotes.get("MatchSettings") :: RemoteEvent).OnServerEvent:Connect(onRequest)
	Players.PlayerRemoving:Connect(function(player)
		lastRequest[player] = nil
	end)
end

return MatchmakingService
