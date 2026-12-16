--[[
	MovementValidator
	=================
	Each client simulates its own character (Roblox network ownership), so a
	cheater could change their speed. This service watches every character's
	horizontal speed from the server's point of view.

	Phase 1: LOG ONLY. Moving obstacles, bounce pads and knockbacks create
	legitimate speed spikes, so enforcement needs real playtest data first.
	Phase 10 (security) turns this into enforcement (rubber-band / kick),
	with thresholds tuned from these logs.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local MovementValidator = {}

local cfg = Config.Validation
local overSince: { [Player]: number } = {}
local lastPosition: { [Player]: Vector3 } = {}

-- Exposed for later phases / tests.
MovementValidator.flagged = {} :: { [Player]: number }

local function check(player: Player, dt: number)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		lastPosition[player] = nil
		overSince[player] = nil
		return
	end
	local pos = root.Position
	local last = lastPosition[player]
	lastPosition[player] = pos
	if not last then
		return
	end
	local flat = Vector3.new(pos.X - last.X, 0, pos.Z - last.Z)
	local speed = flat.Magnitude / dt
	-- Ignore teleports (respawn, round start): far too fast to be movement.
	if speed > cfg.SuspiciousSpeed * 6 then
		overSince[player] = nil
		return
	end
	local now = os.clock()
	if speed > cfg.SuspiciousSpeed then
		overSince[player] = overSince[player] or now
		if now - overSince[player] >= cfg.SustainTime then
			MovementValidator.flagged[player] = (MovementValidator.flagged[player] or 0) + 1
			warn(
				string.format(
					"[MovementValidator] %s sustained %.1f studs/s (limit %d). Logged only.",
					player.Name,
					speed,
					cfg.SuspiciousSpeed
				)
			)
			overSince[player] = now
		end
	else
		overSince[player] = nil
	end
end

function MovementValidator.start()
	Players.PlayerRemoving:Connect(function(player)
		overSince[player] = nil
		lastPosition[player] = nil
		MovementValidator.flagged[player] = nil
	end)
	while true do
		local dt = task.wait(cfg.CheckInterval)
		for _, player in Players:GetPlayers() do
			check(player, dt)
		end
	end
end

return MovementValidator
