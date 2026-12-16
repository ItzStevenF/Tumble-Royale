--[[
	Bot (server)
	============
	One AI contestant. Looks enough like a Player for the match code (see
	Match/Contestants): Name, DisplayName, UserId (negative), Character,
	SetAttribute / GetAttribute / GetAttributeChangedSignal, CharacterAdded.

	Attributes live on a Folder in ReplicatedStorage.Bots so clients can
	see the bot's status and spectate it (Shared/BotDirectory).

	The character is a standard R15 rig made with
	Players:CreateHumanoidModelFromDescription, dressed by
	AppearanceService with random cosmetics, owned by the server, and
	moved by its BotBrain. It walks and jumps with the Humanoid, never
	teleports (except the same checkpoint respawns players get).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BotDirectory = require(ReplicatedStorage.Shared.BotDirectory)
local BotLogic = require(ReplicatedStorage.Shared.BotLogic)
local Config = require(ReplicatedStorage.Shared.Config)
local Signal = require(ReplicatedStorage.Shared.Signal)

local Bot = {}
Bot.__index = Bot

export type Bot = typeof(setmetatable(
	{} :: {
		IsBot: boolean,
		Name: string,
		DisplayName: string,
		UserId: number,
		Character: Model?,
		folder: Folder,
		profile: BotLogic.Profile,
		equipped: { [string]: string },
		CharacterAdded: any,
		alive: boolean,
	},
	Bot
))

local function charactersFolder(): Folder
	local folder = workspace:FindFirstChild("BotCharacters")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "BotCharacters"
		folder.Parent = workspace
	end
	return folder :: Folder
end

function Bot.new(id: number, name: string, profile: BotLogic.Profile, equipped: { [string]: string }): Bot
	local folder = Instance.new("Folder")
	folder.Name = "Bot" .. id
	folder:SetAttribute("DisplayName", name)
	folder:SetAttribute("UserId", -id)
	folder:SetAttribute("Skill", math.floor(profile.skill * 100))
	local value = Instance.new("ObjectValue")
	value.Name = "Character"
	value.Parent = folder
	folder.Parent = BotDirectory.getFolder()

	local self = setmetatable({
		IsBot = true,
		Name = name,
		DisplayName = name,
		UserId = -id,
		Character = nil,
		folder = folder,
		profile = profile,
		equipped = equipped,
		CharacterAdded = Signal.new(),
		alive = true,
	}, Bot)
	return self
end

-- Player-like attribute API -------------------------------------------------
function Bot.SetAttribute(self: Bot, name: string, value: any)
	self.folder:SetAttribute(name, value)
end

function Bot.GetAttribute(self: Bot, name: string): any
	return self.folder:GetAttribute(name)
end

function Bot.GetAttributeChangedSignal(self: Bot, name: string): RBXScriptSignal
	return self.folder:GetAttributeChangedSignal(name)
end

function Bot.IsA(_self: Bot, className: string): boolean
	return className == "Bot"
end

-- Character ------------------------------------------------------------------

-- Build a fresh character standing at `cframe` (feet position). Yields
-- briefly (rig creation). Returns nil if the rig couldn't be made.
function Bot.spawn(self: Bot, cframe: CFrame): Model?
	if not self.alive then
		return nil
	end
	local old = self.Character
	if old then
		old:Destroy()
	end
	local ok, model = pcall(function()
		local description = Instance.new("HumanoidDescription")
		return Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
	end)
	if not ok or not model then
		warn("[Bot] couldn't build a character:", model)
		return nil
	end
	local character = model :: Model
	character.Name = self.DisplayName
	-- BotBody plays the animations; a default Animate script would fight it.
	local animate = character:FindFirstChild("Animate")
	if animate then
		animate:Destroy()
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (humanoid and root) then
		character:Destroy()
		return nil
	end
	humanoid.DisplayName = self.DisplayName
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
	humanoid.WalkSpeed = Config.Movement.MaxSpeed * self.profile.speedFactor
	character:PivotTo(cframe + Vector3.new(0, 3, 0))
	character.Parent = charactersFolder()
	pcall(function()
		root:SetNetworkOwner(nil) -- the server simulates bots
	end)
	if self:GetAttribute("Frozen") then
		root.Anchored = true
	end
	self.Character = character
	;(self.folder:FindFirstChild("Character") :: ObjectValue).Value = character
	self.CharacterAdded:Fire(character)
	return character
end

function Bot.destroy(self: Bot)
	self.alive = false
	if self.Character then
		self.Character:Destroy()
		self.Character = nil
	end
	self.CharacterAdded:DisconnectAll()
	self.folder:Destroy()
end

return Bot
