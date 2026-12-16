--[[
	LeaderboardService
	==================
	Two boards for the LEADERBOARDS panel:

	  allTime  top crown winners ever, from an OrderedDataStore
	           (Config.Data.CrownsBoard), refreshed every
	           Config.Data.LeaderboardRefresh seconds
	  server   everyone in this server, by crowns then level (live)

	A player's crown count is written to the board when they win
	(ProgressionService calls submit) and when they leave.

	If DataStores aren't available (Studio without API access) the
	all-time board is simply empty.
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local MatchState = require(ReplicatedStorage.Shared.MatchState)
local RateLimiter = require(ReplicatedStorage.Shared.RateLimiter)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local DataService = require(script.Parent.DataService)

local LeaderboardService = {}

local Attr = MatchState.Attr

type Entry = { name: string, crowns: number, level: number? }

local board: OrderedDataStore? = nil
local allTime: { Entry } = {}
local names: { [number]: string } = {}
local lastSubmitted: { [number]: number } = {}

local function getBoard(): OrderedDataStore?
	if board then
		return board
	end
	local ok, result = pcall(function()
		return DataStoreService:GetOrderedDataStore(Config.Data.CrownsBoard)
	end)
	if ok then
		board = result
	end
	return board
end

local function nameFor(userId: number): string
	if names[userId] then
		return names[userId]
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	local result = if ok and type(name) == "string" then name else ("Player " .. userId)
	names[userId] = result
	return result
end

-- Record a player's crown count on the all-time board.
function LeaderboardService.submit(player: Player, crowns: number)
	if crowns <= 0 or lastSubmitted[player.UserId] == crowns then
		return
	end
	local store = getBoard()
	if not store or not DataService.isPersistent(player) then
		return
	end
	names[player.UserId] = player.Name
	task.spawn(function()
		local ok, err = pcall(function()
			store:SetAsync(tostring(player.UserId), crowns)
		end)
		if ok then
			lastSubmitted[player.UserId] = crowns
		else
			warn("[LeaderboardService] submit failed:", err)
		end
	end)
end

local function refresh()
	local store = getBoard()
	if not store then
		return
	end
	local ok, result = pcall(function()
		local pages = store:GetSortedAsync(false, Config.Data.LeaderboardSize)
		return pages:GetCurrentPage()
	end)
	if not ok then
		warn("[LeaderboardService] refresh failed:", result)
		return
	end
	local list = {}
	for _, row in result do
		local userId = tonumber(row.key)
		if userId then
			table.insert(list, { name = nameFor(userId), crowns = row.value })
		end
	end
	allTime = list
end

local function serverBoard(): { Entry }
	local list = {}
	for _, player in Players:GetPlayers() do
		table.insert(list, {
			name = player.DisplayName,
			crowns = player:GetAttribute(Attr.Crowns) or 0,
			level = player:GetAttribute(Attr.Level) or 1,
		})
	end
	table.sort(list, function(a, b)
		if a.crowns ~= b.crowns then
			return a.crowns > b.crowns
		end
		return (a.level or 0) > (b.level or 0)
	end)
	return list
end

function LeaderboardService.init()
	local remote = Remotes.get("GetLeaderboards") :: RemoteFunction
	-- Phase 10: a client spamming this gets an empty answer, not a rebuild.
	local limiter = RateLimiter.new(1, 4)
	remote.OnServerInvoke = function(player: Player)
		if not RateLimiter.allow(limiter, player, os.clock()) then
			return { allTime = {}, server = {}, throttled = true }
		end
		return { allTime = allTime, server = serverBoard() }
	end
	Players.PlayerRemoving:Connect(function(player)
		RateLimiter.forget(limiter, player)
	end)
	DataService.Changed:Connect(function(player, data)
		-- Only crown changes matter; submit skips repeats.
		if data.crowns ~= lastSubmitted[player.UserId] and data.crowns > 0 then
			LeaderboardService.submit(player, data.crowns)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastSubmitted[player.UserId] = nil
	end)
	task.spawn(function()
		while true do
			refresh()
			task.wait(Config.Data.LeaderboardRefresh)
		end
	end)
end

return LeaderboardService
