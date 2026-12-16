--[[
	BreakablesService
	=================
	Things that break when a contestant touches them:

	  Crumble        floor tiles. Standing on one makes it shake and change
	                 colour for `Delay` seconds, then it drops away (no
	                 collision, fades out). With `Respawn` > 0 it comes back
	                 after that many seconds. Used by Last Tile.
	  BreakableDoor  doors that burst open when someone runs into them.
	                 Doors WITHOUT the tag are solid. Used by Door Disaster.

	Detection is server-side and does not trust clients: ten times a
	second, for every character, a small box under the feet (tiles) and a
	box around the body (doors) are checked with spatial queries limited
	to tagged parts. This is cheaper and more reliable than Touched on
	hundreds of anchored parts.

	Inside the round arena (workspace.Arena) nothing breaks until the round
	is Playing, so players frozen on tiles during the intro and countdown
	don't drop them. Tiles anywhere else (lobby, practice) always work.

	Tiles and doors are restored automatically when their map is unloaded
	(the whole map model is destroyed), so nothing needs resetting.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local MatchState = require(ReplicatedStorage.Shared.MatchState)
local Tags = require(ReplicatedStorage.Shared.Tags)
local Contestants = require(script.Parent.Parent.Match.Contestants)

local BreakablesService = {}

local cfg = Config.Surfaces

local WARN_COLOR = Color3.fromRGB(255, 90, 60)

-- Tag -> list of parts, kept in sync for OverlapParams include lists.
local tagged: { [string]: { BasePart } } = {}
local params: { [string]: OverlapParams } = {}
local busy: { [BasePart]: boolean } = {}

local function rebuildParams(tag: string)
	local p = params[tag]
	p.FilterDescendantsInstances = tagged[tag]
end

local function track(tag: string)
	tagged[tag] = {}
	local p = OverlapParams.new()
	p.FilterType = Enum.RaycastFilterType.Include
	p.RespectCanCollide = false
	params[tag] = p
	local function add(instance: Instance)
		if instance:IsA("BasePart") then
			table.insert(tagged[tag], instance)
			rebuildParams(tag)
		end
	end
	local function remove(instance: Instance)
		local list = tagged[tag]
		local index = table.find(list, instance :: any)
		if index then
			table.remove(list, index)
			busy[instance :: BasePart] = nil
			rebuildParams(tag)
		end
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(remove)
	for _, instance in CollectionService:GetTagged(tag) do
		add(instance)
	end
end

--------------------------------------------------------------------------
-- Crumble tiles
--------------------------------------------------------------------------
local function crumble(tile: BasePart)
	if busy[tile] then
		return
	end
	busy[tile] = true
	local delay = tile:GetAttribute("Delay") or cfg.Crumble.DefaultDelay
	local respawn = tile:GetAttribute("Respawn") or cfg.Crumble.DefaultRespawn
	local color = tile.Color
	local transparency = tile.Transparency

	task.spawn(function()
		-- Warning: blink toward red.
		local blinks = math.max(2, math.floor(delay / 0.12))
		for i = 1, blinks do
			if not tile.Parent then
				return
			end
			tile.Color = if i % 2 == 1 then WARN_COLOR else color
			task.wait(delay / blinks)
		end
		if not tile.Parent then
			return
		end
		-- Drop: stop colliding, fade out.
		tile.CanCollide = false
		tile.CanQuery = false
		TweenService:Create(tile, TweenInfo.new(0.35), { Transparency = 1 }):Play()
		if respawn and respawn > 0 then
			task.wait(respawn)
			if not tile.Parent then
				return
			end
			tile.Color = color
			tile.Transparency = transparency
			tile.CanCollide = true
			tile.CanQuery = true
			busy[tile] = nil
		end
	end)
end

--------------------------------------------------------------------------
-- Breakable doors
--------------------------------------------------------------------------
local function burst(door: BasePart, from: Vector3)
	if busy[door] then
		return
	end
	busy[door] = true
	door.CanCollide = false
	door.CanQuery = false
	-- Fly away from whoever hit it (mostly forward, a bit up).
	local away = door.Position - from
	away = Vector3.new(away.X, 0, away.Z)
	if away.Magnitude < 0.1 then
		away = door.CFrame.LookVector
	end
	away = away.Unit
	door.Anchored = false
	door.AssemblyLinearVelocity = away * cfg.BreakableDoor.BurstSpeed + Vector3.yAxis * 18
	door.AssemblyAngularVelocity = Vector3.new(math.random() * 6 - 3, 0, math.random() * 6 - 3)
	TweenService:Create(door, TweenInfo.new(cfg.BreakableDoor.FadeTime), { Transparency = 1 }):Play()
	task.delay(cfg.BreakableDoor.FadeTime + 0.1, function()
		if door.Parent then
			door:Destroy()
		end
	end)
end

--------------------------------------------------------------------------

local FEET_BOX = Vector3.new(2.6, 1.2, 2.6)
local BODY_BOX = Vector3.new(4.2, 5, 4.2)

-- False while a round arena exists but the round has not started.
local function arenaLive(): boolean
	return MatchState.getFolder():GetAttribute("Phase") == MatchState.Phase.Playing
end

local function allowed(part: BasePart, live: boolean): boolean
	if live then
		return true
	end
	local arena = workspace:FindFirstChild("Arena")
	return not (arena and part:IsDescendantOf(arena))
end

local function scan()
	local hasTiles = #tagged[Tags.Crumble] > 0
	local hasDoors = #tagged[Tags.BreakableDoor] > 0
	if not hasTiles and not hasDoors then
		return
	end
	local live = arenaLive()
	for _, player in Contestants.all() do -- players and bots
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if root and humanoid and humanoid.Health > 0 then
			if hasTiles then
				-- Feet are about HipHeight + half the root's height below its centre.
				local down = humanoid.HipHeight + root.Size.Y / 2 + 0.3
				local box = CFrame.new(root.Position - Vector3.new(0, down, 0))
				for _, part in workspace:GetPartBoundsInBox(box, FEET_BOX, params[Tags.Crumble]) do
					if allowed(part, live) then
						crumble(part)
					end
				end
			end
			if hasDoors then
				for _, part in workspace:GetPartBoundsInBox(root.CFrame, BODY_BOX, params[Tags.BreakableDoor]) do
					if allowed(part, live) then
						burst(part, root.Position)
					end
				end
			end
		end
	end
end

function BreakablesService.init()
	track(Tags.Crumble)
	track(Tags.BreakableDoor)
end

function BreakablesService.start()
	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulator += dt
		if accumulator < cfg.Crumble.CheckInterval then
			return
		end
		accumulator = 0
		scan()
	end)
end

return BreakablesService
