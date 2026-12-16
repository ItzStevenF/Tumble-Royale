--[[
	Settings (client)
	=================
	The player's own options, changed in the Settings panel of the menu.
	Other client code reads them with Settings.get(name) and can listen
	to Settings.Changed(name, value).

	Saved with the player's data: ProfileController loads them when the
	profile arrives (Settings.load) and sends changes back to the server.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SettingsSchema = require(ReplicatedStorage.Shared.SettingsSchema)
local Signal = require(ReplicatedStorage.Shared.Signal)

local Settings = {}

-- Every setting with its default (shared with the server, which checks
-- what we ask it to save). The menu builds its rows from this list.
Settings.Definitions = SettingsSchema.Definitions

Settings.Changed = Signal.new()

local values: { [string]: any } = {}
local byName: { [string]: any } = {}
for _, def in Settings.Definitions do
	values[def.name] = def.default
	byName[def.name] = def
end

function Settings.get(name: string): any
	return values[name]
end

function Settings.set(name: string, value: any)
	local def = byName[name]
	assert(def, "unknown setting " .. name)
	if def.kind == "toggle" then
		assert(type(value) == "boolean", "toggle needs a boolean")
	elseif def.kind == "choice" then
		assert(table.find(def.choices, value), "not a choice for " .. name)
	end
	if values[name] == value then
		return
	end
	values[name] = value
	Settings.Changed:Fire(name, value)
end

-- Replace all values at once (from saved data). Fires Changed for each
-- setting that actually changes.
function Settings.load(saved: { [string]: any })
	local clean = SettingsSchema.sanitize(saved)
	for name, value in clean do
		if values[name] ~= value then
			values[name] = value
			Settings.Changed:Fire(name, value)
		end
	end
end

function Settings.all(): { [string]: any }
	return table.clone(values)
end

-- For a "choice" setting: move to the next choice (wraps around).
function Settings.cycle(name: string)
	local def = byName[name]
	local index = table.find(def.choices, values[name]) or 1
	Settings.set(name, def.choices[index % #def.choices + 1])
end

return Settings
