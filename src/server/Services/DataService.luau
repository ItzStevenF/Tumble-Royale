--[[
	DataService
	===========
	Loads and saves each player's data (see Shared/PlayerData for the
	shape) with Roblox DataStores.

	  * Load: up to Config.Data.LoadRetries tries with growing waits. If
	    every try fails, the player plays with fresh data that is NOT
	    saved (so a DataStore outage can never wipe real progress), and a
	    warning is printed.
	  * Session lock: while a server has a player's data it writes its
	    JobId into the record. Another server that sees a fresh lock waits
	    and retries (the player probably just hopped servers and the old
	    one is still saving). A lock older than Config.Data.LockTimeout is
	    ignored (crashed server).
	  * Save: every Config.Data.AutosaveInterval seconds, when the player
	    leaves, and when the server shuts down (BindToClose).
	  * Studio: if "Enable Studio Access to API Services" is off, data is
	    kept in memory only and a single warning explains why.

	Other services use:
	  DataService.get(player)            -> data table or nil (not loaded yet)
	  DataService.waitFor(player)        -> data table (yields until loaded)
	  DataService.update(player, fn)     -> run fn(data), then announce the change
	  DataService.Loaded / Changed       -> Signals (player, data)

	Only server code ever changes data. The client gets a copy through the
	ProfileUpdate remote (Services/ProgressionService sends it).
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local PlayerData = require(ReplicatedStorage.Shared.PlayerData)
local SettingsSchema = require(ReplicatedStorage.Shared.SettingsSchema)
local Signal = require(ReplicatedStorage.Shared.Signal)

local DataService = {}

DataService.Loaded = Signal.new()
DataService.Changed = Signal.new()

local D = Config.Data

type Session = {
	data: { [string]: any },
	persist: boolean, -- false = don't write (load failed / no API access)
	dirty: boolean,
	leaving: boolean,
}

local sessions: { [Player]: Session } = {}
local store: DataStore? = nil
local storeWarned = false

local catalog: PlayerData.Catalog = {
	categoryOf = function(id: string): string?
		local item = Cosmetics.get(id)
		return item and item.category
	end,
	defaults = Cosmetics.Defaults,
	freeIds = Cosmetics.freeIds(),
	sanitizeSettings = SettingsSchema.sanitize,
}

local function keyFor(player: Player): string
	return "player_" .. player.UserId
end

local function getStore(): DataStore?
	if store then
		return store
	end
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(D.StoreName)
	end)
	if ok then
		store = result
		return store
	end
	if not storeWarned then
		storeWarned = true
		warn("[DataService] DataStores unavailable, progress will not be saved this session:", result)
		if RunService:IsStudio() then
			warn("[DataService] In Studio, turn on Game Settings > Security > Enable Studio Access to API Services.")
		end
	end
	return nil
end

-- Fetch the record and take the session lock in one UpdateAsync.
-- Returns ok, raw (the saved table or nil for a new player), lockedElsewhere.
local function tryLoad(player: Player): (boolean, any, boolean)
	local ds = getStore()
	if not ds then
		return false, nil, false
	end
	local raw: any = nil
	local lockedElsewhere = false
	local ok, err = pcall(function()
		ds:UpdateAsync(keyFor(player), function(old)
			raw = old
			if type(old) == "table" and type(old.lock) == "table" then
				local lock = old.lock
				local fresh = type(lock.time) == "number" and os.time() - lock.time < D.LockTimeout
				if lock.job ~= game.JobId and fresh then
					lockedElsewhere = true
					return nil -- don't write; try again later
				end
			end
			local record = if type(old) == "table" then old else {}
			record.lock = { job = game.JobId, time = os.time() }
			return record
		end)
	end)
	if not ok then
		warn("[DataService] load failed for", player.Name, err)
		return false, nil, false
	end
	return true, raw, lockedElsewhere
end

