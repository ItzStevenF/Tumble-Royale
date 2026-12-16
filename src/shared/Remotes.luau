--!strict
--[[
	Remotes
	=======
	One place that declares every RemoteEvent / RemoteFunction.
	The server creates them at startup; clients wait for them.

	Usage:
		local Remotes = require(ReplicatedStorage.Shared.Remotes)
		local knock = Remotes.get("Knockback") -- RemoteEvent

	Never trust data a client sends through these. Validate on the server.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "Remotes"

-- name -> class. Add new remotes here.
local DEFINITIONS: { [string]: string } = {
	-- server -> client: apply a knockback to your own character
	-- args: (velocityChange: Vector3, stunTime: number?)
	Knockback = "RemoteEvent",
	-- server -> client: the server just moved your character (checkpoint
	-- respawn, round start). Clears dive/stumble state. No args.
	Teleported = "RemoteEvent",
	-- server -> all clients: one-off match moments for the HUD feed.
	-- args: (kind: string, data: { [string]: any })
	--   "Qualified"  { name, place }    "Eliminated" { name, place }
	--   "Champion"   { name }           "RoundOver"  { qualified, eliminated }
	--   "ExtraFinal" { count }
	MatchEvent = "RemoteEvent",
	-- client -> server: "I'm watching this player" (userId, 0 = stop).
	-- The server checks the request and moves the player's streaming focus
	-- to the target so the arena loads around them.
	Spectate = "RemoteEvent",
	-- client -> server: join (true) or leave (false) the match queue.
	-- Sets the player's Ready attribute after validation.
	SetReady = "RemoteEvent",
	-- server -> client: your profile changed (coins, XP, items, challenges).
	-- args: (snapshot) - see ProgressionService.snapshot for the shape.
	ProfileUpdate = "RemoteEvent",
	-- server -> client: what you earned from the match that just ended.
	-- args: ({ xp, coins, lines, levelBefore, levelAfter })
	MatchRewards = "RemoteEvent",
	-- client -> server: buy / equip / claim / save settings.
	-- args: (action: string, arg: any) -> { ok: boolean, message: string? }
	ProfileRequest = "RemoteFunction",
	-- client -> server: leaderboard data. -> { allTime = {...}, server = {...} }
	GetLeaderboards = "RemoteFunction",
	-- client -> server: private-server owner changes a match setting.
	-- args: (key: "BotsEnabled" | "BotFillTo", value). Validated on the
	-- server; the result shows up as MatchState attributes.
	MatchSettings = "RemoteEvent",
}

local Remotes = {}

local function getFolder(): Folder
	if RunService:IsServer() then
		local folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
		if not folder then
			folder = Instance.new("Folder")
			folder.Name = FOLDER_NAME
			folder.Parent = ReplicatedStorage
		end
		return folder :: Folder
	end
	return ReplicatedStorage:WaitForChild(FOLDER_NAME) :: Folder
end

-- Server only: create every remote. Safe to call more than once.
function Remotes.init()
	assert(RunService:IsServer(), "Remotes.init is server only")
	local folder = getFolder()
	for name, className in DEFINITIONS do
		if not folder:FindFirstChild(name) then
			local remote = Instance.new(className)
			remote.Name = name
			remote.Parent = folder
		end
	end
end

-- Get a remote by name (waits on the client until the server made it).
function Remotes.get(name: string): Instance
	assert(DEFINITIONS[name], "Unknown remote: " .. name)
	local folder = getFolder()
	if RunService:IsServer() then
		local remote = folder:FindFirstChild(name)
		assert(remote, "Remotes.init() has not run yet")
		return remote
	end
	return folder:WaitForChild(name)
end

return Remotes
