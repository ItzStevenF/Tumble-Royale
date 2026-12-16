--[[
	Survival mode
	=============
	Stay on the map. Falling off (into slime, the void, or anything tagged
	Hazard) knocks you out of the round straight away. The round ends when
	only `qualifyTarget` players are left (they qualify), or when the timer
	runs out (everyone still standing qualifies).

	In the final the target is 1, so the last player standing wins. If the
	timer runs out with several still standing, they all qualify and
	MatchService replays the final with them (Config.Match.MaxExtraFinals).

	Players are never knocked out below the target: if several fall in the
	same instant while the round is ending, the ones still counted as alive
	stay in. The HUD counter shows "ALIVE n / target".

	Solo (one contestant, e.g. a Studio test): the round runs until you
	fall (you are out) or the timer ends (you qualify), so the map can be
	played alone.
]]

local Survival = {}
Survival.id = "Survival"
Survival.displayName = "Survival"
Survival.objective = "Stay on! The last {n} standing qualify."
Survival.__index = Survival

function Survival.new(ctx)
	local self = setmetatable({}, Survival)
	self.ctx = ctx
	self.alive = {} :: { [Player]: boolean }
	self.aliveCount = 0
	self.outOrder = {} :: { Player } -- first out first
	self.over = false
	self.survivors = nil :: { Player }?
	self.solo = #ctx.contestants == 1
	for _, player in ctx.contestants do
		self.alive[player] = true
		self.aliveCount += 1
	end
	return self
end

function Survival:refreshCounter()
	self.ctx.setCounter(string.format("ALIVE %d / %d", self.aliveCount, self.ctx.qualifyTarget))
end

function Survival:start()
	self:refreshCounter()
end

function Survival:update(_dt: number) end

function Survival:finish()
	if self.over then
		return
	end
	self.over = true
	-- Everyone still standing qualifies, in a stable order.
	local survivors = {}
	for player in self.alive do
		table.insert(survivors, player)
	end
	table.sort(survivors, function(a, b)
		return a.UserId < b.UserId
	end)
	for _, player in survivors do
		self.ctx.qualify(player)
	end
	self.survivors = survivors
end

function Survival:isOver(): boolean
	local done = if self.solo then self.aliveCount == 0 else self.aliveCount <= self.ctx.qualifyTarget
	if not self.over and done then
		self:finish()
	end
	return self.over
end

function Survival:timeUp()
	self:finish()
end

function Survival:knockOut(player: Player)
	self.alive[player] = nil
	self.aliveCount -= 1
	table.insert(self.outOrder, player)
	self:refreshCounter()
end

function Survival:onPlayerRemoved(player: Player)
	if self.alive[player] then
		self.alive[player] = nil
		self.aliveCount -= 1
		self:refreshCounter()
	end
end

function Survival:onFall(player: Player, _reason: string): boolean
	if self.over or not self.alive[player] then
		return true
	end
	if not self.solo and self.aliveCount <= self.ctx.qualifyTarget then
		-- The round is ending this frame; don't knock out below the target.
		return false
	end
	self:knockOut(player)
	self.ctx.eliminate(player)
	self.ctx.sendToLobby(player)
	return true
end

function Survival:getResults(): ({ Player }, { Player })
	if not self.over then
		self:finish()
	end
	local eliminated = table.clone(self.outOrder)
	return self.survivors or {}, eliminated
end

function Survival:cleanup()
	table.clear(self.alive)
end

return Survival
