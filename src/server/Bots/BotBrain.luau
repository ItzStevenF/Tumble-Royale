--[[
	BotBrain (server)
	=================
	Decides what one bot does, about ten times a second. It only steers
	(Humanoid:Move) and jumps (Humanoid.Jump), the same controls a player
	has, so bots can be knocked over, miss jumps and fall like anyone.

	Plans (set by BotService when a round starts):
	  { kind = "idle" }
	  { kind = "race", origin = Vector3, steps = { BotLogic.Step } }
	      follow the map's botRoute toward +Z; doors are tried one by one,
	      stepping pads are picked from what the bot can see
	  { kind = "survive", origin = Vector3, area = { x, z, radius, margin },
	    keepMoving = boolean }
	      wander to safe spots inside the area; hop moving low beams
	      (Crown adds `goal`; Hot Bomb adds `bomb = true` and `others`,
	      see _bomb; Collection adds `collect` and `via`, see _collect)

	Believable, not perfect: every reaction waits for the bot's reaction
	time and can come late or not at all (BotLogic.reactionDelay); now and
	then a bot hesitates; stuck bots jump and try another line.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BombLogic = require(ReplicatedStorage.Shared.BombLogic)
local BotLogic = require(ReplicatedStorage.Shared.BotLogic)
local CollectLogic = require(ReplicatedStorage.Shared.CollectLogic)
local MatchState = require(ReplicatedStorage.Shared.MatchState)
local MathUtil = require(ReplicatedStorage.Shared.MathUtil)
local StatueLogic = require(ReplicatedStorage.Shared.StatueLogic)

local BotBody = require(script.Parent.BotBody)

local BotBrain = {}
BotBrain.__index = BotBrain

local Status = MatchState.Status
local DOOR_HEIGHT = 4 -- where bots look to see if a door is open

function BotBrain.new(bot: any)
	local rng = Random.new()
	local self = setmetatable({
		bot = bot,
		rng = rng,
		rand = function()
			return rng:NextNumber()
		end,
		body = nil :: any,
		plan = { kind = "idle" },
		index = 1,
		jumpAt = nil :: number?,
		noticedUntil = 0,
		dodge = Vector3.zero,
		dodgeUntil = 0,
		pauseUntil = 0,
		nextHesitationCheck = 0,
		progress = BotLogic.newProgress(0, os.clock()),
		target = nil :: Vector3?,
		targetUntil = 0,
		dangerNoticeAt = nil :: number?, -- when the bot notices its own floor is going
		dangerHandled = false,
		seat = nil :: BasePart?, -- Pad Grab: the lit pad the bot is heading for
		seatNoticeAt = nil :: number?,
		thawNoticeAt = nil :: number?, -- Freeze Tag: when the bot notices a frozen runner
		door = nil :: number?,
		doorTried = {} :: { boolean },
		pad = nil :: number?,
		doorSince = 0,
		lastZ = 0,
	}, BotBrain)
	return self
end

function BotBrain.attach(self: any, character: Model)
	self.body = BotBody.new(character)
	self.jumpAt = nil
	-- After a respawn, carry on from the nearest step ahead.
	if self.plan.kind == "race" then
		task.defer(function()
			if self.body and self.body:alive() then
				local localZ = (self.body.root.Position - self.plan.origin).Z
				self.index = BotLogic.resumeIndex(self.plan.steps, localZ)
				self.door = nil
				self.pad = nil
			end
		end)
	end
end

function BotBrain.setPlan(self: any, plan: any)
	self.plan = plan
	self.index = 1
	self.door = nil
	self.doorTried = {}
	self.pad = nil
	self.goalSeen = nil
	self.goalNoticeAt = nil
	self.target = nil
	self.dangerNoticeAt = nil
	self.dangerHandled = false
	self.seat = nil
	self.seatNoticeAt = nil
	self.jumpAt = nil
	self.lightSeen = nil
	self.lightHoldFrom = nil
	self.lightGoAt = nil
	self.progress = BotLogic.newProgress(-math.huge, os.clock())
end

-- Midnight Museum: the watcher's light (plan.light, a part whose "Light"
-- attribute is what its colour shows). After its reaction time the bot
-- stops for amber/red and starts again for green; a bot that misses the
-- amber stops late and can be caught, like a player. Returns true while
-- the bot should stand still.
function BotBrain._obeyLight(self: any, now: number): boolean
	local state = self.plan.light:GetAttribute("Light")
	if state ~= self.lightSeen then
		local delay = StatueLogic.botReaction(state, BotLogic.reactionDelay(self.bot.profile, self.rand))
		if state == "go" then
			self.lightHoldFrom = nil
			self.lightGoAt = now + delay
		elseif state == "warn" or not self.lightHoldFrom then
			self.lightHoldFrom = now + delay
		end
		self.lightSeen = state
	end
	local hold = (self.lightHoldFrom ~= nil and now >= self.lightHoldFrom) or (self.lightGoAt ~= nil and now < self.lightGoAt)
	if hold then
		-- Standing still on purpose isn't being stuck.
		local localZ = (self.body.root.Position - self.plan.origin).Z
		self.progress = BotLogic.newProgress(localZ, now)
	end
	return hold
end

--------------------------------------------------------------------------
-- Helpers
--------------------------------------------------------------------------

-- Decide to jump after the bot's reaction time (if it notices at all).
function BotBrain._react(self: any, now: number, scale: number?)
	if self.jumpAt or now < self.noticedUntil then
		return
	end
	-- One decision per hazard: don't re-roll a miss every tick.
	self.noticedUntil = now + 0.6
	local delay = BotLogic.reactionDelay(self.bot.profile, self.rand)
	if delay then
		self.jumpAt = now + delay * (scale or 1)
	end
end

function BotBrain._sidestep(self: any, direction: Vector3, now: number, seconds: number)
	local side = Vector3.new(-direction.Z, 0, direction.X)
	if self.rng:NextNumber() < 0.5 then
		side = -side
	end
	self.dodge = side * 0.9
	self.dodgeUntil = now + seconds
end

-- Shared reflexes for any plan moving in `direction`.
function BotBrain._reflexes(self: any, direction: Vector3, now: number, avoidGaps: boolean)
	local body = self.body
	-- Arenas made of islands (Lily Lagoon): jump the gaps, as in a race.
	if self.plan.hopGaps then
		avoidGaps = false
	end
	if body:grounded() then
		if body:gapAhead(direction, 3.5) and not body:gapAhead(direction, 1) then
			if avoidGaps then
				self.target = nil -- survival: pick somewhere else instead
			elseif now >= self.pauseUntil then
				-- Wind in its face shortens a jump, and a ship or platform
				-- may not have come round yet; patient bots wait, like a
				-- player watching the fan lights or the next deck.
				local headwind = -body:windDrift():Dot(direction)
				local pos = body.root.Position
				local landingSeen = false
				-- In low gravity a jump carries much farther, so look farther.
				local reach = if body:gravityFactor() < 1 then { 5, 10, 15, 20 } else { 5, 7, 9 }
				for _, distance in reach do
					if body:groundAt(pos + direction * distance, 10) then
						landingSeen = true
						break
					end
				end
				if BotLogic.waitsAtGap(headwind, landingSeen, self.bot.profile, self.rand) then
					self.jumpAt = nil
					self.pauseUntil = now + 0.5
				else
					self:_react(now, 0.4) -- gaps need quick feet
				end
			end
		end
		local obstacle = body:obstacleAhead(direction, 3)
		if obstacle == "low" then
			self:_react(now, 0.5)
		elseif obstacle == "wall" and now > self.dodgeUntil then
			self:_sidestep(direction, now, 0.8)
		end
	end
	for _, threat in body:threats(9) do
		if threat.approaching then
			if threat.low then
				self:_react(now)
			elseif threat.high and now > self.dodgeUntil and self.rng:NextNumber() < self.bot.profile.skill then
				-- Can't dive under like a player; good bots step out of the way.
				self:_sidestep(direction, now, 0.6)
			end
		end
	end
	if self.jumpAt and now >= self.jumpAt then
		self.jumpAt = nil
		body:jump()
	end
end

--------------------------------------------------------------------------
-- Plans
--------------------------------------------------------------------------
function BotBrain._race(self: any, now: number): Vector3?
	local plan = self.plan
	local body = self.body
	local pos = body.root.Position
	local localPos = pos - plan.origin

	-- Sent back to a checkpoint: jump back in the step list.
	if localPos.Z < self.lastZ - 8 then
		self.index = BotLogic.resumeIndex(plan.steps, localPos.Z)
		self.door = nil
		self.pad = nil
		self.progress = BotLogic.newProgress(localPos.Z, now)
	end
	self.lastZ = localPos.Z

	local step = plan.steps[self.index]
	while step and localPos.Z > step.z + (if step.kind == "doors" then 2 else -1) do
		self.index += 1
		self.door = nil
		self.doorTried = {}
		self.pad = nil
		step = plan.steps[self.index]
	end
	if not step then
		-- Past the last step: keep running forward to the finish.
		return Vector3.zAxis
	end

	local target: Vector3
	if step.kind == "doors" then
		local xs = step.xs :: { number }
		if not self.door then
			local looksOpen = {}
			for i, x in xs do
				local eye = plan.origin + Vector3.new(x, body:feetY() - plan.origin.Y + DOOR_HEIGHT, step.z - 6)
				looksOpen[i] = body:clearAt(eye, Vector3.zAxis, 8)
			end
			self.door = BotLogic.chooseDoor(xs, looksOpen, self.doorTried, localPos.X, self.bot.profile, self.rand)
			self.doorSince = now
		end
		target = plan.origin + Vector3.new(xs[self.door], 0, step.z + 4)
		-- Bumped a solid door: try another one.
		if localPos.Z > step.z - 3 and now - self.doorSince > self.bot.profile.patience then
			self.doorTried[self.door] = true
			self.door = nil
		end
	elseif step.kind == "pads" then
		-- Stepping pads: look at the row (which pads are gone, which show a
		-- footprint) and pick one. Only what a player could see is used.
		local xs = step.xs :: { number }
		local function padPoint(i: number): Vector3
			return plan.origin + Vector3.new(xs[i], 0, step.z)
		end
		if self.pad and not body:groundAt(padPoint(self.pad)) then
			self.pad = nil -- it dropped away in front of us
		end
		if not self.pad then
			local gone, stepped = {}, {}
			for i in xs do
				local hit = body:groundAt(padPoint(i))
				gone[i] = hit == nil
				stepped[i] = hit ~= nil and hit.Instance:GetAttribute("Stepped") == true
			end
			self.pad = BotLogic.choosePad(xs, gone, stepped, localPos.X, self.bot.profile, self.rand)
		end
		target = if self.pad then padPoint(self.pad) else plan.origin + Vector3.new(localPos.X, 0, step.z)
	else
		target = plan.origin + Vector3.new(step.x, 0, step.z)
	end

	-- Stuck on something: hop and try a slightly different line.
	if BotLogic.stuckFor(self.progress, localPos.Z, now, 1.5) > 2.5 then
		self.progress = BotLogic.newProgress(localPos.Z, now)
		body:jump()
		self:_sidestep(Vector3.zAxis, now, 1)
	end

	local direction = MathUtil.flatUnit(target - pos, Vector3.zAxis)
	self:_reflexes(direction, now, false)
	return direction
end

-- Chase one of `prey` (positions, with `keys` the players they belong
-- to): the target is re-picked now and then after a reaction delay, and
-- weaker bots often pick badly (BombLogic.pickChase). Shared by Hot Bomb
-- holders and Freeze Tag Frosters. Returns nil when there's no one to chase.
local FLEE_RADIUS = 18
function BotBrain._chase(self: any, now: number, prey: { Vector3 }, keys: { any }): Vector3?
	local pos = self.body.root.Position
	local chased = self.bombTarget
	local stillThere = false
	for _, key in keys do
		if key == chased then
			stillThere = true
		end
	end
	if not stillThere or now >= (self.bombRepickAt or 0) then
		local index = BombLogic.pickChase(pos, prey, self.bot.profile, self.rand)
		self.bombTarget = index and keys[index]
		local delay = BotLogic.reactionDelay(self.bot.profile, self.rand) or 1.2
		self.bombRepickAt = now + 1.5 + delay * 2
	end
	local target = self.bombTarget
	local character = target and target.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return nil
	end
	local direction = MathUtil.flatUnit(root.Position - pos, Vector3.zAxis)
	self:_reflexes(direction, now, true)
	return direction
end

-- Run from `threats` (positions) that come within FLEE_RADIUS, once the
-- bot notices (its reaction time), staying inside the plan's area.
-- Returns nil when nothing is close.
function BotBrain._flee(self: any, now: number, threats: { Vector3 }): Vector3?
	local plan = self.plan
	local pos = self.body.root.Position
	local near = {}
	for _, h in threats do
		if MathUtil.flat(h - pos).Magnitude < FLEE_RADIUS then
			table.insert(near, h)
		end
	end
	if #near == 0 then
		self.fleeNoticeAt = nil
		return nil
	end
	if not self.fleeNoticeAt then
		self.fleeNoticeAt = now + (BotLogic.reactionDelay(self.bot.profile, self.rand) or 0.8)
	end
	if now < self.fleeNoticeAt then
		return nil
	end
	local area = plan.area
	local center = plan.origin + Vector3.new(area.x, 0, area.z)
	local goal = BombLogic.fleePoint(pos, near, center, area.radius - (area.margin or 4), 8)
	local direction = MathUtil.flatUnit(goal - pos, Vector3.zAxis)
	self:_reflexes(direction, now, true)
	return direction
end

-- The other contestants still in the round, with their root parts.
function BotBrain._rivals(self: any): { { player: any, root: BasePart } }
	local out = {}
	for _, other in self.plan.others() do
		if other ~= self.bot and MatchState.getStatus(other) == Status.Contestant then
			local character = other.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root then
				table.insert(out, { player = other, root = root })
			end
		end
	end
	return out
end

-- Hot Bomb: holding a bomb, go after a bomb-free player; not holding one,
-- run from holders that come close. Returns nil to fall back to wandering.
function BotBrain._bomb(self: any, now: number): Vector3?
	local free, freeKeys, holders = {}, {}, {}
	for _, rival in self:_rivals() do
		if rival.player:GetAttribute("HasBomb") == true then
			table.insert(holders, rival.root.Position)
		else
			table.insert(free, rival.root.Position)
			table.insert(freeKeys, rival.player)
		end
	end
	if self.bot:GetAttribute("HasBomb") == true then
		return self:_chase(now, free, freeKeys)
	end
	return self:_flee(now, holders)
end

-- Freeze Tag: a Froster chases free Runners. A Runner runs from Frosters
-- that come close; otherwise, once it notices a frozen Runner nearby
-- (reaction time), it goes and stands next to them to thaw them out. It
-- reads only FreezeRole, which players see as the blue glow and the ice.
local THAW_SEEK = 26 -- how far a bot looks for someone to thaw
function BotBrain._freeze(self: any, now: number): Vector3?
	local role = self.bot:GetAttribute("FreezeRole")
	if role ~= "froster" and role ~= "runner" then
		return nil
	end
	local runners, runnerKeys, frosters, frozen = {}, {}, {}, {}
	for _, rival in self:_rivals() do
		local other = rival.player:GetAttribute("FreezeRole")
		if other == "runner" then
			table.insert(runners, rival.root.Position)
			table.insert(runnerKeys, rival.player)
		elseif other == "froster" then
			table.insert(frosters, rival.root.Position)
		elseif other == "frozen" then
			table.insert(frozen, rival.root.Position)
		end
	end
	if role == "froster" then
		return self:_chase(now, runners, runnerKeys)
	end
	local away = self:_flee(now, frosters)
	if away then
		self.thawNoticeAt = nil
		return away
	end
	-- Nobody chasing: help the nearest frozen Runner, if one is close.
	local pos = self.body.root.Position
	local best, bestDistance = nil, THAW_SEEK
	for _, p in frozen do
		local d = MathUtil.flat(p - pos).Magnitude
		if d < bestDistance then
			best, bestDistance = p, d
		end
	end
	if not best then
		self.thawNoticeAt = nil
		return nil
	end
	if not self.thawNoticeAt then
		self.thawNoticeAt = now + (BotLogic.reactionDelay(self.bot.profile, self.rand) or 1.5)
	end
	if now < self.thawNoticeAt then
		return nil
	end
	if bestDistance < 2.5 then
		self.pauseUntil = now + 0.2 -- next to them: stay put while they thaw
		return Vector3.zero
	end
	local direction = MathUtil.flatUnit(best - pos, Vector3.zAxis)
	self:_reflexes(direction, now, true)
	return direction
end

-- Collection: notice the stars (after a reaction delay), pick one it can
-- walk to, and go for it, through the map's waypoint if it gives one.
-- Returns nil to fall back to wandering.
function BotBrain._collect(self: any, now: number): Vector3?
	local plan = self.plan
	local pos = self.body.root.Position
	local star = self.collectStar
	if star and not star.Parent then
		star = nil -- someone grabbed it (or it was us)
		self.collectStar = nil
	end
	if not star then
		if not self.collectNoticeAt then
			local delay = BotLogic.reactionDelay(self.bot.profile, self.rand) or 1
			self.collectNoticeAt = now + delay + BotLogic.hesitation(self.bot.profile, self.rand)
		end
		if now < self.collectNoticeAt then
			return nil
		end
		self.collectNoticeAt = nil
		local stars = plan.collect()
		local positions = {}
		for _, s in stars do
			table.insert(positions, s.Position)
		end
		local index = CollectLogic.pickItem(pos, positions, 4, self.bot.profile, self.rand)
		star = index and stars[index]
		self.collectStar = star
		if not star then
			return nil
		end
	end
	local goal = star.Position
	if plan.via then
		local waypoint = plan.via(pos - plan.origin, goal - plan.origin)
		if waypoint then
			goal = plan.origin + waypoint
		end
	end
	local direction = MathUtil.flatUnit(goal - pos, Vector3.zAxis)
	self:_reflexes(direction, now, true)
	return direction
end

-- Pad Grab: once the bot notices the pads lit up (its reaction time),
-- head for a free lit pad (usually the nearest; weaker bots sometimes a
-- worse one), pick another if someone claims it first, and stand still
-- once on it. Only the pads' Lit / Claimed state is used, which players
-- see as colours. Returns nil while the pads are dark (wander as usual).
function BotBrain._pads(self: any, now: number): Vector3?
	local plan = self.plan
	local pos = self.body.root.Position
	local lit = {}
	for _, pad in plan.pads() do
		if pad:GetAttribute("Lit") == true then
			table.insert(lit, pad)
		end
	end
	if #lit == 0 then
		self.seat = nil
		self.seatNoticeAt = nil
		return nil
	end
	if not self.seatNoticeAt then
		local delay = BotLogic.reactionDelay(self.bot.profile, self.rand) or 1
		self.seatNoticeAt = now + delay + BotLogic.hesitation(self.bot.profile, self.rand)
	end
	if now < self.seatNoticeAt then
		return nil
	end
	local seat = self.seat
	if seat then
		local onIt = MathUtil.flat(seat.Position - pos).Magnitude <= plan.padRadius
		if not seat.Parent or seat:GetAttribute("Lit") ~= true or (seat:GetAttribute("Claimed") == true and not onIt) then
			-- Someone got there first: a short moment to look for another.
			seat = nil
			self.seat = nil
			self.seatNoticeAt = now + (BotLogic.reactionDelay(self.bot.profile, self.rand) or 1) * 0.5
			return nil
		end
	end
	if not seat then
		local free, positions = {}, {}
		for _, pad in lit do
			if pad:GetAttribute("Claimed") ~= true then
				table.insert(free, pad)
				table.insert(positions, pad.Position)
			end
		end
		local index = CollectLogic.pickItem(pos, positions, 6, self.bot.profile, self.rand)
		seat = index and free[index]
		self.seat = seat
		if not seat then
			return nil -- every pad is taken: wander (and hope)
		end
	end
	if MathUtil.flat(seat.Position - pos).Magnitude < plan.padRadius * 0.45 then
		self.pauseUntil = now + 0.2 -- on it: stand still
		return Vector3.zero
	end
	local direction = MathUtil.flatUnit(seat.Position - pos, Vector3.zAxis)
	self:_reflexes(direction, now, true)
	return direction
end

function BotBrain._survive(self: any, now: number): Vector3?
	local plan = self.plan
	local body = self.body
	local pos = body.root.Position
	if plan.pads then
		local direction = self:_pads(now)
		if direction then
			self.target = nil
			return direction
		end
	end
	if plan.collect then
		local direction = self:_collect(now)
		if direction then
			self.target = nil
			return direction
		end
	end
	if plan.freeze then
		local direction = self:_freeze(now)
		if direction then
			self.target = nil
			return direction
		end
	end
	if plan.bomb then
		local direction = self:_bomb(now)
		if direction then
			self.target = nil -- wander from scratch once the chase ends
			return direction
		end
	end
	-- Standing on floor that is visibly about to go (cracked ice, a tile
	-- glowing red): once the bot notices (its reaction time, sometimes
	-- slow), it stops dawdling and picks somewhere safe, as a player would
	-- step off. groundAt already treats a `Danger` floor as no floor.
	if body:grounded() then
		local underfoot = body:groundAt(pos, 4)
		if not underfoot or underfoot.Instance:GetAttribute("Cracked") == true then
			if not self.dangerNoticeAt then
				local delay = BotLogic.reactionDelay(self.bot.profile, self.rand) or 1.2
				self.dangerNoticeAt = now + delay
			elseif now >= self.dangerNoticeAt and not self.dangerHandled then
				self.dangerHandled = true
				self.pauseUntil = 0
				self.target = nil
			end
		else
			self.dangerNoticeAt = nil
			self.dangerHandled = false
		end
	end
	local area = plan.area
	local skipGroundCheck = false
	if plan.goal and plan.goal.Parent then
		-- Crown mode: follow the visible goal, but only after noticing it
		-- moved (reaction time, sometimes slow), like a player would.
		local goal = plan.goal.Position - plan.origin
		if not self.goalSeen or MathUtil.flat(goal - self.goalSeen).Magnitude > 4 then
			if not self.goalNoticeAt then
				local delay = BotLogic.reactionDelay(self.bot.profile, self.rand) or 1.5
				self.goalNoticeAt = now + delay + BotLogic.hesitation(self.bot.profile, self.rand)
			elseif now >= self.goalNoticeAt then
				self.goalSeen = goal
				self.goalNoticeAt = nil
				self.target = nil
			end
		end
		if self.goalSeen then
			area = { x = self.goalSeen.X, z = self.goalSeen.Z, radius = plan.goalRadius, margin = 0 }
			skipGroundCheck = true -- the zone may sit on a terrace above us
		end
	end
	-- Ground under the target cracked or gone (Ice Breaker, Last Tile):
	-- pick somewhere else. Cracks are a visible warning, like for players.
	if self.target and not skipGroundCheck then
		local under = body:groundAt(self.target, 4)
		if not under or under.Instance:GetAttribute("Cracked") == true then
			self.target = nil
		end
	end
	local reached = self.target and MathUtil.flat(self.target - pos).Magnitude < 2.5
	if not self.target or reached or now > self.targetUntil then
		if reached and not plan.keepMoving and self.rng:NextNumber() < 0.5 then
			-- Stand still for a moment, like a person catching their breath.
			self.pauseUntil = now + 0.5 + self.rng:NextNumber() * 1.5
		end
		for _ = 1, 6 do
			local x, z = BotLogic.wanderPoint(area.x, area.z, area.radius, area.margin, self.bot.profile, self.rand)
			local candidate = plan.origin + Vector3.new(x, 0, z)
			local ground = if skipGroundCheck then nil else body:groundAt(candidate, 4)
			if skipGroundCheck or (ground and ground.Instance:GetAttribute("Cracked") ~= true) then
				self.target = candidate
				break
			end
		end
		self.targetUntil = now + (if plan.keepMoving then 1.2 else 3) + self.rng:NextNumber() * 2
	end
	if not self.target then
		return nil
	end
	local direction = MathUtil.flatUnit(self.target - pos, Vector3.zAxis)
	self:_reflexes(direction, now, true)
	return direction
end

--------------------------------------------------------------------------

function BotBrain.update(self: any, now: number)
	local body = self.body
	if not body or not body:alive() then
		return
	end
	body:react(now)
	local bot = self.bot
	if bot:GetAttribute(MatchState.Attr.Frozen) or self.plan.kind == "idle" then
		body:move(Vector3.zero)
		return
	end
	local status = bot:GetAttribute(MatchState.Attr.Status)
	if status ~= Status.Contestant then
		body:move(Vector3.zero)
		return
	end
	if self.plan.light and self:_obeyLight(now) then
		body:move(Vector3.zero)
		return
	end
	-- The odd moment of hesitation.
	if now >= self.nextHesitationCheck then
		self.nextHesitationCheck = now + 2
		local pause = BotLogic.hesitation(bot.profile, self.rand)
		if pause > 0 then
			self.pauseUntil = now + pause
		end
	end
	local direction: Vector3?
	if self.plan.kind == "race" then
		direction = self:_race(now)
	elseif self.plan.kind == "survive" then
		direction = self:_survive(now)
	end
	if not direction or now < self.pauseUntil then
		body:move(Vector3.zero)
		return
	end
	if now < self.dodgeUntil then
		direction = MathUtil.flatUnit(direction + self.dodge, direction)
	end
	body:move(direction)
end

return BotBrain
