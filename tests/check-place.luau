--[[
	Checks the built place file (run `rojo build -o build/TumbleRoyale.rbxl` first):
	  * every expected script/module exists in the right service
	  * every script's source compiles as Luau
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

print(string.format("%d scripts checked, %d expected instances, %d failures", scripts, #EXPECTED, failures))
process.exit(if failures > 0 then 1 else 0)
