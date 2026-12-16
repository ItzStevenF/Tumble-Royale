--[[
	Crystal Quarry (team, collect objective)
	========================================
	A mine quarry where glowing crystals keep popping out of the rock.
	Players are split into teams (GameModes/Team.luau with teamObjective =
	"collect"); every crystal a member grabs scores 1 for the team. When
	the timer ends, the team with the fewest crystals is knocked out.

	What makes it different from Firefly Field: two levels. Raised ledges
	run along both long walls, reached by steps, with half the crystals up
	there; down on the quarry floor two mine carts trundle along their
	rails and knock over anyone in the way.

	Layout (relative to the map origin, the quarry floor's centre):
	  floor    76 (x) by 60 (z), top at y 0, inside rock walls 10 high
	  ledges   along both long walls, z +-22..+-30, top at y 4
	  steps    three in front of each ledge at x -20, 0 and 20, top at y 2
	           (floor to step to ledge is two easy hops)
	  carts    two mine carts (MovingPlatform, no-collide Knockback) along
	           x at z -8 and 8, travel 56 (they reach x +-30.5)
	  crystals four bumpers (crystal clusters) on the floor at (+-22, +-14)
	  pickups  19 spots: 9 on the floor and 8 on the ledges
	           (4 per ledge), plus 2 on the middle steps
	  spawns   24 at x +-31 and +-34, past the carts' reach
	  pit      y -20 (Hazard), only reached if something goes wrong

	Team mode only, never a final, needs 4+ contestants. Bots get the
	collect plan (they go for pick-ups up to 4 studs above them, so they
	use the steps to reach the ledges).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tags = require(ReplicatedStorage.Shared.Tags)

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local GRAVEL = Color3.fromRGB(150, 135, 120)
local ROCK = Color3.fromRGB(110, 95, 85)
local LEDGE = Color3.fromRGB(130, 115, 100)
local RAIL = Color3.fromRGB(90, 90, 95)
local CART = Color3.fromRGB(120, 80, 50)
local CRYSTAL = Color3.fromRGB(120, 220, 255)
local PIT = Color3.fromRGB(35, 30, 30)

local HALF_X = 38
local HALF_Z = 30
local WALL_HEIGHT = 10
local LEDGE_TOP = 4
local LEDGE_INNER = 22 -- ledge front edge, |z|
local STEP_XS = { -20, 0, 20 }
local CART_LANES = { { z = -8, period = 6.5, phase = 0 }, { z = 8, period = 7.5, phase = 0.5 } }

-- Pick-up spots as { x, y, z } (y = the ground's top there).
local function makeSpots(): { { number } }
	local spots = {}
	for _, x in { -24, -12, 0, 12, 24 } do
		table.insert(spots, { x, 0, 0 })
	end
	for _, x in { -10, 10 } do
		for _, z in { -14, 14 } do
			table.insert(spots, { x, 0, z })
		end
	end
	for _, z in { -26, 26 } do
		for _, x in { -30, -10, 10, 30 } do
			table.insert(spots, { x, LEDGE_TOP, z })
		end
	end
	table.insert(spots, { 0, 2, -20.5 })
	table.insert(spots, { 0, 2, 20.5 })
	return spots
end

local function build(model: Model, origin: Vector3)
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z)
	end

	local floor = Build.box(model, "Floor", at(0, -1, 0), Vector3.new(HALF_X * 2, 2, HALF_Z * 2), GRAVEL)
	floor.Material = Enum.Material.Pebble
	for i, side in { 1, -1 } do
		local wallX = Build.box(
			model,
			"WallX" .. i,
			at(0, WALL_HEIGHT / 2, side * (HALF_Z + 1)),
			Vector3.new(HALF_X * 2 + 4, WALL_HEIGHT, 2),
			ROCK
		)
		wallX.Material = Enum.Material.Rock
		local wallZ = Build.box(model, "WallZ" .. i, at(side * (HALF_X + 1), WALL_HEIGHT / 2, 0), Vector3.new(2, WALL_HEIGHT, HALF_Z * 2), ROCK)
		wallZ.Material = Enum.Material.Rock

		-- Ledge along this long wall, and its steps.
		local depth = HALF_Z - LEDGE_INNER
		local ledge = Build.box(
			model,
			"Ledge" .. i,
			at(0, LEDGE_TOP / 2, side * (LEDGE_INNER + depth / 2)),
			Vector3.new(HALF_X * 2, LEDGE_TOP, depth),
			LEDGE
		)
		ledge.Material = Enum.Material.Slate
		for j, x in STEP_XS do
			local step = Build.box(model, string.format("Step%d_%d", i, j), at(x, 1, side * (LEDGE_INNER - 1.5)), Vector3.new(6, 2, 3), LEDGE)
			step.Material = Enum.Material.Slate
		end
	end

	-- Rails (flush scenery) and a mine cart on each.
	for i, lane in CART_LANES do
		for _, offset in { -1.2, 1.2 } do
			local rail = Build.box(model, "Rail" .. i, at(0, 0.03, lane.z + offset), Vector3.new(HALF_X * 2 - 4, 0.06, 0.3), RAIL)
			rail.Material = Enum.Material.Metal
			rail.CanCollide = false
			rail.CanQuery = false
		end
		local cart = Obstacles.movingWall(model, at(0, 1.6, lane.z), Vector3.new(5, 3, 3.5), 56, lane.period, lane.phase)
		cart.Name = "MineCart" .. i
		cart.Color = CART
		cart.Material = Enum.Material.Wood
		cart.CanCollide = false
		cart:AddTag(Tags.Knockback)
		cart:SetAttribute("Force", 40)
		cart:SetAttribute("Up", 16)
	end

	-- Crystal clusters: bumpers on the floor.
	for i, x in { -22, 22 } do
		for j, z in { -14, 14 } do
			local cluster = Obstacles.bumper(model, at(x, 0, z), 4, 5, 40)
			cluster.Name = string.format("CrystalCluster%d_%d", i, j)
			cluster.Color = CRYSTAL
			cluster.Material = Enum.Material.Glass
		end
	end

	-- Spawns, past the carts' reach, facing the middle.
	local spawns = Instance.new("Folder")
	spawns.Name = "Spawns"
	local index = 0
	for _, x in { -34, -31, 31, 34 } do
		for _, z in { -16, -12, -4, 4, 12, 16 } do
			index += 1
			local position = at(x, 0, z)
			local marker = Instance.new("Part")
			marker.Name = string.format("Spawn%02d", index)
			marker.Anchored = true
			marker.CanCollide = false
			marker.CanQuery = false
			marker.CanTouch = false
			marker.Transparency = 1
			marker.Size = Vector3.new(2, 1, 2)
			marker.CFrame = CFrame.lookAt(position, Vector3.new(origin.X, position.Y, position.Z))
			marker.Parent = spawns
		end
	end
	spawns.Parent = model

	Build.sign(model, "CRYSTAL QUARRY", at(0, WALL_HEIGHT + 4, HALF_Z + 2), at(0, WALL_HEIGHT + 4, 0), Vector2.new(28, 6))

	Obstacles.hazardFloor(model, at(0, -20, 0), Vector2.new(180, 180), PIT)
end

return {
	id = "CrystalQuarry",
	displayName = "Crystal Quarry",
	mode = "Team",
	teamObjective = "collect",
	description = "Grab crystals for your team, down on the floor and up on the ledges. Mind the mine carts!",
	rounds = true,
	final = false,
	minPlayers = 4,
	weight = 0.8,
	timeLimit = 75,
	collectSpots = makeSpots(),
	collectAtOnce = 9,
	collectRespawn = 1.5,
	collectColor = CRYSTAL,
	collectName = "Crystal",
	-- AI contestants: wander the quarry and go for crystals they can reach.
	botArea = { x = 0, z = 0, radius = 30, margin = 3 },
	build = build,
}
