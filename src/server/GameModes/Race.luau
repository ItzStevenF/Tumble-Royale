--[[
	Race mode
	=========
	Players race to the finish. The first `qualifyTarget` players to reach
	any part tagged "Finish" qualify; everyone else is eliminated when the
	target is reached or the timer runs out. In the final, the first
	player to finish wins.

	Finishing is checked on the server every few frames by testing each
	contestant's position against the finish volumes (no client claims,
	no Touched-event spam). Falling respawns you at your last checkpoint,
	unless the map sets `fallEliminates = true` (Slime Escape): then a fall
	knocks you out of the round.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tags = require(ReplicatedStorage.Shared.Tags)

local MovementValidator = require(script.Parent.Parent.Services.MovementValidator)

local Race = {}
Race.id = "Race"
Race.displayName = "Race"
Race.objective = "Reach the finish line! The first {n} qualify."
Race.__index = Race

local CHECK_INTERVAL = 0.1
local FINISH_MARGIN = 1 -- studs of tolerance around finish volumes

function Race.new(ctx)
	local self = setmetatable({}, Race)
	self.ctx = ctx
	self.active = {} :: { [Player]: boolean } -- still racing
	self.finished = {} :: { Player } -- in finishing order
	self.finishedSet = {} :: { [Player]: boolean }
	self.out = {} :: { [Player]: boolean } -- knocked out (fallEliminates maps)
	self.finishParts = {} :: { BasePart }
	self.accumulator = 0
	for _, player in ctx.contestants do
		self.active[player] = true
	end
	for _, part in CollectionService:GetTagged(Tags.Finish) do
		if part:IsA("BasePart") and part:IsDescendantOf(ctx.map.model) then
			table.insert(self.finishParts, part)
		end
	end
	if #self.finishParts == 0 then
		warn("[Race] Map", ctx.map.def.id, "has no part tagged Finish")
	end
	return self
end

function Race:start() end

local function inside(part: BasePart, position: Vector3): boolean
	local p = part.CFrame:PointToObjectSpace(position)
	local half = part.Size / 2 + Vector3.one * FINISH_MARGIN
	return math.abs(p.X) <= half.X and math.abs(p.Y) <= half.Y and math.abs(p.Z) <= half.Z
end

function Race:update(dt: number)
	self.accumulator += dt
	if self.accumulator < CHECK_INTERVAL then
		return
	end
	self.accumulator = 0
	for player in self.active do
		if not self.finishedSet[player] and not self.out[player] and #self.finished < self.ctx.qualifyTarget then
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				for _, part in self.finishParts do
					-- A player the anti-cheat just pulled back can't finish
					-- until they have moved normally for a moment.
					if inside(part, root.Position) and MovementValidator.isTrusted(player) then
						self.finishedSet[player] = true
						table.insert(self.finished, player)
						self.ctx.qualify(player)
						break
					end
				end
			end
		end
	end
end

function Race:isOver(): boolean
	if #self.finished >= self.ctx.qualifyTarget then
		return true
	end
	-- Everyone still in the race has finished or is out (others left).
	for player in self.active do
		if not self.finishedSet[player] and not self.out[player] then
			return false
		end
	end
	return true
end

function Race:onPlayerRemoved(player: Player)
	self.active[player] = nil
end

function Race:onFall(player: Player, _reason: string): boolean
	if not self.ctx.map.def.fallEliminates then
		return false -- respawn at checkpoint
	end
	if self.active[player] and not self.finishedSet[player] and not self.out[player] then
		self.out[player] = true
		self.ctx.eliminate(player)
		self.ctx.sendToLobby(player)
	end
	return true
end

function Race:getResults(): ({ Player }, { Player })
	local qualified = {}
	for _, player in self.finished do
		if self.active[player] then
			table.insert(qualified, player)
		end
	end
	local eliminated = {}
	for player in self.active do
		if not self.finishedSet[player] then
			table.insert(eliminated, player)
		end
	end
	return qualified, eliminated
end

function Race:cleanup()
	table.clear(self.active)
end

return Race
