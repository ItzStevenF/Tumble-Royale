--[[
	Collection mode
	===============
	Glowing stars appear around the arena. Run into one to grab it; it pops
	up again somewhere else a moment later. Grab `collectGoal` stars to
	qualify. If the timer runs out, the remaining places go to whoever has
	the most stars (nobody qualifies with zero). Falls respawn you and you
	keep your stars.

	Map definition fields (see Maps/StarCatcher.luau):
	  collectSpots    list of { x, y, z } offsets from the map origin where
	                  a star can appear (y = the ground's top there)
	  collectGoal     stars needed to qualify (default 8)
	  collectAtOnce   stars on the map at the same time (default 10)
	  collectRespawn  seconds before a taken star reappears (default 2)
	  collectColor    optional Color3 for the pick-ups (default gold)
	  collectName     optional part name for the pick-ups (default "Star")
	  botVia          optional function(fromLocal, toLocal) -> Vector3?
	                  giving bots a waypoint (e.g. a bridge) between two
	                  places that aren't connected in a straight line

	Each contestant gets the attributes Collected and CollectGoal for the
	HUD hint. The stars themselves (spawning, bobbing, grabbing) are a
	StarField (Util/StarField.luau), which keeps them in a Folder named
	"Collectibles" in the map model so bots see them the same way players
	do (BotService collect plan).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CollectLogic = require(ReplicatedStorage.Shared.CollectLogic)

local StarField = require(script.Parent.Parent.Util.StarField)

local Collect = {}
Collect.id = "Collect"
Collect.displayName = "Collection"
Collect.objective = "Grab the glowing stars! The first {n} to fill up qualify."
Collect.__index = Collect

local function rootOf(player): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

function Collect.new(ctx)
	local self = setmetatable({}, Collect)
	local def = ctx.map.def
	self.ctx = ctx
	self.goal = def.collectGoal or 8
	self.active = {} :: { [any]: boolean }
	self.score = {} :: { [any]: number }
	self.done = {} :: { any }
	self.doneSet = {} :: { [any]: boolean }
	for _, player in ctx.contestants do
		self.active[player] = true
		self.score[player] = 0
	end
	self.field = StarField.new(ctx.map.model, ctx.map.origin, def.collectSpots or {}, {
		atOnce = def.collectAtOnce or 10,
		respawn = def.collectRespawn or 2,
		color = def.collectColor,
		name = def.collectName,
	})
	return self
end

function Collect:refreshCounter()
	self.ctx.setCounter(CollectLogic.counterText(#self.done, self.ctx.qualifyTarget))
end

function Collect:start()
	for player in self.active do
		player:SetAttribute("Collected", 0)
		player:SetAttribute("CollectGoal", self.goal)
	end
	self.field:start()
	self:refreshCounter()
end

function Collect:finishPlayer(player)
	if self.doneSet[player] or #self.done >= self.ctx.qualifyTarget then
		return
	end
	self.doneSet[player] = true
	table.insert(self.done, player)
	self.ctx.qualify(player)
	self:refreshCounter()
end

function Collect:update(dt: number)
	-- Everyone still collecting, by where they are.
	local roots = {}
	for player in self.active do
		if not self.doneSet[player] then
			local root = rootOf(player)
			if root then
				roots[player] = root.Position
			end
		end
	end
	for _, player in self.field:update(dt, self.ctx.now(), roots) do
		if self.active[player] and not self.doneSet[player] then
			local have = (self.score[player] or 0) + 1
			self.score[player] = have
			player:SetAttribute("Collected", have)
			if have >= self.goal then
				self:finishPlayer(player)
			end
		end
	end
end

function Collect:isOver(): boolean
	if #self.done >= self.ctx.qualifyTarget then
		return true
	end
	for player in self.active do
		if not self.doneSet[player] then
			return false
		end
	end
	return true
end

function Collect:timeUp()
	local entries = {}
	for _, player in self.ctx.contestants do
		if self.active[player] and not self.doneSet[player] then
			table.insert(entries, { key = player, score = self.score[player] or 0 })
		end
	end
	for _, player in CollectLogic.fill(entries, self.ctx.qualifyTarget - #self.done) do
		self:finishPlayer(player)
	end
end

function Collect:onPlayerRemoved(player)
	self.active[player] = nil
end

function Collect:onFall(_player, _reason: string): boolean
	return false -- respawn at a spawn spot, keep your stars
end

function Collect:getResults(): ({ any }, { any })
	local qualified, eliminated = {}, {}
	for _, player in self.done do
		if self.active[player] then
			table.insert(qualified, player)
		end
	end
	for player in self.active do
		if not self.doneSet[player] then
			table.insert(eliminated, player)
		end
	end
	return qualified, eliminated
end

function Collect:cleanup()
	for player in self.score do
		player:SetAttribute("Collected", nil)
		player:SetAttribute("CollectGoal", nil)
	end
	self.field:destroy()
	table.clear(self.active)
end

return Collect
