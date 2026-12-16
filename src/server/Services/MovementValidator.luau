--[[
	MovementValidator
	=================
	Each client simulates its own character (Roblox network ownership), so a
	cheat could speed it up or teleport it (for example straight onto a
	finish line). Four times a second this service samples every player's
	character and asks Shared/MovementCheck whether the move was believable.

	  teleport / speeding  -> the character is put back where it last moved
	                          normally (Config.Validation.Enforce), the
	                          player's client is told (Teleported remote)
	                          and a strike is logged. At KickStrikes strikes
	                          the player is kicked (off by default).

	Server moves are not cheating: RespawnService.teleport (respawns, round
	starts, teleport pads, the podium) calls MovementValidator.expectMove
	first, which opens a short grace window.

	Race finishes ask `isTrusted(player)` before qualifying someone: a
	player with a strike in the last few seconds can't finish until they
	have moved normally again.

	Bots are server-owned and never checked.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local MovementCheck = require(ReplicatedStorage.Shared.MovementCheck)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local MovementValidator = {}

local cfg = Config.Validation
local TRUST_DELAY = 3 -- seconds after a strike before a finish counts

type Entry = { state: MovementCheck.State, root: BasePart?, lastStrike: number }
local entries: { [Player]: Entry } = {}

-- Strike counts per player this session (for the debug log / later use).
MovementValidator.flagged = {} :: { [Player]: number }

local function entryFor(player: Player): Entry
	local entry = entries[player]
	if not entry then
		entry = { state = MovementCheck.newState(), root = nil, lastStrike = -math.huge }
		entries[player] = entry
	end
	return entry
end

-- Call just before the server moves a player's character to `target`.
function MovementValidator.expectMove(player: any, target: Vector3)
	if typeof(player) ~= "Instance" then
		return -- bots
	end
	MovementCheck.expectMove(entryFor(player).state, os.clock(), cfg, target)
end

-- False for a few seconds after a strike.
function MovementValidator.isTrusted(player: any): boolean
	if typeof(player) ~= "Instance" then
		return true
	end
	local entry = entries[player]
	return not entry or os.clock() - entry.lastStrike >= TRUST_DELAY
end

local function pullBack(player: Player, root: BasePart, to: Vector3)
	local character = root.Parent
	if not (character and character:IsA("Model")) then
		return
	end
	-- Keep the current height and facing; only undo the horizontal move.
	local here = root.Position
	local target = Vector3.new(to.X, math.max(here.Y, to.Y), to.Z)
	character:PivotTo(character:GetPivot() + (target - here))
	root.AssemblyLinearVelocity = Vector3.zero
	;(Remotes.get("Teleported") :: RemoteEvent):FireClient(player)
end

local function check(player: Player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local entry = entryFor(player)
	if root ~= entry.root then
		-- New character (respawn): start fresh.
		entry.root = root
		MovementCheck.reset(entry.state)
	end
	if not root then
		return
	end
	local now = os.clock()
	local verdict, speed = MovementCheck.step(entry.state, root.Position, now, cfg)
	if verdict ~= "teleport" and verdict ~= "speeding" then
		return
	end
	entry.lastStrike = now
	MovementValidator.flagged[player] = (MovementValidator.flagged[player] or 0) + 1
	warn(
		string.format(
			"[MovementValidator] %s: %s at %.0f studs/s (strikes %d)%s",
			player.Name,
			verdict,
			speed,
			entry.state.strikes,
			if cfg.Enforce then ", pulled back" else ", logged only"
		)
	)
	if cfg.Enforce and entry.state.lastGood then
		-- MovementCheck already measures the next sample from lastGood.
		pullBack(player, root, entry.state.lastGood)
	end
	if cfg.KickStrikes > 0 and entry.state.strikes >= cfg.KickStrikes then
		player:Kick(cfg.KickMessage)
	end
end

function MovementValidator.start()
	Players.PlayerRemoving:Connect(function(player)
		entries[player] = nil
		MovementValidator.flagged[player] = nil
	end)
	while true do
		task.wait(cfg.CheckInterval)
		for _, player in Players:GetPlayers() do
			local ok, err = pcall(check, player)
			if not ok then
				warn("[MovementValidator] check failed:", err)
			end
		end
	end
end

return MovementValidator
