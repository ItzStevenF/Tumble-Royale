--[[
	Jungle Jump (race)
	==================
	A dash through a jungle river and an old temple: run the rolling logs,
	time your steps through the spike hall, then dodge the swinging stone
	idols on the way to the temple gate.

	Layout (relative to the map origin, players run toward +Z):
	  z -16..18    jungle clearing (start)
	  Log Roll     z 21..67: six logs lying across the river, each turning
	               on its long axis (the next one turns the other way),
	               with 3-stud gaps between them
	  z  70..82    river bank, checkpoint 1 at z 76
	  Spike Hall   z 82..124: a temple floor of 4 x 4 trap tiles. A tile
	               glows orange, then spikes shoot up for a moment. Tiles
	               take turns in a checkerboard, so there's always a way
	  z 124..136   temple floor, checkpoint 2 at z 130
	  Idol Bridge  z 136..196: a 10-wide bridge with three stone idols
	               swinging across it
	  z 196..212   temple gate, finish line at z 204
	  River (Hazard) at y -8 under everything.

	Logs are `Spinner` parts (Axis X) and idols are `Swinger` hammers.
	The spikes are moved by start(), which also checks every contestant's
	position, so a stab never depends on a Touched event. A stab sends you
	back to checkpoint 1, like any hazard in a race. While a tile glows it
	carries the attribute `Danger`, which bots read as "not ground", the
	same warning a player sees as the orange glow.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchState = require(ReplicatedStorage.Shared.MatchState)
local Tags = require(ReplicatedStorage.Shared.Tags)
local VolcanoLogic = require(ReplicatedStorage.Shared.VolcanoLogic)

local CharacterService = require(script.Parent.Parent.Services.CharacterService)
local Contestants = require(script.Parent.Parent.Match.Contestants)
local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local GRASS = Color3.fromRGB(95, 160, 75)
local BARK = Color3.fromRGB(120, 85, 55)
local STONE = Color3.fromRGB(165, 160, 140)
local STONE_DARK = Color3.fromRGB(125, 120, 105)
local MOSS = Color3.fromRGB(85, 130, 70)
local RIVER = Color3.fromRGB(60, 150, 150)
local GLOW = Color3.fromRGB(255, 150, 40)
local STEEL = Color3.fromRGB(190, 195, 205)

-- Log Roll.
local LOG_ZS = { 24, 32, 40, 48, 56, 64 }
local LOG_DIAMETER = 5
local LOG_LENGTH = 26
local LOG_SPEED = 1.3 -- rad/s; the top surface moves about 3 studs/s

-- Spike Hall (same idle / warn / up cycle as Volcano Run's vents).
local TRAP_XS = { -12, -4, 4, 12 }
local TRAP_ZS = { 90, 100, 110, 120 }
local TRAP_SIZE = 8
local TRAP_PERIOD = 4
local TRAP_WARN = 1
local TRAP_UP = 1.4
local SPIKES_UP_Y = 1.1 -- centre of the spike block when raised (0..2.2)
local SPIKES_DOWN_Y = -3.5 -- hidden under the floor

local function build(model: Model, origin: Vector3)
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z)
	end

	Build.box(model, "Clearing", at(0, -1, 1), Vector3.new(50, 2, 34), GRASS)
	Build.spawnGrid(model, at(0, 0, 0), Vector3.zAxis, 24, 5)
	Build.sign(model, "JUNGLE JUMP", at(0, 14, 20), at(0, 14, -20), Vector2.new(32, 6))

	-- Log Roll: cylinders lie along X already, so they spin about X.
	for i, z in LOG_ZS do
		Build.part(model, {
			Name = "Log",
			Anchored = false,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(LOG_LENGTH, LOG_DIAMETER, LOG_DIAMETER),
			Position = at(0, -LOG_DIAMETER / 2, z),
			Color = BARK,
			Material = Enum.Material.Wood,
			Tags = { Tags.Spinner },
			Attributes = { Speed = if i % 2 == 0 then LOG_SPEED else -LOG_SPEED, Axis = "X" },
		})
	end

	Build.box(model, "RiverBank", at(0, -1, 76), Vector3.new(40, 2, 12), GRASS)
	Obstacles.checkpoint(model, at(0, 0, 76), 40, 1)

	-- Spike Hall: plain floor strips around a 4 x 4 grid of trap tiles.
	Build.box(model, "HallEntry", at(0, -1, 84), Vector3.new(32, 2, 4), STONE)
	local traps = Instance.new("Folder")
	traps.Name = "Traps"
	traps.Parent = model
	local n = 0
	for row, z in TRAP_ZS do
		for col, x in TRAP_XS do
			n += 1
			local tile = Build.part(traps, {
				Name = "Tile" .. n,
				Size = Vector3.new(TRAP_SIZE, 2, TRAP_SIZE + 2),
				Position = at(x, -1, z),
				Color = if (row + col) % 2 == 0 then STONE else STONE_DARK,
				Material = Enum.Material.Slate,
			})
			-- Checkerboard: neighbours are half a cycle apart.
			tile:SetAttribute("Phase", ((row + col) % 2) * 0.5 + row * 0.05)
			tile:SetAttribute("BaseColor", tile.Color)
			Build.part(traps, {
				Name = "Spikes" .. n,
				Size = Vector3.new(TRAP_SIZE - 1, 2.2, TRAP_SIZE + 1),
				Position = at(x, SPIKES_DOWN_Y, z),
				Color = STEEL,
				Material = Enum.Material.DiamondPlate,
				CanCollide = false,
				CanTouch = false,
				Attributes = { HomeX = x, HomeZ = z },
			})
		end
	end
	Build.box(model, "TempleFloor", at(0, -1, 130), Vector3.new(32, 2, 12), STONE)
	Obstacles.checkpoint(model, at(0, 0, 130), 32, 2)
	-- Temple walls either side of the hall (scenery you can't fall past).
	for _, side in { -1, 1 } do
		Build.box(model, "TempleWall", at(side * 17, 4, 107), Vector3.new(2, 10, 50), MOSS)
	end

	-- Idol Bridge.
	Build.box(model, "IdolBridge", at(0, -1, 166), Vector3.new(10, 2, 60), STONE_DARK)
	for i, z in { 150, 166, 182 } do
		local idol = Obstacles.hammer(model, at(0, 14, z), 8, {
			amplitude = 55,
			period = 2.6 + i * 0.25,
			phase = i * 0.2,
			axis = "Z",
			headSize = Vector3.new(5, 5, 4),
			gantryWidth = 22,
			floorY = -8,
			color = STONE,
		})
		idol.Name = "Idol"
	end

	-- Temple gate.
	Build.box(model, "GateFloor", at(0, -1, 204), Vector3.new(44, 2, 16), STONE)
	for _, side in { -1, 1 } do
		Build.box(model, "GatePillar", at(side * 22, 8, 210), Vector3.new(4, 16, 4), MOSS)
	end
	Obstacles.finishArch(model, at(0, 0, 204), 36)

	Obstacles.hazardFloor(model, at(0, -8, 100), Vector2.new(150, 260), RIVER)
end

--------------------------------------------------------------------------
-- Spike traps (server)
--------------------------------------------------------------------------
local function start(loaded, _ctx)
	local origin: Vector3 = loaded.origin
	local folder = loaded.model:FindFirstChild("Traps")
	local tiles: { [number]: BasePart } = {}
	local spikes: { [number]: BasePart } = {}
	if folder then
		for _, part in folder:GetChildren() do
			local index = tonumber(part.Name:match("%d+"))
			if index and part:IsA("BasePart") then
				if part.Name:match("^Tile") then
					tiles[index] = part
				else
					spikes[index] = part
				end
			end
		end
	end
	local elapsed = 0
	return {
		update = function(dt: number)
			elapsed += dt
			local stabbing = {}
			for index, tile in tiles do
				local state = VolcanoLogic.geyser(elapsed, TRAP_PERIOD, tile:GetAttribute("Phase") or 0, TRAP_WARN, TRAP_UP)
				local color = if state == "idle" then tile:GetAttribute("BaseColor") else GLOW
				if tile.Color ~= color then
					tile.Color = color
				end
				-- Players see the glow; bots read the same warning from this.
				local danger = state ~= "idle"
				if tile:GetAttribute("Danger") ~= danger then
					tile:SetAttribute("Danger", danger)
				end
				local spike = spikes[index]
				if spike then
					local y = if state == "erupt" then SPIKES_UP_Y else SPIKES_DOWN_Y
					local target = origin + Vector3.new(spike:GetAttribute("HomeX") or 0, y, spike:GetAttribute("HomeZ") or 0)
					if (spike.Position - target).Magnitude > 0.1 then
						spike.Position = target
					end
				end
				if state == "erupt" then
					table.insert(stabbing, tile)
				end
			end
			-- Anyone standing on a tile whose spikes are up is stabbed.
			if #stabbing == 0 then
				return
			end
			for _, player in Contestants.all() do
				if MatchState.getStatus(player) == MatchState.Status.Contestant then
					local character = player.Character
					local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
					if root and root.Position.Y < origin.Y + 5 then
						for _, tile in stabbing do
							local offset = root.Position - tile.Position
							if math.abs(offset.X) < tile.Size.X / 2 - 0.5 and math.abs(offset.Z) < tile.Size.Z / 2 - 0.5 then
								CharacterService.reportFall(player, "Hazard")
								break
							end
						end
					end
				end
			end
		end,
	}
end

return {
	id = "JungleJump",
	displayName = "Jungle Jump",
	mode = "Race",
	description = "Run the rolling logs, dodge the spike traps and duck past the swinging idols!",
	rounds = true,
	final = false,
	minPlayers = 1,
	weight = 1,
	timeLimit = 130,
	-- AI contestants hop log to log, walk the spike hall in a lane, and
	-- cross the idol bridge down the middle (their reflexes handle the
	-- swinging idols like any hammer).
	botRoute = {
		{ x = 0, z = 16, spread = 24 },
		{ x = 0, z = 44, spread = 14 },
		{ x = 0, z = 74, spread = 24 },
		{ x = 0, z = 105, spread = 24 },
		{ x = 0, z = 128, spread = 20 },
		{ x = 0, z = 166, spread = 3 },
		{ x = 0, z = 205, spread = 20 },
	},
	build = build,
	start = start,
}
