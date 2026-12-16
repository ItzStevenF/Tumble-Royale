--[[
	Contestants (server)
	====================
	A match is played by contestants: real Players and AI bots (Bots/Bot).
	A Bot has the parts of the Player API the match code uses (Name,
	DisplayName, UserId, Character, SetAttribute, GetAttribute,
	GetAttributeChangedSignal, CharacterAdded), so MatchService, the game
	modes and the map hooks treat both the same way.

	Use this module wherever code used to ask the Players service:
	  Contestants.all()              players + live bots
	  Contestants.fromCharacter(m)   who owns this character model?
	  Contestants.byUserId(id)       bots have negative ids
	  Contestants.isBot(x)
	  Contestants.isPresent(x)       still in the server?
	Code that is only for real people (saving, rewards, remotes) must
	skip bots: `if Contestants.isBot(x) then continue end`.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BotDirectory = require(ReplicatedStorage.Shared.BotDirectory)

local Contestants = {}

local bots: { any } = {}

function Contestants.isBot(x: any): boolean
	return type(x) == "table" and x.IsBot == true
end

function Contestants.isPresent(x: any): boolean
	return BotDirectory.isPresent(x)
end

function Contestants.addBot(bot: any)
	if not table.find(bots, bot) then
		table.insert(bots, bot)
	end
end

function Contestants.removeBot(bot: any)
	local i = table.find(bots, bot)
	if i then
		table.remove(bots, i)
	end
end

function Contestants.bots(): { any }
	return table.clone(bots)
end

function Contestants.all(): { any }
	local list: { any } = Players:GetPlayers()
	for _, bot in bots do
		table.insert(list, bot)
	end
	return list
end

function Contestants.fromCharacter(model: Instance?): any
	if not model or not model:IsA("Model") then
		return nil
	end
	local player = Players:GetPlayerFromCharacter(model)
	if player then
		return player
	end
	for _, bot in bots do
		if bot.Character == model then
			return bot
		end
	end
	return nil
end

-- Owner of a part that belongs to a character (hit from Touched).
function Contestants.fromPart(part: Instance): any
	local model = part:FindFirstAncestorOfClass("Model")
	-- Accessories/hats are nested Models: walk up to the character.
	while model do
		local owner = Contestants.fromCharacter(model)
		if owner then
			return owner
		end
		model = model:FindFirstAncestorOfClass("Model")
	end
	return nil
end

function Contestants.byUserId(userId: number): any
	if userId > 0 then
		return Players:GetPlayerByUserId(userId)
	end
	for _, bot in bots do
		if bot.UserId == userId then
			return bot
		end
	end
	return nil
end

return Contestants
