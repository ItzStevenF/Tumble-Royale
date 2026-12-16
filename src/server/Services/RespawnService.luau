--[[
	RespawnService
	==============
	Decides what happens when a player falls, and moves players around.

	* Checkpoints: touching a part tagged "Checkpoint" saves it as your
	  respawn point (attribute Order: higher numbers are further along; you
	  never go back to an earlier one). Falling off the map or touching a
	  Hazard puts you back on your checkpoint instead of killing you.
	* No checkpoint (e.g. in the lobby): you respawn normally.
	* A round can install a fall policy (setFallPolicy) that runs first,
	  e.g. survival rounds eliminate you for falling.
	* Teleporter parts (lobby practice pad, "back to lobby" pad) move you
	  when you are not in a round.
	* If your character is reset mid-round, the new one is put back on your
	  checkpoint automatically.

	Every server teleport goes through RespawnService.teleport, which also
	tells the client to clear any dive/stumble state.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchState = require(ReplicatedStorage.Shared.MatchState)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Tags = require(ReplicatedStorage.Shared.Tags)

local CharacterService = require(script.Parent.CharacterService)
local Contestants = require(script.Parent.Parent.Match.Contestants)
local MovementValidator = require(script.Parent.MovementValidator)

local RespawnService = {}

type Checkpoint = { order: number, cframe: CFrame }

local checkpoints: { [Player]: Checkpoint } = {}
local fallPolicy: ((Player, string) -> boolean)? = nil
local teleporterCooldown: { [Player]: number } = {}

local LIFT = Vector3.new(0, 3, 0) -- spawn a little above the surface

-- Player or bot (Match/Contestants) whose character touched a part.
local function playerFromHit(hit: BasePart): any
	return Contestants.fromPart(hit)
end

-- Stand-on point on top of a part, facing the part's flat LookVector.
local function topOf(part: BasePart): CFrame
	local top = part.Position + Vector3.new(0, part.Size.Y / 2, 0)
	local look = Vector3.new(part.CFrame.LookVector.X, 0, part.CFrame.LookVector.Z)
	if look.Magnitude < 0.01 then
		look = Vector3.new(0, 0, -1)
	end
	return CFrame.lookAlong(top, look.Unit)
end

--------------------------------------------------------------------------
-- Public API
--------------------------------------------------------------------------

-- Move a player's character. `cframe` is where their feet should be.
function RespawnService.teleport(player: Player, cframe: CFrame)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (character and root) then
		return
	end
	-- Tell the anti-cheat this move is ours (Phase 10).
	MovementValidator.expectMove(player, cframe.Position)
	character:PivotTo(cframe + LIFT)
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	-- Bots have no client to tell.
	if typeof(player) == "Instance" then
		(Remotes.get("Teleported") :: RemoteEvent):FireClient(player)
	end
end

-- Save a respawn point. Ignored if the player already has a later one,
-- unless `force` is true (round starts always force).
function RespawnService.setCheckpoint(player: Player, cframe: CFrame, order: number?, force: boolean?)
	local newOrder = order or 0
	local current = checkpoints[player]
	if current and not force and current.order > newOrder then
		return
	end
	checkpoints[player] = { order = newOrder, cframe = cframe }
end

function RespawnService.clearCheckpoint(player: Player)
	checkpoints[player] = nil
end

function RespawnService.getCheckpoint(player: Player): CFrame?
	local c = checkpoints[player]
	return c and c.cframe
end

-- A round's own fall rule. Return true if the round handled the fall
-- (e.g. eliminated the player); false to fall back to checkpoints.
-- Pass nil to remove it.
function RespawnService.setFallPolicy(policy: ((Player, string) -> boolean)?)
	fallPolicy = policy
end

function RespawnService.handleFall(player: Player, reason: string)
	if fallPolicy then
		local ok, handled = pcall(fallPolicy, player, reason)
		if not ok then
			warn("[RespawnService] fall policy failed:", handled)
		elseif handled then
			return
		end
	end
	local checkpoint = checkpoints[player]
	if checkpoint then
		RespawnService.teleport(player, checkpoint.cframe)
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Health = 0
	end
end

--------------------------------------------------------------------------
-- Tagged parts
--------------------------------------------------------------------------
local function setupCheckpoint(part: Instance)
	if not part:IsA("BasePart") then
		return
	end
	part.Touched:Connect(function(hit)
		local player = playerFromHit(hit)
		if player then
			RespawnService.setCheckpoint(player, topOf(part), part:GetAttribute("Order") or 0)
		end
	end)
end

local function setupTeleporter(part: Instance)
	if not part:IsA("BasePart") then
		return
	end
	part.Touched:Connect(function(hit)
		local player = playerFromHit(hit)
		if not player or MatchState.isInRound(player) then
			return
		end
		local t = os.clock()
		if teleporterCooldown[player] and t - teleporterCooldown[player] < 1.5 then
			return
		end
		local destination = part:GetAttribute("Destination")
		if typeof(destination) ~= "Vector3" then
			warn("[RespawnService] Teleporter without a Vector3 Destination:", part:GetFullName())
			return
		end
		teleporterCooldown[player] = t
		local target = CFrame.new(destination)
		if part:GetAttribute("SetCheckpoint") then
			RespawnService.setCheckpoint(player, target, 0, true)
		else
			RespawnService.clearCheckpoint(player)
		end
		RespawnService.teleport(player, target)
	end)
end

local function watchTag(tag: string, setup: (Instance) -> ())
	local seen = setmetatable({}, { __mode = "k" }) :: any
	local function handle(instance: Instance)
		if seen[instance] or not instance:IsDescendantOf(workspace) then
			return
		end
		seen[instance] = true
		setup(instance)
	end
	for _, instance in CollectionService:GetTagged(tag) do
		handle(instance)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(handle)
end

--------------------------------------------------------------------------

function RespawnService.init()
	CharacterService.onFall = RespawnService.handleFall
end

function RespawnService.start()
	watchTag(Tags.Checkpoint, setupCheckpoint)
	watchTag(Tags.Teleporter, setupTeleporter)

	local function onPlayerAdded(player: Player)
		player.CharacterAdded:Connect(function(character)
			local checkpoint = checkpoints[player]
			if not checkpoint then
				return
			end
			-- Wait for the character to exist in the world, then move it.
			character:WaitForChild("HumanoidRootPart", 10)
			task.wait()
			if player.Character == character and checkpoints[player] then
				RespawnService.teleport(player, checkpoints[player].cframe)
			end
		end)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		checkpoints[player] = nil
		teleporterCooldown[player] = nil
	end)
end

return RespawnService
