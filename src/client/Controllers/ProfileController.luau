--[[
	ProfileController (client)
	==========================
	Keeps this client's copy of its saved profile (coins, XP, owned and
	equipped items, challenges, settings), sent by the server through the
	ProfileUpdate remote. UI reads ProfileController.get() and listens to
	ProfileController.Changed.

	ProfileController.request(action, arg) asks the server to buy, equip,
	claim or save settings, and returns { ok, message }. The server
	decides; the client never changes its own coins or items.

	Settings: the first profile loads the saved settings into Settings;
	after that, any change the player makes is sent back (debounced).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Signal = require(ReplicatedStorage.Shared.Signal)

local Settings = require(script.Parent.Parent.Settings)

local ProfileController = {}

ProfileController.Changed = Signal.new()

local profile: { [string]: any }? = nil
local requestRemote: RemoteFunction
local loadingSettings = false
local settingsDirty = false

function ProfileController.get(): { [string]: any }?
	return profile
end

function ProfileController.owns(id: string): boolean
	return profile ~= nil and table.find(profile.owned, id) ~= nil
end

function ProfileController.request(action: string, arg: any): { ok: boolean, message: string? }
	local ok, result = pcall(function()
		return requestRemote:InvokeServer(action, arg)
	end)
	if not ok or type(result) ~= "table" then
		return { ok = false, message = "Couldn't reach the server. Try again." }
	end
	return result
end

local function scheduleSettingsSave()
	if settingsDirty then
		return
	end
	settingsDirty = true
	task.delay(1, function()
		settingsDirty = false
		ProfileController.request("settings", Settings.all())
	end)
end

function ProfileController.init()
	requestRemote = Remotes.get("ProfileRequest") :: RemoteFunction
	local update = Remotes.get("ProfileUpdate") :: RemoteEvent
	update.OnClientEvent:Connect(function(snapshot)
		if type(snapshot) ~= "table" then
			return
		end
		local first = profile == nil
		profile = snapshot
		if first and type(snapshot.settings) == "table" then
			loadingSettings = true
			Settings.load(snapshot.settings)
			loadingSettings = false
		end
		ProfileController.Changed:Fire(snapshot)
	end)
	Settings.Changed:Connect(function()
		if not loadingSettings and profile ~= nil then
			scheduleSettingsSave()
		end
	end)
end

return ProfileController