local function load(player: Player)
	local session: Session = {
		data = PlayerData.new(catalog, os.time()),
		persist = false,
		dirty = false,
		leaving = false,
	}
	local ds = getStore()
	if ds then
		for attempt = 1, D.LoadRetries do
			local ok, raw, lockedElsewhere = tryLoad(player)
			if ok and not lockedElsewhere then
				session.data = PlayerData.reconcile(raw, catalog, os.time())
				session.persist = true
				break
			end
			if player.Parent ~= Players then
				return -- left while loading
			end
			if attempt == D.LoadRetries and ok and lockedElsewhere then
				-- Old server never let go: take over the lock (its data was
				-- saved when it last autosaved).
				warn("[DataService] taking over a stale session lock for", player.Name)
				local takeOk, takeErr = pcall(function()
					(ds :: DataStore):UpdateAsync(keyFor(player), function(old)
						local record = if type(old) == "table" then old else {}
						session.data = PlayerData.reconcile(record, catalog, os.time())
						record.lock = { job = game.JobId, time = os.time() }
						return record
					end)
				end)
				session.persist = takeOk
				if not takeOk then
					warn("[DataService] could not take over lock:", takeErr)
				end
				break
			end
			task.wait(D.RetryDelay * attempt)
		end
		if not session.persist then
			warn("[DataService] could not load", player.Name, "- playing with unsaved data this session")
		end
	end
	if player.Parent ~= Players then
		return
	end
	sessions[player] = session
	DataService.Loaded:Fire(player, session.data)
end

-- Write the session to the DataStore. `release` drops the lock (on leave).
local function save(player: Player, release: boolean): boolean
	local session = sessions[player]
	if not session or not session.persist then
		return true
	end
	local ds = getStore()
	if not ds then
		return false
	end
	local data = session.data
	for attempt = 1, D.SaveRetries do
		local ok, err = pcall(function()
			ds:UpdateAsync(keyFor(player), function(old)
				-- Never overwrite a record another server has taken over.
				if type(old) == "table" and type(old.lock) == "table" and old.lock.job ~= game.JobId then
					local fresh = type(old.lock.time) == "number" and os.time() - old.lock.time < D.LockTimeout
					if fresh then
						return nil
					end
				end
				local record = table.clone(data)
				record.lock = if release then nil else { job = game.JobId, time = os.time() }
				return record
			end)
		end)
		if ok then
			session.dirty = false
			return true
		end
		warn(string.format("[DataService] save %d/%d failed for %s: %s", attempt, D.SaveRetries, player.Name, tostring(err)))
		task.wait(D.RetryDelay * attempt)
	end
	return false
end

function DataService.get(player: Player): { [string]: any }?
	local session = sessions[player]
	return session and session.data
end

function DataService.waitFor(player: Player): { [string]: any }?
	while player.Parent == Players do
		local session = sessions[player]
		if session then
			return session.data
		end
		task.wait(0.1)
	end
	return nil
end

-- True if this player's data will be saved (false in Studio without API
-- access, or after a failed load).
function DataService.isPersistent(player: Player): boolean
	local session = sessions[player]
	return session ~= nil and session.persist
end

-- Change a player's data. `fn` gets the data table and may change it.
-- Returns false if the data isn't loaded.
function DataService.update(player: Player, fn: ({ [string]: any }) -> ()): boolean
	local session = sessions[player]
	if not session then
		return false
	end
	fn(session.data)
	session.dirty = true
	DataService.Changed:Fire(player, session.data)
	return true
end

-- For tests and tools: the catalog PlayerData uses.
DataService.catalog = catalog

function DataService.init()
	Players.PlayerAdded:Connect(function(player)
		task.spawn(load, player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		local session = sessions[player]
		if session then
			session.leaving = true
			save(player, true)
			sessions[player] = nil
		end
	end)

	game:BindToClose(function()
		local pending = 0
		for player in sessions do
			pending += 1
			task.spawn(function()
				save(player, true)
				pending -= 1
			end)
		end
		local deadline = os.clock() + 25
		while pending > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)

	task.spawn(function()
		while true do
			task.wait(D.AutosaveInterval)
			for player, session in sessions do
				if session.dirty and not session.leaving then
					task.spawn(save, player, false)
				end
			end
		end
	end)
end

return DataService
