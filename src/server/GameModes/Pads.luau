--[[
	Pad Grab mode
	=============
	A party game for the whole lobby. Everyone roams around while the pads
	on the floor are dark. Then some pads light up and the counter shows
	"PADS n": fewer pads than players. Stand on a lit pad to claim it (it
	turns gold; one contestant per pad, and if you get knocked off it,
	someone else can take it). When the grab time runs out, everyone
	without a pad is out. Then the pads go dark and it starts again, until
	only `qualifyTarget` contestants are left: they qualify. In the final
	(target 1) the last one with a pad wins.

	Falling off the map just respawns you (you lose time, not your place).
	If the round timer runs out, everyone still in qualifies (like
	Survival). The rules (how many pads, who gets a pad, who is out) are in
	ReplicatedStorage.Shared.PadLogic, which is unit-tested.

	Map definition fields (see Maps/PartyPlaza.luau):
	  padSpots   list of { x, y, z } offsets from the map origin, one per
	             pad (y = the top of the floor there). Have at least as
	             many as the most players a round can hold.
	  padSize    pad diameter in studs (default 7)
	  padCut     share of players that miss out each call (default 0.25)
	  padRoam    { min, max } seconds of roaming before a call (default 5, 8)
	  padGrab    seconds to grab a pad once they light up (default 5)

	The pads are parts in a Folder named "GrabPads" in the map model, with
	the attributes Lit (lit this call) and Claimed (someone holds it).
	Bots read only those, the same thing players see as colours.

	Each contestant gets PadState ("roam" / "grab") and HasPad for the HUD.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PadLogic = require(ReplicatedStorage.Shared.PadLogic)

local Build = require(script.Parent.Parent.Util.Build)

local Pads = {}
Pads.id = "Pads"
Pads.displayName = "Pad Grab"
Pads.objective = "When the pads light up, grab one! No pad, you're out. The last {n} qualify."
Pads.__index = Pads

local TICK = 0.1 -- seconds between claim checks
local RESULT_TIME = 1.5 -- seconds the result shows before the next roam

local DARK = Color3.fromRGB(70, 66, 96)
local LIT = Color3.fromRGB(120, 255, 240)
local CLAIMED = Color3.fromRGB(255, 205, 60)
-- Soft colours the dark pads drift through while everyone roams.
local DISCO = {
	Color3.fromRGB(110, 80, 160),
	Color3.fromRGB(80, 100, 170),
	Color3.fromRGB(150, 80, 140),
	Color3.fromRGB(90, 130, 150),
}

local function rootOf(player): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

function Pads.new(ctx)
	local self = setmetatable({}, Pads)
	local def = ctx.map.def
	self.ctx = ctx
	self.def = def
	self.radius = (def.padSize or 7) / 2
	self.cutShare = def.padCut or 0.25
	self.roam = def.padRoam or { 5, 8 }
	self.grabTime = def.padGrab or 5
	self.rng = Random.new()
	self.alive = {} :: { [any]: boolean }
	self.order = {} :: { any } -- everyone who started, in a stable order
	self.aliveCount = 0
	self.outOrder = {} :: { any }
	self.over = false
	self.survivors = nil :: { any }?
	self.solo = #ctx.contestants == 1
	for _, player in ctx.contestants do
		self.alive[player] = true
		self.aliveCount += 1
		table.insert(self.order, player)
	end

	-- Build the pads (dark).
	self.folder = Instance.new("Folder")
	self.folder.Name = "GrabPads"
	self.pads = {} :: { BasePart }
	self.tops = {} :: { Vector3 }
	local size = def.padSize or 7
	for i, spot in def.padSpots or {} do
		local top = ctx.map.origin + Vector3.new(spot.x, spot.y, spot.z) + Vector3.new(0, 0.3, 0)
		local pad = Build.part(self.folder, {
			Name = "GrabPad" .. i,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.6, size, size),
			CFrame = CFrame.new(top - Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = DARK,
			Material = Enum.Material.Neon,
		})
		pad:SetAttribute("Lit", false)
		pad:SetAttribute("Claimed", false)
		self.pads[i] = pad
		self.tops[i] = top
	end
	self.folder.Parent = ctx.map.model
	if #self.pads == 0 then
		warn("[Pads] Map", def.id, "has no padSpots")
	end

	self.state = "roam"
	self.stateUntil = 0
	self.lit = {} :: { number } -- pad indices lit this call
	self.owners = {} :: { [number]: any } -- index into self.lit -> player
	self.accumulator = 0
	self.discoAt = 0
	return self
end

function Pads:setState(state: string, untilTime: number)
	self.state = state
	self.stateUntil = untilTime
	for player in self.alive do
		player:SetAttribute("PadState", state)
		player:SetAttribute("HasPad", false)
	end
	self:refreshCounter()
end

function Pads:refreshCounter()
	self.ctx.setCounter(PadLogic.counterText(self.state, self.aliveCount, #self.lit))
end

function Pads:start()
	self:setState("roam", self.ctx.now() + self.rng:NextNumber(self.roam[1], self.roam[2]))
end

-- Light up a fresh set of pads.
function Pads:beginGrab(now: number)
	local count = PadLogic.padsFor(self.aliveCount, if self.solo then 1 else self.ctx.qualifyTarget, self.cutShare)
	self.lit = PadLogic.choosePads(#self.pads, count, function()
		return self.rng:NextNumber()
	end)
	self.owners = {}
	for _, index in self.lit do
		local pad = self.pads[index]
		pad.Color = LIT
		pad:SetAttribute("Lit", true)
	end
	self:setState("grab", now + self.grabTime)
end

function Pads:litTops(): { Vector3 }
	local tops = {}
	for i, index in self.lit do
		tops[i] = self.tops[index]
	end
	return tops
end

function Pads:positions(): { [any]: Vector3 }
	local out = {}
	for player in self.alive do
		local root = rootOf(player)
		if root then
			out[player] = root.Position
		end
	end
	return out
end

function Pads:updateClaims()
	local order = {}
	for _, player in self.order do
		if self.alive[player] then
			table.insert(order, player)
		end
	end
	self.owners = PadLogic.claim(self:litTops(), self.owners, order, self:positions(), self.radius)
	local holders = {}
	for i, index in self.lit do
		local pad = self.pads[index]
		local owner = self.owners[i]
		pad.Color = if owner ~= nil then CLAIMED else LIT
		pad:SetAttribute("Claimed", owner ~= nil)
		if owner ~= nil then
			holders[owner] = true
		end
	end
	for player in self.alive do
		local has = holders[player] == true
		if player:GetAttribute("HasPad") ~= has then
			player:SetAttribute("HasPad", has)
		end
	end
end

function Pads:knockOut(player)
	if not self.alive[player] then
		return
	end
	self.alive[player] = nil
	self.aliveCount -= 1
	table.insert(self.outOrder, player)
	player:SetAttribute("PadState", nil)
	player:SetAttribute("HasPad", nil)
	self.ctx.eliminate(player)
	self.ctx.sendToLobby(player)
end

-- Grab time is up: everyone without a pad is out.
function Pads:endGrab(now: number)
	self:updateClaims()
	local order = {}
	for _, player in self.order do
		if self.alive[player] then
			table.insert(order, player)
		end
	end
	local floor = if self.solo then 0 else self.ctx.qualifyTarget
	local out = PadLogic.knockOuts(order, self.owners, self:positions(), self:litTops(), self.aliveCount - floor)
	for _, player in out do
		self:knockOut(player)
	end
	-- Pads go dark again.
	for _, index in self.lit do
		local pad = self.pads[index]
		pad.Color = DARK
		pad:SetAttribute("Lit", false)
		pad:SetAttribute("Claimed", false)
	end
	self.lit = {}
	self.owners = {}
	self:setState("result", now + RESULT_TIME)
end

function Pads:update(dt: number)
	if self.over then
		return
	end
	local now = self.ctx.now()
	if self.state == "roam" then
		-- The dark pads drift through soft colours while everyone moves.
		if now >= self.discoAt then
			self.discoAt = now + 0.5
			for i, pad in self.pads do
				pad.Color = DISCO[(i + math.floor(now * 2)) % #DISCO + 1]
			end
		end
		if now >= self.stateUntil then
			for _, pad in self.pads do
				pad.Color = DARK
			end
			self:beginGrab(now)
		end
	elseif self.state == "grab" then
		self.accumulator += dt
		if self.accumulator >= TICK then
			self.accumulator = 0
			self:updateClaims()
		end
		if now >= self.stateUntil then
			self:endGrab(now)
		end
	elseif self.state == "result" then
		if now >= self.stateUntil and not self:isOver() then
			self:setState("roam", now + self.rng:NextNumber(self.roam[1], self.roam[2]))
		end
	end
end

function Pads:finish()
	if self.over then
		return
	end
	self.over = true
	local survivors = {}
	for _, player in self.order do
		if self.alive[player] then
			table.insert(survivors, player)
		end
	end
	for _, player in survivors do
		self.ctx.qualify(player)
	end
	self.survivors = survivors
end

function Pads:isOver(): boolean
	local done = if self.solo then self.aliveCount == 0 else self.aliveCount <= self.ctx.qualifyTarget
	if not self.over and done then
		self:finish()
	end
	return self.over
end

function Pads:timeUp()
	self:finish()
end

function Pads:onPlayerRemoved(player)
	if self.alive[player] then
		self.alive[player] = nil
		self.aliveCount -= 1
		self:refreshCounter()
	end
end

function Pads:onFall(_player, _reason: string): boolean
	return false -- respawn at a spawn spot; you only lose time
end

function Pads:getResults(): ({ any }, { any })
	if not self.over then
		self:finish()
	end
	return self.survivors or {}, table.clone(self.outOrder)
end

function Pads:cleanup()
	for _, player in self.order do
		player:SetAttribute("PadState", nil)
		player:SetAttribute("HasPad", nil)
	end
	if self.folder then
		self.folder:Destroy()
	end
	table.clear(self.alive)
end

return Pads
