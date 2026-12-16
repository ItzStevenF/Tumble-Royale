--[[
	Freeze Tag mode
	===============
	A playground classic. A few contestants are Frosters (they glow icy
	blue); everyone else is a Runner. A Froster who touches a Runner
	freezes them in a block of ice: they can't move. A free Runner who
	stands next to a frozen one for a moment (thawTime) thaws them out.

	  * Frosters freeze every Runner: the Frosters qualify, the Runners
	    are out (the round ends right away).
	  * The timer runs out first: every Runner still free qualifies; the
	    Frosters and the frozen Runners are out.

	For the first GRACE seconds nobody can be frozen, so Runners can
	scatter. Falling off just respawns you (a frozen Runner can't fall).
	The rules (how many Frosters, thawing, who goes through) are in
	ReplicatedStorage.Shared.FreezeLogic, which is unit-tested. Not for
	finals (the result isn't one winner); needs 3+ contestants.

	Map definition fields (see Maps/SnowdriftYard.luau):
	  freezeShare  share of players who start as Frosters (default 0.2)
	  freezeRange  how close a Froster must get to freeze (default 4)
	  thawRange    how close a Runner must stand to thaw (default 5)
	  thawTime     seconds of standing close to thaw someone (default 2)

	Each contestant gets attribute FreezeRole ("froster" / "runner" /
	"frozen"); a frozen Runner also gets ThawProgress (0..1) for the HUD.
	Freezing sets the standard Frozen attribute (MatchState.Attr.Frozen)
	and anchors the character, exactly like the pre-round freeze, so the
	client stops input and bots stop moving. Bots read FreezeRole on
	other contestants: the same thing players see as the blue glow and
	the ice blocks.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FreezeLogic = require(ReplicatedStorage.Shared.FreezeLogic)
local MatchState = require(ReplicatedStorage.Shared.MatchState)

local Freeze = {}
Freeze.id = "Freeze"
Freeze.displayName = "Freeze Tag"
Freeze.objective = "Frosters freeze, Runners thaw! Runners still free at the end qualify."
Freeze.__index = Freeze

local TICK = 0.1 -- seconds between tag and thaw checks
local GRACE = 3 -- seconds after GO before anyone can be frozen
local GLOW_NAME = "FrostGlow"
local ICE_NAME = "FreezeIce"
local FROST = Color3.fromRGB(120, 210, 255)
local ICE = Color3.fromRGB(190, 235, 255)

local function rootOf(player): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

function Freeze.new(ctx)
	local self = setmetatable({}, Freeze)
	local def = ctx.map.def
	self.ctx = ctx
	self.range = def.freezeRange or 4
	self.thawRange = def.thawRange or 5
	self.thawTime = def.thawTime or 2
	self.rng = Random.new()
	self.order = table.clone(ctx.contestants)
	table.sort(self.order, function(a, b)
		return a.UserId < b.UserId
	end)
	self.roles = {} :: { [any]: string }
	self.thawing = {} :: { [any]: number }
	self.ice = {} :: { [any]: BasePart }
	self.over = false
	self.results = nil :: any
	self.accumulator = 0
	self.startedAt = 0

	-- Pick the Frosters at random.
	local shuffled = table.clone(self.order)
	for i = #shuffled, 2, -1 do
		local j = self.rng:NextInteger(1, i)
		shuffled[i], shuffled[j] = shuffled[j], shuffled[i]
	end
	local frosters = FreezeLogic.frosterCount(#shuffled, def.freezeShare or 0.2)
	for i, player in shuffled do
		self:setRole(player, if i <= frosters then "froster" else "runner")
	end
	return self
end

function Freeze:setRole(player, role: string)
	self.roles[player] = role
	player:SetAttribute("FreezeRole", role)
	if role ~= "frozen" then
		player:SetAttribute("ThawProgress", nil)
	end
end

function Freeze:refreshCounter()
	local free, frozen = 0, 0
	for _, role in self.roles do
		if role == "runner" then
			free += 1
		elseif role == "frozen" then
			frozen += 1
		end
	end
	self.ctx.setCounter(FreezeLogic.counterText(free, frozen))
end

-- Keep each Froster's icy glow on their current character (it is lost
-- when a character respawns).
function Freeze:refreshGlows()
	for player, role in self.roles do
		local character = player.Character
		if not character then
			continue
		end
		local glow = character:FindFirstChild(GLOW_NAME)
		if role == "froster" and not glow then
			local highlight = Instance.new("Highlight")
			highlight.Name = GLOW_NAME
			highlight.FillColor = FROST
			highlight.FillTransparency = 0.55
			highlight.OutlineColor = FROST
			highlight.Parent = character
		elseif role ~= "froster" and glow then
			glow:Destroy()
		end
	end
end

function Freeze:start()
	self.startedAt = self.ctx.now()
	self:refreshGlows()
	self:refreshCounter()
end

function Freeze:freezePlayer(player)
	local root = rootOf(player)
	self:setRole(player, "frozen")
	self.thawing[player] = 0
	player:SetAttribute("ThawProgress", 0)
	player:SetAttribute(MatchState.Attr.Frozen, true)
	if root then
		root.Anchored = true
		root.AssemblyLinearVelocity = Vector3.zero
		local block = Instance.new("Part")
		block.Name = ICE_NAME
		block.Anchored = true
		block.CanCollide = false
		block.CanQuery = false
		block.CanTouch = false
		block.Size = Vector3.new(4.5, 6.5, 4.5)
		block.CFrame = CFrame.new(root.Position - Vector3.new(0, 0.5, 0))
		block.Color = ICE
		block.Material = Enum.Material.Ice
		block.Transparency = 0.45
		block.Parent = self.ctx.map.model
		self.ice[player] = block
	end
	self:refreshCounter()
end

function Freeze:thawPlayer(player)
	self:setRole(player, "runner")
	self.thawing[player] = nil
	player:SetAttribute(MatchState.Attr.Frozen, false)
	local root = rootOf(player)
	if root then
		root.Anchored = false
	end
	local block = self.ice[player]
	if block then
		block:Destroy()
		self.ice[player] = nil
	end
	self:refreshCounter()
end

function Freeze:update(dt: number)
	if self.over then
		return
	end
	self.accumulator += dt
	if self.accumulator < TICK then
		return
	end
	local step = self.accumulator
	self.accumulator = 0
	self:refreshGlows()

	local positions = {}
	for player in self.roles do
		local root = rootOf(player)
		if root then
			positions[player] = root.Position
		end
	end

	-- Frosters freeze any free Runner they reach (after the grace time).
	if self.ctx.now() >= self.startedAt + GRACE then
		for froster, role in self.roles do
			if role ~= "froster" or not positions[froster] then
				continue
			end
			for runner, other in self.roles do
				if other == "runner" and positions[runner] and (positions[runner] - positions[froster]).Magnitude <= self.range then
					self:freezePlayer(runner)
				end
			end
		end
	end

	-- Free Runners standing close thaw frozen ones.
	for frozen, role in self.roles do
		if role ~= "frozen" or not positions[frozen] then
			continue
		end
		local helped = false
		for helper, other in self.roles do
			if other == "runner" and positions[helper] and (positions[helper] - positions[frozen]).Magnitude <= self.thawRange then
				helped = true
				break
			end
		end
		local progress, done = FreezeLogic.thaw(self.thawing[frozen] or 0, step, helped, self.thawTime)
		if done then
			self:thawPlayer(frozen)
		else
			self.thawing[frozen] = progress
			-- Only send a new value when it moved enough to show.
			local shown = frozen:GetAttribute("ThawProgress") or 0
			if math.abs(shown - progress) >= 0.05 or (progress == 0 and shown ~= 0) then
				frozen:SetAttribute("ThawProgress", progress)
			end
		end
	end
end

function Freeze:finish()
	if self.over then
		return
	end
	self.over = true
	local qualified, eliminated = FreezeLogic.outcome(self.order, self.roles)
	for _, player in qualified do
		self.ctx.qualify(player)
	end
	self.results = { qualified = qualified, eliminated = eliminated }
end

function Freeze:isOver(): boolean
	if not self.over then
		local frosters = 0
		for _, role in self.roles do
			if role == "froster" then
				frosters += 1
			end
		end
		-- Frosters have frozen everyone (or every Runner left).
		local anyRunner = false
		for _, role in self.roles do
			if role ~= "froster" then
				anyRunner = true
			end
		end
		if frosters > 0 and (FreezeLogic.allFrozen(self.roles) or not anyRunner) then
			self:finish()
		end
	end
	return self.over
end

function Freeze:timeUp()
	self:finish()
end

function Freeze:onPlayerRemoved(player)
	if self.roles[player] then
		self.roles[player] = nil
		self.thawing[player] = nil
		local block = self.ice[player]
		if block then
			block:Destroy()
			self.ice[player] = nil
		end
		self:refreshCounter()
	end
end

function Freeze:onFall(_player, _reason: string): boolean
	return false -- respawn at a spawn spot; you keep your role
end

function Freeze:getResults(): ({ any }, { any })
	if not self.over then
		self:finish()
	end
	return self.results.qualified, self.results.eliminated
end

function Freeze:cleanup()
	for _, player in self.order do
		player:SetAttribute("FreezeRole", nil)
		player:SetAttribute("ThawProgress", nil)
		if self.roles[player] == "frozen" then
			player:SetAttribute(MatchState.Attr.Frozen, false)
			local root = rootOf(player)
			if root then
				root.Anchored = false
			end
		end
		local character = player.Character
		local glow = character and character:FindFirstChild(GLOW_NAME)
		if glow then
			glow:Destroy()
		end
	end
	for _, block in self.ice do
		block:Destroy()
	end
	table.clear(self.ice)
	table.clear(self.roles)
end

return Freeze
