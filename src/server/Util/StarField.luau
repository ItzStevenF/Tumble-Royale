--[[
	StarField
	=========
	Glowing pick-ups scattered over a map: a fixed number are out at once,
	each at one of the map's spots; run into one to grab it and it pops up
	again somewhere else a moment later. Used by Collection mode
	(GameModes/Collect.luau) and by Team mode's "collect" objective
	(GameModes/Team.luau).

	The pick-ups live in a Folder named "Collectibles" inside the map
	model, so bots see them the same way players do (BotService's collect
	plan reads that folder).

	Usage:
	    local field = StarField.new(map.model, map.origin, spots, {
	        atOnce = 10, respawn = 2, color = Color3.new(1, 0.9, 0.3),
	    })
	    field:start()
	    -- every frame:
	    for _, grab in field:update(dt, now, roots) do ... end
	        -- roots: { [key]: Vector3 } (e.g. player -> root position);
	        -- each grab is the key that took one pick-up
	    field:destroy()
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CollectLogic = require(ReplicatedStorage.Shared.CollectLogic)

local DEFAULT_COLOR = Color3.fromRGB(255, 220, 70)
local HOVER = 2 -- pick-up centre this far above the ground
local TICK = 0.1 -- seconds between grab checks

export type Options = {
	atOnce: number?,
	respawn: number?,
	color: Color3?,
	name: string?, -- name of each pick-up part (default "Star")
}

local StarField = {}
StarField.__index = StarField

function StarField.new(model: Instance, origin: Vector3, spots: { { number } }, options: Options?)
	local o = options or {}
	local self = setmetatable({}, StarField)
	self.origin = origin
	self.spots = if #spots > 0 then spots else { { 0, 0, 0 } }
	self.atOnce = math.min(o.atOnce or 10, #self.spots)
	self.respawn = o.respawn or 2
	self.color = o.color or DEFAULT_COLOR
	self.itemName = o.name or "Star"
	self.busy = {} :: { [number]: boolean }
	self.items = {} :: { [number]: BasePart } -- spot index -> pick-up
	self.pending = {} :: { { at: number, avoid: number } } -- pick-ups to bring back
	self.sinceTick = 0
	self.spin = 0
	local folder = Instance.new("Folder")
	folder.Name = "Collectibles"
	folder.Parent = model
	self.folder = folder
	return self
end

function StarField:spotPosition(index: number): Vector3
	local s = self.spots[index]
	return self.origin + Vector3.new(s[1], s[2] + HOVER, s[3])
end

function StarField:spawn(avoid: number?)
	local index = CollectLogic.pickSpot(#self.spots, self.busy, avoid, math.random)
	if not index then
		return
	end
	self.busy[index] = true
	local item = Instance.new("Part")
	item.Name = self.itemName
	item.Shape = Enum.PartType.Ball
	item.Size = Vector3.new(2, 2, 2)
	item.Color = self.color
	item.Material = Enum.Material.Neon
	item.Anchored = true
	item.CanCollide = false
	item.CanTouch = false
	item.CanQuery = false
	item.CastShadow = false
	item.Position = self:spotPosition(index)
	item:SetAttribute("Spot", index)
	local light = Instance.new("PointLight")
	light.Color = self.color
	light.Range = 8
	light.Brightness = 1.5
	light.Parent = item
	item.Parent = self.folder
	self.items[index] = item
end

function StarField:start()
	for _ = 1, self.atOnce do
		self:spawn(nil)
	end
end

-- Moves the pick-ups, brings taken ones back, and every TICK checks who is
-- in reach. Returns the keys of everyone who grabbed one this call (a key
-- appears once per pick-up grabbed).
function StarField:update(dt: number, now: number, roots: { [any]: Vector3 }): { any }
	-- A gentle bob so pick-ups catch the eye (a handful of parts).
	self.spin += dt
	for index, item in self.items do
		item.Position = self:spotPosition(index) + Vector3.new(0, math.sin(self.spin * 3 + index) * 0.4, 0)
	end

	for i = #self.pending, 1, -1 do
		local entry = self.pending[i]
		if now >= entry.at then
			table.remove(self.pending, i)
			self:spawn(entry.avoid)
		end
	end

	local grabs = {}
	self.sinceTick += dt
	if self.sinceTick < TICK then
		return grabs
	end
	self.sinceTick = 0
	for key, position in roots do
		for index, item in self.items do
			if CollectLogic.inReach(position - item.Position) then
				item:Destroy()
				self.items[index] = nil
				self.busy[index] = nil
				table.insert(self.pending, { at = now + self.respawn, avoid = index })
				table.insert(grabs, key)
			end
		end
	end
	return grabs
end

function StarField:destroy()
	self.folder:Destroy()
	table.clear(self.items)
	table.clear(self.pending)
end

return StarField
