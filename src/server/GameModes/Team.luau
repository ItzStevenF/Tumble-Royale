--[[
	Team mode
	=========
	Contestants are split into 2 to 4 teams (TeamLogic.teamCount). Run over
	the floor tiles tagged `PaintTile` to paint them your team's colour;
	stepping on a tile another team painted steals it. When the timer runs
	out, the team with the fewest tiles is knocked out and every other team
	qualifies. This is the brief's "Team Mode": the losing team is
	eliminated.

	Falling off is not fatal: onFall returns false, so CharacterService
	respawns you at your spawn (the round's checkpoint) and you keep
	painting.

	Each contestant gets:
	  * attribute "Team" = team name (the HUD hint reads it)
	  * a Highlight named "TeamGlow" in their team colour on the character
	    (re-added after a respawn)
	The HUD counter shows every team's tile count, best team first.

	Works on any map whose model has PaintTile parts; Color Clash
	(src/server/Maps/ColorClash.luau) is the first. Team maps must not be
	finals (a final needs one winner) and need minPlayers >= 4.

	Objectives (map field `teamObjective`):
	  "paint"   (default) paint PaintTile floor tiles, as above
	  "collect" glowing pick-ups appear around the map (a StarField, see
	            Util/StarField.luau, using the map's collectSpots,
	            collectAtOnce, collectRespawn and collectColor); each one a
	            member grabs adds 1 to the team's score. Lowest team is out.
	            Each contestant also gets attribute TeamObjective = "collect"
	            so the HUD hint says what to do. See Maps/FireflyField.luau.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Tags = require(ReplicatedStorage.Shared.Tags)
local TeamLogic = require(ReplicatedStorage.Shared.TeamLogic)

local StarField = require(script.Parent.Parent.Util.StarField)

local PAINT_INTERVAL = 0.15 -- seconds between paint checks
local RAY_DOWN = 9 -- studs below the root part to look for a tile
local GLOW_NAME = "TeamGlow"

local Team = {}
Team.id = "Team"
Team.displayName = "Team"
Team.objective = "Paint the floor for your team! The team with the fewest tiles is out."
Team.__index = Team

function Team.new(ctx)
	local self = setmetatable({}, Team)
	self.ctx = ctx
	self.over = false
	self.sinceTick = 0
	self.scores = {} :: { number }
	self.owner = {} :: { [BasePart]: number } -- tile -> team number
	self.painted = {} :: { [any]: number } -- player -> tiles they painted
	self.results = nil :: { qualified: { any }, eliminated: { any } }?
	self.objective = if ctx.map.def.teamObjective == "collect" then "collect" else "paint"
	if self.objective == "collect" then
		local def = ctx.map.def
		self.field = StarField.new(ctx.map.model, ctx.map.origin, def.collectSpots or {}, {
			atOnce = def.collectAtOnce or 10,
			respawn = def.collectRespawn or 2,
			color = def.collectColor,
			name = def.collectName,
		})
	end

	-- Tiles of this map only.
	self.tiles = {}
	for _, tile in CollectionService:GetTagged(Tags.PaintTile) do
		if tile:IsA("BasePart") and tile:IsDescendantOf(ctx.map.model) then
			table.insert(self.tiles, tile)
		end
	end
	self.rayParams = RaycastParams.new()
	self.rayParams.FilterType = Enum.RaycastFilterType.Include
	self.rayParams.FilterDescendantsInstances = self.tiles

	-- Split into teams.
	local count = TeamLogic.teamCount(#ctx.contestants, ctx.qualifyTarget)
	local order = TeamLogic.shuffled(ctx.contestants, math.random)
	self.teamCount = count
	self.teamOf, self.members = TeamLogic.assign(order, count)
	for team = 1, count do
		self.scores[team] = 0
	end
	return self
end

-- Teams that still have someone in the game.
function Team:activeTeams(): { [number]: boolean }
	local active = {}
	for _, team in self.teamOf do
		active[team] = true
	end
	return active
end

function Team:refreshCounter()
	self.ctx.setCounter(TeamLogic.counterText(self.scores, self:activeTeams()))
end

function Team:dress(player)
	local character = player.Character
	if not character or character:FindFirstChild(GLOW_NAME) then
		return
	end
	local info = TeamLogic.Teams[self.teamOf[player]]
	local glow = Instance.new("Highlight")
	glow.Name = GLOW_NAME
	glow.FillColor = info.color
	glow.FillTransparency = 0.65
	glow.OutlineColor = info.color
	glow.OutlineTransparency = 0.1
	glow.DepthMode = Enum.HighlightDepthMode.Occluded
	glow.Parent = character
end

function Team:start()
	for player, team in self.teamOf do
		player:SetAttribute("Team", TeamLogic.Teams[team].name)
		if self.objective == "collect" then
			player:SetAttribute("TeamObjective", "collect")
		end
		self:dress(player)
		self.painted[player] = 0
	end
	if self.field then
		self.field:start()
	end
	self:refreshCounter()
end

function Team:paintUnder(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -RAY_DOWN, 0), self.rayParams)
	local tile = hit and hit.Instance
	if not tile then
		return
	end
	local team = self.teamOf[player]
	local previous = self.owner[tile]
	if previous == team then
		return
	end
	if previous then
		self.scores[previous] -= 1
	end
	self.owner[tile] = team
	self.scores[team] += 1
	self.painted[player] = (self.painted[player] or 0) + 1
	tile.Color = TeamLogic.Teams[team].color
	tile.Material = Enum.Material.SmoothPlastic
	return true
end

-- Collect objective: every pick-up a member grabs scores 1 for the team.
function Team:updateCollect(dt: number)
	local roots = {}
	for player in self.teamOf do
		self:dress(player)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			roots[player] = root.Position
		end
	end
	local changed = false
	for _, player in self.field:update(dt, self.ctx.now(), roots) do
		local team = self.teamOf[player]
		if team then
			self.scores[team] += 1
			self.painted[player] = (self.painted[player] or 0) + 1
			changed = true
		end
	end
	if changed then
		self:refreshCounter()
	end
end

function Team:update(dt: number)
	if self.over then
		return
	end
	if self.field then
		self:updateCollect(dt)
		return
	end
	self.sinceTick += dt
	if self.sinceTick < PAINT_INTERVAL then
		return
	end
	self.sinceTick = 0
	local changed = false
	for player in self.teamOf do
		self:dress(player) -- after a respawn the new character needs it
		if self:paintUnder(player) then
			changed = true
		end
	end
	if changed then
		self:refreshCounter()
	end
end

function Team:finish()
	if self.over then
		return
	end
	self.over = true
	local active = self:activeTeams()
	local loser = TeamLogic.loser(self.scores, active)
	local qualified, eliminated = {}, {}
	-- Qualify winners team by team (best team first), busiest painters
	-- first inside a team, so places read sensibly.
	for _, team in TeamLogic.rank(self.scores, active) do
		local list = {}
		for _, player in self.members[team] do
			if self.teamOf[player] then
				table.insert(list, player)
			end
		end
		table.sort(list, function(a, b)
			return (self.painted[a] or 0) > (self.painted[b] or 0)
		end)
		for _, player in list do
			if team == loser then
				table.insert(eliminated, player)
			else
				table.insert(qualified, player)
				self.ctx.qualify(player)
			end
		end
	end
	self.results = { qualified = qualified, eliminated = eliminated }
end

function Team:isOver(): boolean
	-- Ends early only if fewer than two teams still have players.
	if not self.over then
		local n = 0
		for _ in self:activeTeams() do
			n += 1
		end
		if n < 2 and self.teamCount >= 2 then
			self:finish()
		end
	end
	return self.over
end

function Team:timeUp()
	self:finish()
end

function Team:onPlayerRemoved(player)
	self.teamOf[player] = nil
	self:refreshCounter()
end

function Team:onFall(_player, _reason: string): boolean
	-- Not handled: CharacterService respawns them at their spawn.
	return false
end

function Team:getResults(): ({ any }, { any })
	if not self.over then
		self:finish()
	end
	local r = self.results :: any
	return r.qualified, r.eliminated
end

function Team:cleanup()
	for _, list in self.members do
		for _, player in list do
			pcall(function()
				player:SetAttribute("Team", nil)
				player:SetAttribute("TeamObjective", nil)
				local character = player.Character
				local glow = character and character:FindFirstChild(GLOW_NAME)
				if glow then
					glow:Destroy()
				end
			end)
		end
	end
	table.clear(self.owner)
	if self.field then
		self.field:destroy()
	end
end

return Team
