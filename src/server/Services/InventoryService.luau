--[[
	InventoryService
	================
	Handles every profile request a client can make, through the
	ProfileRequest RemoteFunction:

	  ("buy", itemId)        spend coins on a cosmetic
	  ("equip", itemId)      wear an owned cosmetic (its category is implied)
	  ("claim", challengeId) collect a finished challenge's coins and XP
	  ("settings", table)    save the player's settings

	Every request is checked here: the item must exist, be affordable and
	unlocked, be owned before equipping, the challenge must be finished
	and unclaimed, settings must match SettingsSchema. Requests are rate
	limited per player. Returns { ok = boolean, message = string? }.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Challenges = require(ReplicatedStorage.Shared.Challenges)
local Config = require(ReplicatedStorage.Shared.Config)
local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local Progression = require(ReplicatedStorage.Shared.Progression)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SettingsSchema = require(ReplicatedStorage.Shared.SettingsSchema)

local DataService = require(script.Parent.DataService)

local InventoryService = {}

type Result = { ok: boolean, message: string? }

local lastRequest: { [Player]: number } = {}

local function fail(message: string): Result
	return { ok = false, message = message }
end

local handlers: { [string]: (Player, any, { [string]: any }) -> Result } = {}

handlers.buy = function(player, id, data)
	if type(id) ~= "string" then
		return fail("Bad request.")
	end
	local level = Progression.levelInfo(data.xp).level
	local ok, reason = Cosmetics.canBuy(id, data.owned, level, data.coins)
	if not ok then
		return fail(reason or "Can't buy that.")
	end
	local item = Cosmetics.get(id) :: Cosmetics.Item
	DataService.update(player, function(d)
		d.coins -= item.price
		d.owned[id] = true
	end)
	return { ok = true, message = "Bought " .. item.name .. "!" }
end

handlers.equip = function(player, id, data)
	if type(id) ~= "string" then
		return fail("Bad request.")
	end
	local item = Cosmetics.get(id)
	if not item then
		return fail("That item doesn't exist.")
	end
	if not data.owned[id] then
		return fail("You don't own that yet.")
	end
	DataService.update(player, function(d)
		d.equipped[item.category] = id
	end)
	return { ok = true }
end

handlers.claim = function(player, id, data)
	if type(id) ~= "string" then
		return fail("Bad request.")
	end
	-- Challenges.claim marks it claimed only when it succeeds.
	local def, reason = Challenges.claim(data.challenges, id, os.time())
	if not def then
		return fail(reason or "Can't claim that.")
	end
	DataService.update(player, function(d)
		d.coins += def.coins
		d.xp += def.xp
	end)
	return { ok = true, message = string.format("+%d coins, +%d XP", def.coins, def.xp) }
end

handlers.settings = function(player, raw, _data)
	if type(raw) ~= "table" then
		return fail("Bad request.")
	end
	local clean = SettingsSchema.sanitize(raw)
	DataService.update(player, function(d)
		d.settings = clean
	end)
	return { ok = true }
end

function InventoryService.init()
	local remote = Remotes.get("ProfileRequest") :: RemoteFunction
	remote.OnServerInvoke = function(player: Player, action: any, arg: any): Result
		if type(action) ~= "string" or not handlers[action] then
			return fail("Bad request.")
		end
		local now = os.clock()
		if now - (lastRequest[player] or 0) < Config.Data.RequestCooldown then
			return fail("Slow down a little!")
		end
		lastRequest[player] = now
		local data = DataService.get(player)
		if not data then
			return fail("Your profile is still loading.")
		end
		local ok, result = pcall(handlers[action], player, arg, data)
		if not ok then
			warn("[InventoryService]", action, "failed:", result)
			return fail("Something went wrong.")
		end
		return result
	end
	Players.PlayerRemoving:Connect(function(player)
		lastRequest[player] = nil
	end)
end

return InventoryService
