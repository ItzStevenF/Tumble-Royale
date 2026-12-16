--[[
	Crown mode
	==========
	A glowing gold circle (the crown zone) sits on the map and hops to a new
	spot every `crownMoveEvery` seconds, flashing for a few seconds first.
	Standing in it builds up your crown time; reach `crownGoal` seconds and
	you qualify. A crowded circle fills more slowly (CrownLogic.rate). If
	the timer runs out, the rest of the places go to whoever has the most
	crown time. Falls respawn you.

	Map definition fields (see Maps/CrownRush.luau):
	  crownSpots      list of { x, y, z } offsets from the map origin (y = the
	                  ground's top there)
	  crownRadius     zone radius in studs (default 7)
	  crownMoveEvery  seconds between hops (default 14)
	  crownGoal       crown time needed to qualify (default 15)
	The map must also contain a Model named "CrownZone" with a PrimaryPart;
	the mode moves it with PivotTo (it never collides, so that's safe).

	Each contestant gets the attributes CrownTime and CrownGoal for the HUD
	hint (MatchHud). Bots read the zone's position like a player sees it
	(BotService gives them a plan that follows it).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrownLogic = require(ReplicatedStorage.Shared.CrownLogic)

local TICK = 0.2 -- seconds between zone checks
local ZONE_HEIGHT = 8 -- how far above the zone floor still counts
local WARN_TIME = 3 -- seconds of flashing before a hop

local Crown = {}
Crown.id = "Crown"
Crown.displayName = "Crown"
Crown.objective = "Stand in the gold circle to fill your crown time! The first {n} qualify."
Crown.__index = Crown

function Crown.new(ctx)
	local self = setmetatable({}, Crown)
	local def = ctx.map.def
	self.ctx = ctx
	self.radius = def.crownRadius or 7
	self.moveEvery = def.crownMoveEvery or 14
	self.goal = def.crownGoal or 15
	self.spots = def.crownSpots or { { 0, 0, 0 } }
	self.zone = ctx.map.model:FindFirstChild("CrownZone") :: Model?
	if not (self.zone and self.zone.PrimaryPart) then
		warn("[Crown] Map", def.id, "has no CrownZone model with a PrimaryPart")
	end
	self.active = {} :: { [any]: boolean }
	self.score = {} :: { [any]: number }
	self.crowned = {} :: { any } -- in order
	self.crownedSet = {} :: { [any]: boolean }
	self.sinceTick = 0
	self.spot = nil :: number?
	self.nextMove = 0
	for _, player in ctx.contestants do
		self.active[player] = true
		self.score[player] = 0
	end
	return self
end

function Crown:spotPosition(index: number): Vector3
	local s = self.spots[index]
	return self.ctx.map.origin + Vector3.new(s[1], s[2], s[3])
end

function Crown:setFlashing(on: boolean)
	local zone = self.zone
	if not zone then
		return
	end
	for _, part in zone:GetDescendants() do
		if part:IsA("BasePart") and part:GetAttribute("BaseTransparency") ~= nil then
			part.Transparency = if on then 0.85 else part:GetAttribute("BaseTransparency")
		end
	end
end

function Crown:hop()
	self.spot = CrownLogic.nextSpot(#self.spots, self.spot, math.random)
	self.nextMove = self.ctx.now() + self.moveEvery
	local zone = self.zone
	if zone and zone.PrimaryPart then
		-- Keep the model's rotation (its parts are turned cylinders).
		zone:PivotTo(CFrame.new(self:spotPosition(self.spot :: number)) * zone:GetPivot().Rotation)
	end
	self:setFlashing(false)
	-- Public: where the zone is (bots and the HUD may read it).
	if zone then
		zone:SetAttribute("Spot", self.spot)
	end
end

function Crown:refreshCounter()
	self.ctx.setCounter(CrownLogic.counterText(#self.crowned, self.ctx.qualifyTarget))
end

function Crown:start()
	for player in self.active do
		player:SetAttribute("CrownTime", 0)
		player:SetAttribute("CrownGoal", self.goal)
	end
	self:hop()
	self:refreshCounter()
end

function Crown:crown(player)
	if self.crownedSet[player] or #self.crowned >= self.ctx.qualifyTarget then
		return
	end
	self.crownedSet[player] = true
	table.insert(self.crowned, player)
	self.ctx.qualify(player)
	self:refreshCounter()
end

function Crown:update(dt: number)
	local now = self.ctx.now()
	-- Hop on schedule, flashing for WARN_TIME first.
	if self.spot then
		local left = self.nextMove - now
		if left <= 0 then
			self:hop()
		elseif left <= WARN_TIME then
			self:setFlashing(math.floor(left * 4) % 2 == 0)
		end
	end

	self.sinceTick += dt
	if self.sinceTick < TICK then
		return
	end
	local step = self.sinceTick
	self.sinceTick = 0
	if not self.spot then
		return
	end
	local centre = self:spotPosition(self.spot :: number)

	-- Who is standing in the circle?
	local inside = {}
	for player in self.active do
		if not self.crownedSet[player] then
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root and CrownLogic.inZone(root.Position - centre, self.radius, ZONE_HEIGHT) then
				table.insert(inside, player)
			end
		end
	end
	local rate = CrownLogic.rate(#inside)
	for _, player in inside do
		local t = self.score[player] + step * rate
		self.score[player] = t
		player:SetAttribute("CrownTime", math.floor(t * 10) / 10)
		if t >= self.goal then
			self:crown(player)
		end
	end
end

function Crown:isOver(): boolean
	if #self.crowned >= self.ctx.qualifyTarget then
		return true
	end
	for player in self.active do
		if not self.crownedSet[player] then
			return false
		end
	end
	return true
end

function Crown:timeUp()
	-- Remaining places go to the most crown time.
	local entries = {}
	for _, player in self.ctx.contestants do
		if self.active[player] and not self.crownedSet[player] then
			table.insert(entries, { key = player, score = self.score[player] or 0 })
		end
	end
	for _, player in CrownLogic.fill(entries, self.ctx.qualifyTarget - #self.crowned) do
		self:crown(player)
	end
end

function Crown:onPlayerRemoved(player)
	self.active[player] = nil
end

function Crown:onFall(_player, _reason: string): boolean
	return false -- respawn at the spawn spot, keep your crown time
end

function Crown:getResults(): ({ any }, { any })
	local qualified, eliminated = {}, {}
	for _, player in self.crowned do
		if self.active[player] then
			table.insert(qualified, player)
		end
	end
	for player in self.active do
		if not self.crownedSet[player] then
			table.insert(eliminated, player)
		end
	end
	return qualified, eliminated
end

function Crown:cleanup()
	for player in self.score do
		pcall(function()
			player:SetAttribute("CrownTime", nil)
			player:SetAttribute("CrownGoal", nil)
		end)
	end
	table.clear(self.active)
end

return Crown
