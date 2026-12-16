--!strict
--[[
	SettingsSchema
	==============
	The list of player settings, shared so the client can draw them and the
	server can check what a client asks to save. Pure; no Roblox services.
]]

local SettingsSchema = {}

export type Def = {
	name: string,
	label: string,
	kind: string, -- "toggle" | "choice"
	default: any,
	choices: { string }?,
}

SettingsSchema.Definitions = {
	{ name = "CameraShake", label = "Camera shake", kind = "toggle", default = true },
	{ name = "SpeedEffects", label = "Speed zoom effects", kind = "toggle", default = true },
	{ name = "UiSize", label = "Screen text size", kind = "choice", default = "Normal", choices = { "Small", "Normal", "Large" } },
	{ name = "KeyHints", label = "Show control hints", kind = "toggle", default = true },
} :: { Def }

local byName: { [string]: Def } = {}
for _, def in SettingsSchema.Definitions do
	byName[def.name] = def
end

function SettingsSchema.get(name: string): Def?
	return byName[name]
end

-- Is `value` allowed for setting `name`?
function SettingsSchema.isValid(name: string, value: any): boolean
	local def = byName[name]
	if not def then
		return false
	end
	if def.kind == "toggle" then
		return type(value) == "boolean"
	end
	return type(value) == "string" and def.choices ~= nil and table.find(def.choices, value) ~= nil
end

-- Keep only known settings with valid values; fill the rest with defaults.
function SettingsSchema.sanitize(raw: any): { [string]: any }
	local out = {}
	for _, def in SettingsSchema.Definitions do
		local value = if type(raw) == "table" then raw[def.name] else nil
		out[def.name] = if SettingsSchema.isValid(def.name, value) then value else def.default
	end
	return out
end

return SettingsSchema
