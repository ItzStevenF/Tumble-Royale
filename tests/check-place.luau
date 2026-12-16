--[[
	Checks the built place file (run `rojo build -o build/TumbleRoyale.rbxl` first):
	  * every expected script/module exists in the right service
	  * every script's source compiles as Luau
	  * every require(...) of an instance path (script.Parent.X,
	    ReplicatedStorage.Shared.Y, Controllers.Z, ...) points at a
	    ModuleScript that exists in the built place
	From the repo root:  lune run tests/check-place
]]

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local PLACE = "build/TumbleRoyale.rbxl"
if not fs.isFile(PLACE) then
	print("Missing " .. PLACE .. ". Run: rojo build -o " .. PLACE)
	process.exit(1)
end

local game = roblox.deserializePlace(fs.readFile(PLACE))
local failures = 0

local function fail(msg: string)
	failures += 1
	print("FAIL  " .. msg)
end

local function find(path: string): any
	local node = game
	for segment in string.gmatch(path, "[^%.]+") do
		local child = node:FindFirstChild(segment)
		if not child then
			return nil
		end
		node = child
	end
	return node
end

local EXPECTED = {
	{ "ServerScriptService.Server", "Script" },
	{ "ServerScriptService.Server.Services.WorldService", "ModuleScript" },
	{ "ServerScriptService.Server.Services.CharacterService", "ModuleScript" },
	{ "ServerScriptService.Server.Services.SurfaceService", "ModuleScript" },
	{ "ServerScriptService.Server.Services.MovementValidator", "ModuleScript" },
	{ "ServerScriptService.Server.Services.TestArenaBuilder", "ModuleScript" },
	{ "StarterPlayer.StarterPlayerScripts.Client", "LocalScript" },
	{ "StarterPlayer.StarterPlayerScripts.Client.Controllers.MovementController", "ModuleScript" },
	{ "StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController", "ModuleScript" },
	{ "StarterPlayer.StarterPlayerScripts.Client.Controllers.InputController", "ModuleScript" },
	{ "StarterPlayer.StarterPlayerScripts.Client.Controllers.SurfaceEffects", "ModuleScript" },
	{ "StarterPlayer.StarterPlayerScripts.Client.Controllers.DebugHud", "ModuleScript" },
	{ "ReplicatedStorage.Shared.Config", "ModuleScript" },
	{ "ReplicatedStorage.Shared.MovementStateMachine", "ModuleScript" },
	{ "ReplicatedStorage.Shared.Remotes", "ModuleScript" },
	{ "ReplicatedStorage.Shared.Tags", "ModuleScript" },
}

-- Extra expectations added by later phases live in tests/expected-instances.luau
if fs.isFile("tests/expected-instances.luau") then
	local extra = luau.load(fs.readFile("tests/expected-instances.luau"))()
	for _, e in extra do
		table.insert(EXPECTED, e)
	end
end

for _, e in EXPECTED do
	local inst = find(e[1])
	if not inst then
		fail("missing " .. e[1])
	elseif inst.ClassName ~= e[2] then
		fail(e[1] .. " is " .. inst.ClassName .. ", expected " .. e[2])
	end
end

local scripts = 0
for _, inst in game:GetDescendants() do
	if inst:IsA("LuaSourceContainer") then
		scripts += 1
		local ok, err = pcall(luau.compile, inst.Source)
		if not ok then
			fail("compile error in " .. inst:GetFullName() .. ": " .. tostring(err))
		end
	end
end

--------------------------------------------------------------------------
-- require() path check
-- Follows simple instance paths statically. Anything it can't follow
-- (computed names, variables from function calls) is skipped, not failed.
--------------------------------------------------------------------------
local requiresChecked = 0

local function resolvePath(expr: string, scriptInst: any, aliases: { [string]: any }): (any, boolean)
	expr = string.gsub(expr, "%s+", "")
	local base, rest = string.match(expr, "^([%a_][%w_]*)(.*)$")
	if not base then
		return nil, false
	end
	local node
	if base == "script" then
		node = scriptInst
	elseif base == "game" then
		node = game
	elseif aliases[base] ~= nil then
		node = aliases[base]
	else
		return nil, false -- unknown base: skip
	end
	while rest ~= "" do
		local name, after = string.match(rest, "^%.([%a_][%w_]*)(.*)$")
		if not name then
			name, after = string.match(rest, '^:WaitForChild%("([^"]+)"[^%)]*%)(.*)$')
		end
		if not name then
			name, after = string.match(rest, '^:FindFirstChild%("([^"]+)"%)(.*)$')
		end
		if not name then
			name, after = string.match(rest, '^:GetService%("([^"]+)"%)(.*)$')
		end
		if not name then
			return nil, false -- something we don't model: skip
		end
		if name == "Parent" then
			node = node.Parent
		else
			node = node:FindFirstChild(name)
		end
		if node == nil then
			return nil, true -- followed the path and it broke
		end
		rest = after
	end
	return node, true
end

-- Returns the argument text of every require( ... ) with balanced parens.
local function requireArgs(source: string): { string }
	local out = {}
	local start = 1
	while true do
		local s, e = string.find(source, "require%(", start)
		if not s then
			break
		end
		local depth = 1
		local i = e + 1
		while i <= #source and depth > 0 do
			local c = string.sub(source, i, i)
			if c == "(" then
				depth += 1
			elseif c == ")" then
				depth -= 1
			end
			i += 1
		end
		table.insert(out, string.sub(source, e + 1, i - 2))
		start = i
	end
	return out
end

for _, inst in game:GetDescendants() do
	if inst:IsA("LuaSourceContainer") then
		local source = inst.Source
		local aliases = {}
		-- local Name = <instance path>   (not a require)
		for name, rhs in string.gmatch(source, "\n%s*local%s+([%a_][%w_]*)%s*=%s*([^\n]+)") do
			if not string.find(rhs, "require%(") then
				local node, followed = resolvePath(rhs, inst, aliases)
				if followed and node then
					aliases[name] = node
				end
			end
		end
		for _, arg in requireArgs(source) do
			if not string.find(arg, '^%s*["@]') then
				local node, followed = resolvePath(arg, inst, aliases)
				if followed then
					requiresChecked += 1
					if not node then
						fail("require path not found in " .. inst:GetFullName() .. ": " .. arg)
					elseif not node:IsA("ModuleScript") then
						fail("require target is not a ModuleScript in " .. inst:GetFullName() .. ": " .. arg)
					end
				end
			end
		end
	end
end

print(string.format("%d scripts checked, %d require paths followed, %d expected instances, %d failures", scripts, requiresChecked, #EXPECTED, failures))
process.exit(if failures > 0 then 1 else 0)
