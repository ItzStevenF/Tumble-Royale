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
	  botVia          optional function(fromLocal, toLocal) -> Vector3?
	                  giving bots a waypoint (e.g. a bridge) between two
	                  places that aren't connected in a straight line

	Each contestant gets the attributes Collected and CollectGoal for the
	HUD hint. Stars live in a Folder named "Collectibles" in the map model,
	so bots see them the same way players do (BotService collect plan).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CollectLogic = require(ReplicatedStorage.Shared.CollectLogic)

local TICK = 0.1
local STAR_COLOR = Color3.fromRGB(255, 220, 70)
local HOVER = 2 -- star centre this far above the ground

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
	self.spots = def.collectSpots or { { 0, 0, 0 } }
	self.goal = def.collectGoal or 8
	self.atOnce = math.min(def.collectAtOnce or 10, #self.spots)
	self.respawn = def.collectRespawn or 2
	self.active = {} :: { [any]: boolean }
	self.score = {} :: { [any]: number }
	self.done = {} :: { any }
	self.doneSet = {} :: { [any]: boolean }
	self.busy = {} :: { [number]: boolean }
	self.items = {} :: { [number]: BasePart } -- spot index -> star
	self.pending = {} :: { { at: number, avoid: number } } -- stars to bring back
	self.sinceTick = 0
	self.spin = 0
	for _, player in ctx.contestants do
		self.active[player] = true
		self.score[player] = 0
	end
	local folder = Instance.new("Folder")
	folder.Name = "Collectibles"
	folder.Parent = ctx.map.model
	self.folder = folder
	return self
end

function Collect:spotPosition(index: number): Vector3
	local s = self.spots[index]
	return self.ctx.map.origin + Vector3.new(s[1], s[2] + HOVER, s[3])
end

function Collect:spawnStar(avoid: number?)
	local index = CollectLogic.pickSpot(#self.spots, self.busy, avoid, math.random)
	if not index then
		return
	end
	self.busy[index] = true
	local star = Instance.new("Part")
	star.Name = "Star"
	star.Shape = Enum.PartType.Ball
	star.Size = Vector3.new(2, 2, 2)
	star.Color = STAR_COLOR
	star.Material = Enum.Material.Neon
	star.Anchored = true
	star.CanCollide = false
	star.CanTouch = false
	star.CanQuery = false
	star.CastShadow = false
	star.Position = self:spotPosition(index)
	star:SetAttribute("Spot", index)
	local light = Instance.new("PointLight")
	light.Color = STAR_COLOR
	light.Range = 8
	light.Brightness = 1.5
	light.Parent = star
	star.Parent = self.folder
	self.items[index] = star
end

function Collect:refreshCounter()
	self.ctx.setCounter(CollectLogic.counterText(#self.done, self.ctx.qualifyTarget))
end

function Collect:start()
	for player in self.active do
		player:SetAttribute("Collected", 0)
		player:SetAttribute("CollectGoal", self.goal)
	end
	for _ = 1, self.atOnce do
		self:spawnStar(nil)
	end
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
	local now = self.ctx.now()

	-- A gentle bob so stars catch the eye (a handful of parts, server-side).
	self.spin += dt
	for index, star in self.items do
		star.Position = self:spotPosition(index) + Vector3.new(0, math.sin(self.spin * 3 + index) * 0.4, 0)
	end

	-- Bring back taken stars.
	for i = #self.pending, 1, -1 do
		local entry = self.pending[i]
		if now >= entry.at then
			table.remove(self.pending, i)
			self:spawnStar(entry.avoid)
		end
	end

	self.sinceTick += dt
	if self.sinceTick < TICK then
		return
	end
	self.sinceTick = 0

	for player in self.active do
		if not self.doneSet[player] then
			local root = rootOf(player)
			if root then
				for index, star in self.items do
					if CollectLogic.inReach(root.Position - star.Position) then
						star:Destroy()
						self.items[index] = nil
						self.busy[index] = nil
						table.insert(self.pending, { at = now + self.respawn, avoid = index })
						local have = self.score[player] + 1
						self.score[player] = have
						player:SetAttribute("Collected", have)
						if have >= self.goal then
							self:finishPlayer(player)
							break
						end
					end
				end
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
	self.folder:Destroy()
	table.clear(self.items)
	table.clear(self.active)
end

return Collect
