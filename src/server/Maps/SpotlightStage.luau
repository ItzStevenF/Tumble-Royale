--[[
	Spotlight Stage (survival)
	==========================
	A round theatre stage high above the orchestra pit. Every few seconds
	the lights go out over one wedge of the stage: those tiles glow red
	for a moment, then drop away. Twice in the round there is a "curtain
	call" and the whole outer ring that is left folds away, so the stage
	keeps shrinking. A sweeper turns over the centre, which never drops.
	Fall and you're out.

	Layout (relative to the map origin, the stage's centre):
	  centre     a disc 12 across, top at y 0, never drops, with a sweeper
	             16 long turning over it
	  rings      four rings of tiles, top at y 0:
	               ring 1  6..14 out, 8 tiles
	               ring 2 14..22 out, 12 tiles
	               ring 3 22..30 out, 16 tiles
	               ring 4 30..38 out, 20 tiles
	  spawns     a ring of 24 at radius 34 (on ring 4)
	  lamps      eight spotlight lamps around the stage; the one nearest a
	             blackout goes dark while its tiles glow red
	  pit        y -20 (Hazard: touching it knocks you out)

	The rules (tile layout, wedges, timings) are in Shared/StageLogic.luau
	and unit-tested. A tile about to drop gets the attribute Danger = true:
	the same warning players see as the red glow (bots treat it as a gap
	and step off).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StageLogic = require(ReplicatedStorage.Shared.StageLogic)

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local C = Build.Colors

local RINGS = {
	{ inner = 6, outer = 14, slices = 8 },
	{ inner = 14, outer = 22, slices = 12 },
	{ inner = 22, outer = 30, slices = 16 },
	{ inner = 30, outer = 38, slices = 20 },
}
local CENTRE_RADIUS = 6
local STAGE_COLORS = { Color3.fromRGB(150, 90, 60), Color3.fromRGB(175, 110, 75) }
local WARN_COLOR = Color3.fromRGB(255, 60, 60)
local LAMP_ON = Color3.fromRGB(255, 240, 180)
local LAMP_OFF = Color3.fromRGB(60, 60, 70)
local PIT = Color3.fromRGB(40, 20, 50)
local LAMP_COUNT = 8
local LAMP_RADIUS = 46

-- Timings (seconds).
local FIRST_BLACKOUT = 5
local SLOW, FAST, RAMP = 6, 2.5, 70
local BLACKOUT_HALF_WIDTH = math.rad(22)
local MAX_SHARE = 0.2 -- one blackout takes at most a fifth of the tiles left
local BLACKOUT_WARNING = 1.6
local CURTAIN_TIMES = { 40, 75 }
local CURTAIN_WARNING = 2.5

local function build(model: Model, origin: Vector3)
	Build.disc(model, "CentreStage", origin + Vector3.new(0, -0.75, 0), CENTRE_RADIUS * 2, 1.5, C.floor)

	local folder = Instance.new("Folder")
	folder.Name = "StageTiles"
	for i, tile in StageLogic.layout(RINGS) do
		local at = origin + Vector3.new(tile.x, -0.75, tile.z)
		local out = Vector3.new(math.cos(tile.angle), 0, math.sin(tile.angle))
		local part = Build.part(folder, {
			Name = string.format("Tile_%d_%d", tile.ring, tile.slice),
			Size = Vector3.new(tile.width, 1.5, tile.depth),
			CFrame = CFrame.lookAlong(at, out),
			Color = STAGE_COLORS[(tile.ring + tile.slice) % 2 + 1],
			Material = Enum.Material.WoodPlanks,
		})
		-- Index into StageLogic.layout, so start() can match parts to tiles.
		part:SetAttribute("TileIndex", i)
	end
	folder.Parent = model

	Obstacles.sweeper(model, origin + Vector3.new(0, 1.6, 0), 16, 0.9, C.spinner)
	Build.spawnRing(model, origin, 34, 24)

	-- Spotlight lamps on posts around the stage.
	local lamps = Instance.new("Folder")
	lamps.Name = "Lamps"
	for i = 1, LAMP_COUNT do
		local a = (i - 1) / LAMP_COUNT * math.pi * 2
		local p = origin + Vector3.new(math.cos(a) * LAMP_RADIUS, 0, math.sin(a) * LAMP_RADIUS)
		Build.box(model, "LampPost", p + Vector3.new(0, -2, 0), Vector3.new(1.5, 36, 1.5), C.edge)
		local lamp = Build.part(lamps, {
			Name = "Lamp",
			Size = Vector3.new(3, 3, 4),
			CFrame = CFrame.lookAt(p + Vector3.new(0, 17, 0), origin),
			Color = LAMP_ON,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
		})
		lamp:SetAttribute("Angle", a)
	end
	lamps.Parent = model

	Build.sign(model, "SPOTLIGHT STAGE", origin + Vector3.new(0, 22, -(RINGS[#RINGS].outer + 8)), origin, Vector2.new(32, 6))
	Obstacles.hazardFloor(model, origin + Vector3.new(0, -20, 0), Vector2.new(170, 170), PIT)
end

-- Warn on a tile (red glow + Danger), then drop it after `warning` seconds.
local function dropTile(part: BasePart, warning: number)
	local home = part.CFrame
	part:SetAttribute("Danger", true)
	part.Color = WARN_COLOR
	part.Material = Enum.Material.Neon
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < warning and part.Parent do
			-- A small wobble that grows, so it reads as "about to go".
			local k = 0.05 + 0.2 * (os.clock() - t0) / warning
			part.CFrame = home * CFrame.new(0, (math.random() - 0.5) * k, 0)
			task.wait(0.05)
		end
		if not part.Parent then
			return
		end
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		for i = 1, 12 do
			if not part.Parent then
				return
			end
			part.CFrame = home * CFrame.new(0, -i * 0.8, 0) * CFrame.Angles(i * 0.03, 0, 0)
			part.Transparency = i / 12
			task.wait(0.05)
		end
	end)
end

-- Darken the lamp nearest `angle` for `seconds`.
local function dimLamp(lamps: { BasePart }, angle: number, seconds: number)
	local best, bestGap = nil, math.huge
	for _, lamp in lamps do
		local gap = StageLogic.angleGap(lamp:GetAttribute("Angle") or 0, angle)
		if gap < bestGap then
			best, bestGap = lamp, gap
		end
	end
	if not best then
		return
	end
	best.Color = LAMP_OFF
	best.Material = Enum.Material.SmoothPlastic
	task.delay(seconds, function()
		if best.Parent then
			best.Color = LAMP_ON
			best.Material = Enum.Material.Neon
		end
	end)
end

local function start(loaded, _ctx)
	local tiles = StageLogic.layout(RINGS)
	local parts: { [number]: BasePart } = {}
	local folder = loaded.model:FindFirstChild("StageTiles")
	if folder then
		for _, part in folder:GetChildren() do
			local index = part:GetAttribute("TileIndex")
			if part:IsA("BasePart") and type(index) == "number" then
				parts[index] = part
			end
		end
	end
	local lamps: { BasePart } = {}
	local lampFolder = loaded.model:FindFirstChild("Lamps")
	if lampFolder then
		for _, lamp in lampFolder:GetChildren() do
			if lamp:IsA("BasePart") then
				table.insert(lamps, lamp)
			end
		end
	end

	local rng = Random.new()
	local rand = function()
		return rng:NextNumber()
	end
	local function drop(indexes: { number }, warning: number)
		for _, i in indexes do
			tiles[i].alive = false
			local part = parts[i]
			if part then
				dropTile(part, warning)
			end
		end
	end

	local elapsed = 0
	local nextBlackout = FIRST_BLACKOUT
	local curtainsDone = 0
	return {
		update = function(dt: number)
			elapsed += dt
			-- Curtain call: the whole outermost ring left folds away.
			if StageLogic.curtainsDue(elapsed, CURTAIN_TIMES) > curtainsDone then
				curtainsDone += 1
				local ring = StageLogic.outermostRing(tiles)
				if ring then
					drop(StageLogic.ringTiles(tiles, ring), CURTAIN_WARNING)
				end
				-- Give people a moment before the next blackout.
				nextBlackout = math.max(nextBlackout, elapsed + CURTAIN_WARNING + 1)
				return
			end
			if elapsed < nextBlackout then
				return
			end
			nextBlackout = elapsed + StageLogic.interval(elapsed, SLOW, FAST, RAMP)
			local hit = StageLogic.pickBlackout(tiles, BLACKOUT_HALF_WIDTH, MAX_SHARE, rand)
			if hit and #hit > 0 then
				dimLamp(lamps, tiles[hit[1]].angle, BLACKOUT_WARNING + 0.6)
				drop(hit, BLACKOUT_WARNING)
			end
		end,
	}
end

return {
	id = "SpotlightStage",
	displayName = "Spotlight Stage",
	mode = "Survival",
	description = "When the lights go out, the stage drops away. Stay on!",
	rounds = true,
	final = true,
	minPlayers = 1,
	weight = 0.9,
	timeLimit = 120,
	-- AI contestants wander the stage and step off tiles marked Danger
	-- (BotBody treats them as a gap; BotBrain steps off its own).
	botArea = { x = 0, z = 0, radius = 34, margin = 4 },
	build = build,
	start = start,
}
