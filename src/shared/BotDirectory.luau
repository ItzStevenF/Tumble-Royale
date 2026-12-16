--[[
	BotDirectory (shared)
	=====================
	AI contestants are not Players, so the client can't find them through
	the Players service. The server publishes each bot as a Folder in
	ReplicatedStorage.Bots:

	  Bots/Bot3            Folder, attributes DisplayName, UserId (negative)
	                       and every match attribute (Status, MatchPlace...)
	    Character          ObjectValue -> the bot's character Model

	Client code that lists contestants (spectating, the victory cam) uses
	`BotDirectory.views()` to get light read-only stand-ins that look like
	a Player for the bits it needs: DisplayName, UserId, Character,
	GetAttribute. `BotDirectory.isPresent(x)` works for players and views.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BotDirectory = {}

BotDirectory.FolderName = "Bots"

function BotDirectory.getFolder(): Folder
	local folder = ReplicatedStorage:FindFirstChild(BotDirectory.FolderName)
	if not folder and not RunService:IsServer() then
		-- Clients wait for the server's folder (never make their own).
		return ReplicatedStorage:WaitForChild(BotDirectory.FolderName) :: Folder
	end
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = BotDirectory.FolderName
		folder.Parent = ReplicatedStorage
	end
	return folder :: Folder
end

export type View = {
	IsBot: boolean,
	DisplayName: string,
	UserId: number,
	Character: Model?,
	folder: Folder,
	GetAttribute: (View, string) -> any,
}

local views: { [Folder]: any } = setmetatable({}, { __mode = "k" }) :: any

local ViewMeta = {}
ViewMeta.__index = function(self, key)
	local folder: Folder = rawget(self, "folder")
	if key == "DisplayName" then
		return folder:GetAttribute("DisplayName") or folder.Name
	elseif key == "UserId" then
		return folder:GetAttribute("UserId") or 0
	elseif key == "Character" then
		local value = folder:FindFirstChild("Character") :: ObjectValue?
		local model = value and value.Value
		return if model and model:IsA("Model") then model else nil
	elseif key == "GetAttribute" then
		return function(_, name: string)
			return folder:GetAttribute(name)
		end
	elseif key == "GetAttributeChangedSignal" then
		return function(_, name: string)
			return folder:GetAttributeChangedSignal(name)
		end
	end
	return nil
end

function BotDirectory.view(folder: Folder): View
	local v = views[folder]
	if not v then
		v = setmetatable({ IsBot = true, folder = folder }, ViewMeta)
		views[folder] = v
	end
	return v
end

-- Read-only stand-ins for every published bot.
function BotDirectory.views(): { View }
	local list = {}
	for _, child in BotDirectory.getFolder():GetChildren() do
		if child:IsA("Folder") then
			table.insert(list, BotDirectory.view(child))
		end
	end
	return list
end

-- Players plus bot views (client side).
function BotDirectory.everyone(): { any }
	local list: { any } = Players:GetPlayers()
	for _, v in BotDirectory.views() do
		table.insert(list, v)
	end
	return list
end

-- Still in the game? Works for a Player, a bot view or a server Bot.
function BotDirectory.isPresent(x: any): boolean
	if typeof(x) == "Instance" then
		return x.Parent == Players
	end
	if type(x) == "table" then
		local folder = rawget(x, "folder")
		return folder ~= nil and folder.Parent == BotDirectory.getFolder()
	end
	return false
end

return BotDirectory
