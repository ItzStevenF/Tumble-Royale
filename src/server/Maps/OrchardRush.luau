--[[
	Orchard Rush (Collection)
	=========================
	The fifth Collection map (GameModes/Collect.luau): an apple orchard.
	Apples drop under the trees, on a stepped haystack in the middle and
	in the corners, and two runaway barrels roll along the edges of the
	orchard, knocking over anyone in their lane.

	What makes it different from Star Catcher, Honey Hive and the others:
	the apples worth racing for are spread out, and the quick way between
	the corners runs right down a barrel lane.

	Layout (relative to the map origin, the orchard's centre):
	  ground   80 x 80 (x and z -40..40), top at y 0, with a fence 3 high
	  trees    8 trees on a grid at x and z -20, 0, 20 (not the middle):
	           a trunk 3 across and 6 high you can't pass through, and a
	           leafy top 10 across that you can (no collide)
	  hay      a haystack in the middle: three tiers 12, 8 and 4 across
	           with tops at 2, 4 and 6 (each tier is one hop)
	  barrels  two barrels (MovingPlatform, no-collide Knockback): one
	           along x at z 30, one along z at x -30, travel 56
	  apples   17 spots: beside each tree (8), on the haystack (5) and in
	           the four corners (4)
	  spawns   a ring of 24, radius 13, facing in (between the haystack
	           and the first trees)
	  pit      y -20 (Hazard), only reached if something goes wrong

	Bots wander the orchard and go for apples they can reach (the collect
	plan picks drops up to 4 studs above them, so they climb the haystack a
	tier at a time). They feel the barrels' knockback like players.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tags = require(ReplicatedStorage.Shared.Tags)

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local GRASS = Color3.fromRGB(120, 180, 80)
local FENCE = Color3.fromRGB(170, 125, 80)
local TRUNK = Color3.fromRGB(110, 75, 45)
local LEAVES = Color3.fromRGB(70, 150, 60)
local HAY = Color3.fromRGB(230, 200, 100)
local HAY_DARK = Color3.fromRGB(205, 170, 75)
local BARREL = Color3.fromRGB(150, 100, 55)
local APPLE = Color3.fromRGB(220, 40, 40)
local PIT = Color3.fromRGB(40, 50, 30)

local HALF = 40
local FENCE_HEIGHT = 3
local TREE_GRID = { -20, 0, 20 }
local HAY_TIERS = { { width = 12, top = 2 }, { width = 8, top = 4 }, { width = 4, top = 6 } }
local BARREL_TRAVEL = 56

local function treeSpots(): { Vector3 }
	local spots = {}
	for _, x in TREE_GRID do
		for _, z in TREE_GRID do
			if x ~= 0 or z ~= 0 then
				table.insert(spots, Vector3.new(x, 0, z))
			end
		end
	end
	return spots
end

-- Apple spots as { x, y, z } (y = the ground's top there).
local function makeSpots(): { { number } }
	local spots = {}
	for _, tree in treeSpots() do
		-- Just outside the trunk, on the side toward the middle (or +x
		-- for trees on the middle lines).
		local toward = Vector3.new(-tree.X, 0, -tree.Z)
		local offset = if toward.Magnitude > 0 then toward.Unit * 3.5 else Vector3.new(3.5, 0, 0)
		table.insert(spots, { tree.X + offset.X, 0, tree.Z + offset.Z })
	end
	table.insert(spots, { 0, 6, 0 }) -- top of the haystack
	table.insert(spots, { 0, 4, 3 })
	table.insert(spots, { 0, 4, -3 })
	table.insert(spots, { 5, 2, 0 })
	table.insert(spots, { -5, 2, 0 })
	for _, x in { -33, 33 } do
		for _, z in { -33, 33 } do
			table.insert(spots, { x, 0, z })
		end
	end
	return spots
end

local function build(model: Model, origin: Vector3)
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z)
	end

	local ground = Build.box(model, "Ground", at(0, -1, 0), Vector3.new(HALF * 2, 2, HALF * 2), GRASS)
	ground.Material = Enum.Material.Grass
	for i, side in { 1, -1 } do
		Build.box(model, "FenceX" .. i, at(0, FENCE_HEIGHT / 2, side * (HALF + 0.5)), Vector3.new(HALF * 2 + 2, FENCE_HEIGHT, 1), FENCE)
		Build.box(model, "FenceZ" .. i, at(side * (HALF + 0.5), FENCE_HEIGHT / 2, 0), Vector3.new(1, FENCE_HEIGHT, HALF * 2), FENCE)
	end

	-- Trees: a solid trunk with a leafy top you can pass through.
	for i, tree in treeSpots() do
		local trunk = Build.disc(model, "Trunk" .. i, at(tree.X, 3, tree.Z), 3, 6, TRUNK)
		trunk.Material = Enum.Material.Wood
		Build.part(model, {
			Name = "Leaves" .. i,
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(10, 10, 10),
			Position = at(tree.X, 8, tree.Z),
			Color = LEAVES,
			Material = Enum.Material.Grass,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
		})
	end

	-- The haystack: three tiers, one hop each.
	for i, tier in HAY_TIERS do
		local bale = Build.box(model, "Hay" .. i, at(0, tier.top - 1, 0), Vector3.new(tier.width, 2, tier.width), if i % 2 == 1 then HAY else HAY_DARK)
		bale.Material = Enum.Material.Fabric
	end

	-- Runaway barrels (no-collide, knock you back).
	local barrels = {
		{ center = at(0, 1.4, 30), axis = "X", period = 6.5, phase = 0 },
		{ center = at(-30, 1.4, 0), axis = "Z", period = 7, phase = 0.5 },
	}
	for i, info in barrels do
		local barrel = Obstacles.movingWall(model, info.center, Vector3.new(3, 2.6, 3), BARREL_TRAVEL, info.period, info.phase)
		barrel.Name = "Barrel" .. i
		barrel:SetAttribute("Axis", info.axis)
		barrel.Color = BARREL
		barrel.Material = Enum.Material.Wood
		barrel.CanCollide = false
		barrel:AddTag(Tags.Knockback)
		barrel:SetAttribute("Force", 40)
		barrel:SetAttribute("Up", 16)
	end

	-- Spawns: a ring between the haystack and the trees, facing in.
	Build.spawnRing(model, origin, 13, 24)
	Build.sign(model, "ORCHARD RUSH", at(0, 12, HALF + 2), at(0, 12, 0), Vector2.new(26, 6))

	Obstacles.hazardFloor(model, at(0, -20, 0), Vector2.new(160, 160), PIT)
end

return {
	id = "OrchardRush",
	displayName = "Orchard Rush",
	mode = "Collect",
	description = "Pick up apples round the orchard and up the haystack! Watch for runaway barrels.",
	rounds = true,
	final = false,
	minPlayers = 1,
	weight = 1,
	timeLimit = 100,
	collectSpots = makeSpots(),
	collectGoal = 7,
	collectAtOnce = 9,
	collectRespawn = 2,
	collectColor = APPLE,
	collectName = "Apple",
	-- AI contestants: wander the orchard and go for apples they can reach.
	botArea = { x = 0, z = 0, radius = 36, margin = 3 },
	botKeepMoving = true,
	build = build,
}
