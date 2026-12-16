--[[
	BotService
	==========
	Creates, places and runs the AI contestants (Phase 8).

	  fill(count)          make `count` bots in the lobby; returns them
	  startRound(map, def) give every bot in the round a plan for this map
	  endRound()           stop steering (round over)
	  clear()              remove every bot (end of a match)

	Each bot is a Bots/Bot (looks like a Player to the match code), a
	Bots/BotBrain (decides) and a Bots/BotBody (senses and steers its
	Humanoid). Bots are listed in Match/Contestants, so the match loop,
	game modes, hazards, checkpoints and spectating all include them.

	Plans come from the map definition:
	  def.botRoute   race maps: points toward +Z (see Shared/BotLogic)
	  def.botArea    survival and team maps: { x, z, radius, margin }
	  def.botKeepMoving  survival maps where standing still is deadly
	A map without them still works: race bots head for the Finish part,
	survival bots wander around the spawns.

	Bots never cheat: no teleporting (except the same checkpoint respawn a
	player gets), no seeing the future, no speed beyond a player's top
	speed. Skill changes how quickly and how well they react, not what
	they are allowed to do.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BotLogic = require(ReplicatedStorage.Shared.BotLogic)
local Config = require(ReplicatedStorage.Shared.Config)
local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local MatchState = require(ReplicatedStorage.Shared.MatchState)
local Tags = require(ReplicatedStorage.Shared.Tags)

local Server = script.Parent.Parent
local Bot = require(Server.Bots.Bot)
local BotBody = require(Server.Bots.BotBody)
local BotBrain = require(Server.Bots.BotBrain)
local Contestants = require(Server.Match.Contestants)
local AppearanceService = require(script.Parent.AppearanceService)
local CharacterService = require(script.Parent.CharacterService)
local LobbyBuilder = require(script.Parent.LobbyBuilder)
local RespawnService = require(script.Parent.RespawnService)

local BotService = {}

local B = Config.Bots
local Attr = MatchState.Attr
local Status = MatchState.Status

type Entry = { bot: any, brain: any, connections: { RBXScriptConnection } }

local entries: { Entry } = {}
local nextId = 1
local rng = Random.new()
local function rand(): number
	return rng:NextNumber()
end

--------------------------------------------------------------------------
-- Looks
--------------------------------------------------------------------------

-- Every bot gets its own body colour; some also wear shop items.
local function randomOutfit(): { [string]: string }
	local equipped = table.clone(Cosmetics.Defaults)
	for _, category in Cosmetics.Categories do
		if category == "Color" or rand() < B.CosmeticChance then
			local items = Cosmetics.byCategory(category)
			if #items > 0 then
				equipped[category] = items[rng:NextInteger(1, #items)].id
			end
		end
	end
	return equipped
end

--------------------------------------------------------------------------
-- Spawning
--------------------------------------------------------------------------

local spawnEntry: (entry: Entry, cframe: CFrame) -> ()

local function respawnPoint(bot: any): CFrame
	local status = bot:GetAttribute(Attr.Status)
	local checkpoint = RespawnService.getCheckpoint(bot)
	if status == Status.Contestant and checkpoint then
		return checkpoint
	end
	return LobbyBuilder.randomSpot()
end

function spawnEntry(entry: Entry, cframe: CFrame)
	for _, connection in entry.connections do
		connection:Disconnect()
	end
	table.clear(entry.connections)

	local bot = entry.bot
	local character = bot:spawn(cframe)
	if not character then
		return
	end
	CharacterService.setupCharacter(character)
	local humanoid = character:FindFirstChildOfClass("Humanoid") :: Humanoid
	-- setupCharacter sets the player start speed; bots keep a steady pace
	-- (players accelerate on the client, bots can't).
	humanoid.WalkSpeed = Config.Movement.MaxSpeed * bot.profile.speedFactor
	AppearanceService.dressWith(bot, character, { equipped = bot.equipped })
	entry.brain:attach(character)

	table.insert(
		entry.connections,
		humanoid.Died:Connect(function()
			task.delay(B.RespawnDelay, function()
				if bot.alive and bot.Character == character then
					spawnEntry(entry, respawnPoint(bot))
				end
			end)
		end)
	)
end

local function createBot(name: string): Entry
	local id = nextId
	nextId += 1
	local profile = BotLogic.profile(BotLogic.skillFor(rand, B.AverageSkill), rand)
	local bot = Bot.new(id, name, profile, randomOutfit())
	bot:SetAttribute(Attr.Status, Status.Lobby)
	local entry: Entry = { bot = bot, brain = BotBrain.new(bot), connections = {} }
	-- The champion crown takes the hat's place, as it does for players.
	table.insert(
		entry.connections,
		bot:GetAttributeChangedSignal(Attr.Crowned):Connect(function()
			if bot.Character then
				AppearanceService.dressWith(bot, bot.Character, { equipped = bot.equipped })
			end
		end)
	)
	return entry
end

-- Make `count` new bots in the lobby. Yields while rigs are built.
function BotService.fill(count: number): { any }
	local made = {}
	if count <= 0 then
		return made
	end
	local taken = {}
	for _, contestant in Contestants.all() do
		taken[contestant.DisplayName] = true
	end
	local names = BotLogic.names(count + 8, rand)
	for _, name in names do
		if #made >= count then
			break
		end
		if not taken[name] then
			taken[name] = true
			local entry = createBot(name)
			table.insert(entries, entry)
			Contestants.addBot(entry.bot)
			spawnEntry(entry, LobbyBuilder.randomSpot())
			if entry.bot.Character then
				table.insert(made, entry.bot)
			else
				-- Couldn't build a rig: drop this bot quietly.
				Contestants.removeBot(entry.bot)
				entry.bot:destroy()
				table.remove(entries, #entries)
			end
		end
	end
	return made
end

--------------------------------------------------------------------------
-- Plans
--------------------------------------------------------------------------

local function findFinish(model: Model): BasePart?
	for _, part in CollectionService:GetTagged(Tags.Finish) do
		if part:IsA("BasePart") and part:IsDescendantOf(model) then
			return part
		end
	end
	return nil
end

-- Race plan: the map's route, or straight at the finish line.
local function racePlan(loaded: any, def: any, profile: BotLogic.Profile): any
	local route = def.botRoute
	if not route then
		local finish = findFinish(loaded.model)
		if finish then
			local localPos = finish.Position - loaded.origin
			route = { { x = localPos.X, z = localPos.Z + 2, spread = finish.Size.X * 0.6 } }
		else
			route = {}
		end
	end
	return {
		kind = "race",
		origin = loaded.origin,
		steps = BotLogic.planRoute(route, profile, rand),
		-- A watcher light the bot must obey (Midnight Museum), if any.
		light = def.botLight and loaded.model:FindFirstChild(def.botLight, true),
	}
end

-- Survival plan: the map's area, or a circle around the spawn points.
local function survivePlan(loaded: any, def: any): any
	local area = def.botArea
	if not area then
		local sum = Vector3.zero
		for _, spawn in loaded.spawns do
			sum += spawn.Position
		end
		local center = sum / math.max(#loaded.spawns, 1)
		local radius = 8
		for _, spawn in loaded.spawns do
			radius = math.max(radius, (spawn.Position - center).Magnitude + 4)
		end
		local localCenter = center - loaded.origin
		area = { x = localCenter.X, z = localCenter.Z, radius = radius, margin = 4 }
	end
	return {
		kind = "survive",
		origin = loaded.origin,
		area = area,
		keepMoving = def.botKeepMoving == true,
		-- Islands arena: jump gaps instead of turning back at them.
		hopGaps = def.botHopGaps == true,
	}
end

-- Crown plan: wander the island, but head for the gold circle (which
-- anyone can see) once the bot has noticed where it is.
local function crownPlan(loaded: any, def: any): any
	local plan = survivePlan(loaded, def)
	local zone = loaded.model:FindFirstChild("CrownZone")
	plan.goal = zone and zone.PrimaryPart
	plan.goalRadius = (def.crownRadius or 7) * 0.6
	return plan
end

-- Hot Bomb plan: wander the arena, but chase bomb-free players while
-- holding a bomb and run from nearby holders while not. Bots only read
-- what a player sees: positions and who has a bomb over their head.
local function bombPlan(loaded: any, def: any): any
	local plan = survivePlan(loaded, def)
	plan.bomb = true
	plan.others = Contestants.all
	return plan
end

-- Freeze Tag plan: wander; Frosters chase Runners, Runners flee Frosters
-- and thaw frozen Runners (BotBrain._freeze reads FreezeRole).
local function freezePlan(loaded: any, def: any): any
	local plan = survivePlan(loaded, def)
	plan.freeze = true
	plan.others = Contestants.all
	return plan
end

-- Collection plan: wander, but head for stars the bot can see (the
-- "Collectibles" folder the mode fills), using the map's botVia waypoints.
local function collectPlan(loaded: any, def: any): any
	local plan = survivePlan(loaded, def)
	plan.collect = function(): { BasePart }
		local folder = loaded.model:FindFirstChild("Collectibles")
		return if folder then folder:GetChildren() :: any else {}
	end
	plan.via = def.botVia
	return plan
end

-- Pad Grab plan: wander, and when pads light up head for a free one (the
-- "GrabPads" folder the mode fills; BotBrain._pads).
local function padsPlan(loaded: any, def: any): any
	local plan = survivePlan(loaded, def)
	plan.pads = function(): { BasePart }
		local folder = loaded.model:FindFirstChild("GrabPads")
		return if folder then folder:GetChildren() :: any else {}
	end
	plan.padRadius = (def.padSize or 7) / 2
	return plan
end

function BotService.startRound(loaded: any, def: any)
	for _, entry in entries do
		local bot = entry.bot
		if bot:GetAttribute(Attr.Status) == Status.Contestant then
			-- Survival and Team rounds (or any map with an area and no route)
			-- wander; everything else races.
			if def.mode == "Crown" then
				entry.brain:setPlan(crownPlan(loaded, def))
			elseif def.mode == "Bomb" then
				entry.brain:setPlan(bombPlan(loaded, def))
			elseif def.mode == "Freeze" then
				entry.brain:setPlan(freezePlan(loaded, def))
			elseif def.mode == "Pads" then
				entry.brain:setPlan(padsPlan(loaded, def))
			elseif def.mode == "Collect" or (def.mode == "Team" and def.teamObjective == "collect") then
				entry.brain:setPlan(collectPlan(loaded, def))
			elseif def.mode == "Survival" or def.mode == "Team" or (def.botArea and not def.botRoute) then
				entry.brain:setPlan(survivePlan(loaded, def))
			else
				entry.brain:setPlan(racePlan(loaded, def, bot.profile))
			end
		else
			entry.brain:setPlan({ kind = "idle" })
		end
	end
end

function BotService.endRound()
	for _, entry in entries do
		entry.brain:setPlan({ kind = "idle" })
	end
end

-- Remove every bot (end of a match).
function BotService.clear()
	for _, entry in entries do
		for _, connection in entry.connections do
			connection:Disconnect()
		end
		Contestants.removeBot(entry.bot)
		RespawnService.clearCheckpoint(entry.bot)
		entry.bot:destroy()
	end
	table.clear(entries)
end

function BotService.count(): number
	return #entries
end

--------------------------------------------------------------------------
-- Thinking
--------------------------------------------------------------------------

function BotService.start()
	-- Each bot thinks every ThinkInterval seconds; bots are spread across
	-- frames so 20 bots don't all raycast on the same frame.
	local cursor = 1
	local carry = 0
	RunService.Heartbeat:Connect(function(dt)
		local count = #entries
		if count == 0 then
			return
		end
		local now = os.clock()
		BotBody.refreshShared(now)
		-- How many bots to update this frame so each gets ~1/ThinkInterval updates a second.
		carry += count * dt / B.ThinkInterval
		local budget = math.min(math.floor(carry), count)
		carry -= budget
		for _ = 1, budget do
			if cursor > #entries then
				cursor = 1
			end
			local entry = entries[cursor]
			cursor += 1
			if entry then
				local ok, err = pcall(entry.brain.update, entry.brain, now)
				if not ok then
					warn("[BotService] bot update failed:", err)
				end
			end
		end
	end)
end

return BotService
