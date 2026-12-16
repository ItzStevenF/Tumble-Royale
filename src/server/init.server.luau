--[[
	Server entry point
	==================
	Lives in ServerScriptService.Server (see default.project.json).
	Starts every service in a fixed order. Each service is a ModuleScript
	that returns a table with an optional `init()` (set up, no yielding)
	and optional `start()` (may connect events / spawn loops).

	To add a service: create src/server/Services/MyService.luau and add its
	name to SERVICE_ORDER below.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)

local Services = script:WaitForChild("Services")

-- Order matters: WorldService first (gravity, collision groups), then
-- systems that rely on it.
local SERVICE_ORDER = {
	"WorldService",
	"CharacterService",
	"RespawnService", -- takes over CharacterService.onFall
	"SurfaceService",
	"BreakablesService", -- Crumble tiles, BreakableDoor
	"MovementValidator",
	"LobbyBuilder",
	"TestArenaBuilder",
	"CelebrationService", -- crowns, confetti, knock-out puffs
	"SpectateService",
	"ReadyService", -- match queue (PLAY button)
	"DataService", -- saved player data (DataStores)
	"AppearanceService", -- colours, hats, trails
	"InventoryService", -- buy / equip / claim / settings requests
	"LeaderboardService",
	"MatchmakingService", -- private servers, bot fill settings
	"BotService", -- AI contestants (thinks on Heartbeat)
	"MatchService", -- start() runs the match loop forever
	"ProgressionService", -- XP, coins, stats (listens to MatchService)
	"PerfService", -- server FPS / awake parts for the debug overlay
}

Remotes.init()

local loaded = {}
for _, name in SERVICE_ORDER do
	local module = Services:FindFirstChild(name)
	assert(module, "Missing server service: " .. name)
	local service = require(module)
	loaded[name] = service
	if service.init then
		service.init()
	end
end

for _, name in SERVICE_ORDER do
	local service = loaded[name]
	if service.start then
		task.spawn(service.start)
	end
end

print("[TumbleRoyale] Server started")
