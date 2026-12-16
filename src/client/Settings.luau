--[[
	Settings (client)
	=================
	The player's own options, changed in the Settings panel of the menu.
	Other client code reads them with Settings.get(name) and can listen
	to Settings.Changed(name, value).

	Values only last for this session for now; Phase 7 saves them with
	the rest of the player's data.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Signal = require(ReplicatedStorage.Shared.Signal)

local Settings = {}

-- Every setting with its default. The menu builds its rows from
-- Settings.Definitions, in this order.
Settings.Definitions = {
	{ name = "CameraShake", label = "Camera shake", kind = "toggle", default = true },
	{ name = "SpeedEffects", label = "Speed zoom effects", kind = "toggle", default = true },
	{ name = "UiSize", label = "Screen text size", kind = "choice", default = "Normal", choices = { "Small", "Normal", "Large" } },
	{ name = "KeyHints", label = "Show control hints", kind = "toggle", default = true },
}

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

-- For a "choice" setting: move to the next choice (wraps around).
function Settings.cycle(name: string)
	local def = byName[name]
	local index = table.find(def.choices, values[name]) or 1
	Settings.set(name, def.choices[index % #def.choices + 1])
end

return Settings
