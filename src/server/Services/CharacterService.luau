--[[
	CharacterService
	================
	Prepares every character when it spawns:
	  * puts all its parts in the "Contestants" collision group
	  * turns off Humanoid states this game never uses (climbing ladders,
	    swimming, sitting), so obstacles can't be cheesed with trusses/seats
	  * marks the character with attributes other systems read
	  * kills characters that fall below Config.World.FallKillY

	The CLIENT moves the character (Roblox gives each player network
	ownership of their own character). The server never fights that; it
	only validates (see MovementValidator) and decides outcomes.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

local CharacterService = {}

local CONTESTANTS_GROUP = "Contestants"

local function setGroup(part: Instance)
	if part:IsA("BasePart") then
		part.CollisionGroup = CONTESTANTS_GROUP
	end
end

local function onCharacterAdded(character: Model)
	for _, d in character:GetDescendants() do
		setGroup(d)
	end
	character.DescendantAdded:Connect(setGroup)

	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not humanoid then
		return
	end

	-- These states are also disabled on the client (the owner), which is
	-- the side that actually simulates them. Doing it here too keeps
	-- server-side replicas consistent.
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Swimming, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Seated, false)
	humanoid.UseJumpPower = false
	humanoid.JumpHeight = Config.Movement.JumpHeight
	humanoid.WalkSpeed = Config.Movement.StartSpeed

	character:SetAttribute("Contestant", true)
end

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(onCharacterAdded)
	if player.Character then
		onCharacterAdded(player.Character)
	end
end

-- Lets other server systems find a player's living humanoid.
function CharacterService.getHumanoid(player: Player): Humanoid?
	local character = player.Character
	if not character then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 then
		return humanoid
	end
	return nil
end

function CharacterService.start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end

	-- Fall-off-the-map check (cheap: a few players, 4 times a second).
	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulator += dt
		if accumulator < 0.25 then
			return
		end
		accumulator = 0
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local humanoid = CharacterService.getHumanoid(player)
			if root and humanoid and root.Position.Y < Config.World.FallKillY then
				-- Phase 2+: the round system listens to this attribute and
				-- decides elimination instead of a plain respawn.
				character:SetAttribute("FellOff", true)
				humanoid.Health = 0
			end
		end
	end)
end

return CharacterService
