--[[
	Hot Bomb mode
	=============
	When the round starts, some contestants are handed a ticking bomb (it
	sits over their head, so everyone can see who has one). Touch someone
	without a bomb to pass yours on. When the timer runs out the bombs go
	off: whoever is holding one is knocked out, everyone else qualifies.

	Rules (numbers in Shared/BombLogic.luau, unit-tested):
	  * bombs = players - qualify target, but never more than half the
	    players (BombLogic.bombCount), so there's always someone to tag
	  * passing: get within PASS_RANGE of a bomb-free player; you must have
	    held the bomb for GIVE_GRACE s first, and they can't be handed one
	    within NO_RETURN s of passing one (no instant ping-pong)
	  * falls respawn you and you keep (or stay free of) your bomb
	  * if a holder leaves the game, their bomb jumps to a random bomb-free
	    player so the count stays the same
	  * the fuse light blinks faster as time runs out (BombLogic.blinkPeriod)

	Each contestant gets the attribute HasBomb (true/false) for the HUD hint
	and for bots, which only use what a player can see: where others are and
	who has a bomb over their head (BotService gives them a "bomb" plan).

	Solo (one contestant): no bombs; the round just runs out and you
	qualify, so the arena can still be tried alone in Studio.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BombLogic = require(ReplicatedStorage.Shared.BombLogic)

local TICK = 0.1
local BOMB_COLOR = Color3.fromRGB(35, 35, 40)
local FUSE_ON = Color3.fromRGB(255, 90, 40)
local FUSE_OFF = Color3.fromRGB(90, 30, 20)

local Bomb = {}
Bomb.id = "Bomb"
Bomb.displayName = "Hot Bomb"
Bomb.objective = "Don't be holding a bomb when time runs out! Touch someone to pass it on."
Bomb.__index = Bomb

local function rootOf(player): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

function Bomb.new(ctx)
	local self = setmetatable({}, Bomb)
	self.ctx = ctx
	self.active = {} :: { [any]: boolean }
	self.holding = {} :: { [any]: number } -- player -> time they got it
	self.gaveAt = {} :: { [any]: number }
	self.parts = {} :: { [any]: BasePart } -- the bomb model over each holder
	self.sinceTick = 0
	self.startedAt = 0
	self.timeLimit = ctx.map and ctx.map.def and ctx.map.def.timeLimit or 60
	self.over = false
	self.results = nil :: { qualified: { any }, eliminated: { any } }?
	for _, player in ctx.contestants do
		self.active[player] = true
	end
	return self
end

--------------------------------------------------------------------------
-- The bomb over a holder's head (visual only: never collides or touches)
--------------------------------------------------------------------------
local function makeBomb(): BasePart
	local ball = Instance.new("Part")
	ball.Name = "HotBomb"
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.new(2.2, 2.2, 2.2)
	ball.Color = BOMB_COLOR
	ball.Material = Enum.Material.SmoothPlastic
	ball.CanCollide = false
	ball.CanTouch = false
	ball.CanQuery = false
	ball.Massless = true
	ball.CastShadow = false
	local fuse = Instance.new("Part")
	fuse.Name = "Fuse"
	fuse.Shape = Enum.PartType.Ball
	fuse.Size = Vector3.new(0.7, 0.7, 0.7)
	fuse.Color = FUSE_ON
	fuse.Material = Enum.Material.Neon
	fuse.CanCollide = false
	fuse.CanTouch = false
	fuse.CanQuery = false
	fuse.Massless = true
	fuse.CastShadow = false
	fuse.CFrame = ball.CFrame * CFrame.new(0, 1.3, 0)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = ball
	weld.Part1 = fuse
	weld.Parent = ball
	fuse.Parent = ball
	return ball
end

function Bomb:attach(player)
	local character = player.Character
	local anchor = character and (character:FindFirstChild("Head") or character:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if not anchor then
		return
	end
	local ball = self.parts[player]
	if ball and ball.Parent == character then
		return
	end
	if ball then
		ball:Destroy()
	end
	ball = makeBomb()
	local offset = if anchor.Name == "Head" then 2.4 else 4.2
	ball:PivotTo(anchor.CFrame * CFrame.new(0, offset, 0))
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = anchor
	weld.Part1 = ball
	weld.Parent = ball
	ball.Parent = character
	self.parts[player] = ball
end

function Bomb:detach(player)
	local ball = self.parts[player]
	if ball then
		ball:Destroy()
		self.parts[player] = nil
	end
end

--------------------------------------------------------------------------

function Bomb:give(player, now: number)
	self.holding[player] = now
	player:SetAttribute("HasBomb", true)
	self:attach(player)
end

function Bomb:take(player, now: number)
	self.holding[player] = nil
	self.gaveAt[player] = now
	player:SetAttribute("HasBomb", false)
	self:detach(player)
end

function Bomb:holderCount(): number
	local n = 0
	for _ in self.holding do
		n += 1
	end
	return n
end

function Bomb:refreshCounter()
	self.ctx.setCounter(string.format("BOMBS %d", self:holderCount()))
end

function Bomb:start()
	local now = self.ctx.now()
	self.startedAt = now
	local players = {}
	for player in self.active do
		table.insert(players, player)
		player:SetAttribute("HasBomb", false)
	end
	-- Shuffle, then hand out bombs to the first few.
	for i = #players, 2, -1 do
		local j = math.random(i)
		players[i], players[j] = players[j], players[i]
	end
	for i = 1, BombLogic.bombCount(#players, self.ctx.qualifyTarget) do
		self:give(players[i], now)
	end
	self:refreshCounter()
end

function Bomb:update(dt: number)
	if self.over then
		return
	end
	local now = self.ctx.now()

	-- Fuse lights blink faster as time runs out.
	local left = self.timeLimit - (now - self.startedAt)
	local period = BombLogic.blinkPeriod(left)
	local lit = math.floor((now - self.startedAt) / period) % 2 == 0
	for player, ball in self.parts do
		local fuse = ball:FindFirstChild("Fuse") :: BasePart?
		if fuse then
			local color = if lit then FUSE_ON else FUSE_OFF
			if fuse.Color ~= color then
				fuse.Color = color
			end
		end
		-- Respawned (new character): put the bomb back on.
		if ball.Parent ~= player.Character then
			self:attach(player)
		end
	end

	self.sinceTick += dt
	if self.sinceTick < TICK then
		return
	end
	self.sinceTick = 0

	-- Bomb-free players who can be handed a bomb right now.
	local free = {}
	for player in self.active do
		if not self.holding[player] and BombLogic.canTake(now, self.gaveAt[player]) then
			local root = rootOf(player)
			if root then
				table.insert(free, { key = player, pos = root.Position })
			end
		end
	end
	local taken: { [any]: boolean } = {}
	for holder, receivedAt in table.clone(self.holding) do
		if BombLogic.canGive(now, receivedAt) then
			local root = rootOf(holder)
			if root then
				local candidates = {}
				for _, c in free do
					if not taken[c.key] then
						table.insert(candidates, c)
					end
				end
				local target = BombLogic.closest(root.Position, candidates, BombLogic.PASS_RANGE)
				if target then
					taken[target] = true
					self:take(holder, now)
					self:give(target, now)
				end
			end
		end
	end
end

function Bomb:finish()
	if self.over then
		return
	end
	self.over = true
	local qualified, eliminated = {}, {}
	local players = {}
	for player in self.active do
		table.insert(players, player)
	end
	table.sort(players, function(a, b)
		return a.UserId < b.UserId
	end)
	for _, player in players do
		if self.holding[player] then
			table.insert(eliminated, player)
			-- A harmless bang where the bomb was.
			local ball = self.parts[player]
			if ball and ball.Parent then
				local boom = Instance.new("Explosion")
				boom.Position = ball.Position
				boom.BlastPressure = 0
				boom.BlastRadius = 4
				boom.DestroyJointRadiusPercent = 0
				boom.Parent = workspace
			end
		else
			table.insert(qualified, player)
			self.ctx.qualify(player)
		end
	end
	self.results = { qualified = qualified, eliminated = eliminated }
end

function Bomb:isOver(): boolean
	-- Everyone left except bomb holders, or every bomb left the game.
	if not self.over then
		local holders, freeCount = 0, 0
		for player in self.active do
			if self.holding[player] then
				holders += 1
			else
				freeCount += 1
			end
		end
		if freeCount == 0 or (holders == 0 and #self.ctx.contestants > 1 and self.startedAt > 0) then
			self:finish()
		end
	end
	return self.over
end

function Bomb:timeUp()
	self:finish()
end

function Bomb:onPlayerRemoved(player)
	self.active[player] = nil
	local had = self.holding[player] ~= nil
	self.holding[player] = nil
	self:detach(player)
	if had and not self.over then
		-- Keep the bomb count: it jumps to a random bomb-free player.
		local free = {}
		for other in self.active do
			if not self.holding[other] then
				table.insert(free, other)
			end
		end
		if #free > 0 then
			self:give(free[math.random(#free)], self.ctx.now())
		end
		self:refreshCounter()
	end
end

function Bomb:onFall(_player, _reason: string): boolean
	return false -- respawn at a spawn spot; you keep your bomb (or not)
end

function Bomb:getResults(): ({ any }, { any })
	if not self.over then
		self:finish()
	end
	local results = self.results :: any
	return results.qualified, results.eliminated
end

function Bomb:cleanup()
	for player in self.parts do
		self:detach(player)
	end
	for _, player in self.ctx.contestants do
		player:SetAttribute("HasBomb", nil)
	end
	table.clear(self.holding)
	table.clear(self.active)
end

return Bomb
