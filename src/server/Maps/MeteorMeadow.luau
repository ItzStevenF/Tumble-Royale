--[[
	Meteor Meadow (survival)
	========================
	A floating meadow under a meteor shower. Every few seconds some tiles
	start to glow orange as a meteor's shadow grows on them; 1.6 s later
	the meteor lands and the tile is gone for good. Waves come faster and
	bigger as the round goes on. Fall off and you're out; the last ones
	standing qualify. A dozen tiles are always left, so it never ends on
	nothing.

	What makes it different from the other survival maps: the danger comes
	from above and is random, not from where you've walked (Last Tile) or
	a crack you can follow (Ice Breaker). You watch the sky and the glow.

	Rules (timings, wave sizes) are in Shared/MeteorLogic.luau, unit-tested.

	Layout (relative to the map origin, the meadow's centre):
	  meadow    9 x 9 tiles, each 8 studs (72 across, x and z -36..36),
	            top at y 0, in a Folder "Tiles". No walls: the edge is open.
	  spawns    a ring of 24, radius 24
	  pit       y -30 (Hazard): falling knocks you out

	A glowing tile carries `Danger = true`, which bots (BotBody.groundAt)
	treat as no floor, so they step off once they notice, after their
	reaction time; a broken tile can't be hit by their ground checks.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MeteorLogic = require(ReplicatedStorage.Shared.MeteorLogic)

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local GRASS = Color3.fromRGB(105, 185, 90)
local GRASS_ALT = Color3.fromRGB(90, 165, 80)
local GLOW = Color3.fromRGB(255, 130, 40)
local ROCK = Color3.fromRGB(120, 70, 60)
local PIT = Color3.fromRGB(25, 15, 40)

local GRID = 9
local TILE = 8
local DROP_HEIGHT = 70 -- meteors start this far above their tile

local function build(model: Model, origin: Vector3)
	local tiles = Instance.new("Folder")
	tiles.Name = "Tiles"
	tiles.Parent = model
	local half = (GRID - 1) / 2
	for row = 0, GRID - 1 do
		for col = 0, GRID - 1 do
			local x = (col - half) * TILE
			local z = (row - half) * TILE
			local tile = Build.box(
				tiles,
				string.format("Tile%d_%d", row, col),
				origin + Vector3.new(x, -1, z),
				Vector3.new(TILE - 0.2, 2, TILE - 0.2),
				if (row + col) % 2 == 0 then GRASS else GRASS_ALT
			)
			tile.Material = Enum.Material.Grass
		end
	end

	Build.spawnRing(model, origin, 24, 24)
	Build.sign(model, "METEOR MEADOW", origin + Vector3.new(0, 18, 44), origin + Vector3.new(0, 18, 0), Vector2.new(28, 6))

	Obstacles.hazardFloor(model, origin + Vector3.new(0, -30, 0), Vector2.new(200, 200), PIT)
end

-- The meteor shower.
local function start(loaded, _ctx)
	local folder = loaded.model:FindFirstChild("Tiles")
	local intact: { BasePart } = {}
	for _, tile in (if folder then folder:GetChildren() else {}) do
		if tile:IsA("BasePart") then
			table.insert(intact, tile)
		end
	end
	local rng = Random.new()
	local function rand(): number
		return rng:NextNumber()
	end
	local elapsed = 0
	local nextWave = MeteorLogic.FIRST
	-- Meteors on their way down: { tile, rock, t }
	local falling = {}

	local function breakTile(tile: BasePart)
		tile:SetAttribute("Danger", nil)
		tile.CanCollide = false
		tile.CanQuery = false
		tile.CanTouch = false
		tile.Transparency = 1
		local boom = Instance.new("Explosion")
		boom.BlastPressure = 0 -- only for show: no push, no harm
		boom.DestroyJointRadiusPercent = 0
		boom.BlastRadius = 4
		boom.Position = tile.Position + Vector3.new(0, 1, 0)
		boom.Parent = loaded.model
	end

	return {
		update = function(dt: number)
			elapsed += dt
			-- Start a wave: pick tiles, light them up, drop a rock on each.
			if elapsed >= nextWave then
				nextWave = elapsed + MeteorLogic.interval(elapsed)
				local count = MeteorLogic.waveSize(elapsed, #intact)
				local picked = MeteorLogic.pick(#intact, count, rand)
				table.sort(picked, function(a, b)
					return a > b -- remove from the end first so indices stay valid
				end)
				for _, index in picked do
					local tile = table.remove(intact, index) :: BasePart
					local rock = Instance.new("Part")
					rock.Name = "Meteor"
					rock.Shape = Enum.PartType.Ball
					rock.Size = Vector3.new(5, 5, 5)
					rock.Anchored = true
					rock.CanCollide = false
					rock.CanQuery = false
					rock.CanTouch = false
					rock.Color = ROCK
					rock.Material = Enum.Material.Slate
					rock.Position = tile.Position + Vector3.new(0, DROP_HEIGHT, 0)
					local fire = Instance.new("Fire")
					fire.Size = 8
					fire.Parent = rock
					rock.Parent = loaded.model
					table.insert(falling, { tile = tile, rock = rock, t = 0 })
					tile.Color = GLOW
					tile.Material = Enum.Material.Neon
					tile:SetAttribute("Danger", true)
				end
			end
			-- Move the meteors down; break the tile when one lands.
			for i = #falling, 1, -1 do
				local m = falling[i]
				m.t += dt
				local landing = m.tile.Position + Vector3.new(0, 3, 0)
				m.rock.Position = landing + Vector3.new(0, DROP_HEIGHT * (1 - MeteorLogic.fall(m.t)), 0)
				if m.t >= MeteorLogic.WARN then
					m.rock:Destroy()
					breakTile(m.tile)
					table.remove(falling, i)
				end
			end
		end,
		cleanup = function()
			for _, m in falling do
				m.rock:Destroy()
			end
			table.clear(falling)
		end,
	}
end

return {
	id = "MeteorMeadow",
	displayName = "Meteor Meadow",
	mode = "Survival",
	description = "Meteors are falling! Watch for glowing ground and get off it before they land.",
	rounds = true,
	final = true,
	minPlayers = 1,
	weight = 1,
	timeLimit = 100,
	-- AI contestants wander the meadow; glowing tiles are `Danger`, which
	-- they treat as no floor once they notice it.
	botArea = { x = 0, z = 0, radius = 30, margin = 4 },
	botKeepMoving = true,
	build = build,
	start = start,
}
