--[[
	Temple Tiles (team)
	===================
	A stepped desert temple with four tiers, every step paved in stones.
	Teams paint the stones by running over them (tag `PaintTile`, see
	GameModes/Team.luau). When the timer ends, the team with the fewest
	stones is knocked out.

	What makes it different from Color Clash and Splash Square: the floor
	is a pyramid, so the paint is spread over four rings at different
	heights (2-stud steps, easy to hop). Stone sleds slide along each side
	of the bottom ring and fill most of its width, so you hop up a step to
	let one pass. The small top tier has a spinning sun bar.

	Layout (relative to the map origin, the temple's centre):
	  tier 1   square ring, 72 across, top at y 0   (80 stones, 2 wide)
	  tier 2   square ring, 48 across, top at y 2   (48 stones, spawns)
	  tier 3   square ring, 24 across, top at y 4   (12 stones)
	  apex     square, 12 across, top at y 6        (4 stones, sun bar)
	  sleds    one on each side of tier 1, 10 of its 12 studs wide,
	           sliding 44 studs along it (they never meet at a corner)
	  spawns   24 on tier 2 (6 per side), all facing the middle
	  edges    open: fall off and you respawn at your spawn spot
	  sand     y -30 (Hazard)

	Team mode only, never a final, needs 4+ contestants.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tags = require(ReplicatedStorage.Shared.Tags)

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local TILE = 6
local STONE = { Color3.fromRGB(222, 196, 140), Color3.fromRGB(200, 172, 118) }
local BODY = Color3.fromRGB(170, 140, 92)
local SLED = Color3.fromRGB(150, 110, 70)
local SUN = Color3.fromRGB(255, 190, 60)
local SAND = Color3.fromRGB(230, 200, 130)

-- Each tier: half its width and the height of its top. A tier's stones are
-- the ones not covered by the tier above.
local TIERS = {
	{ half = 36, top = 0 },
	{ half = 24, top = 2 },
	{ half = 12, top = 4 },
	{ half = 6, top = 6 },
}

local SLED_TRAVEL = 44
local SLED_PERIOD = 6

local function build(model: Model, origin: Vector3)
	local floor = Instance.new("Folder")
	floor.Name = "PaintFloor"
	for t, tier in TIERS do
		-- The tier's solid body, from deep below up to the underside of its stones.
		local bodyTop = tier.top - 1.5
		local bodyBottom = -12
		Build.box(
			model,
			"Tier" .. t,
			origin + Vector3.new(0, (bodyTop + bodyBottom) / 2, 0),
			Vector3.new(tier.half * 2, bodyTop - bodyBottom, tier.half * 2),
			BODY
		).Material = Enum.Material.Sandstone

		-- Stones on the uncovered part of this tier.
		local above = TIERS[t + 1]
		local covered = if above then above.half else 0
		local count = math.floor(tier.half * 2 / TILE)
		local first = -(count - 1) / 2 * TILE
		for row = 1, count do
			for col = 1, count do
				local x = first + (col - 1) * TILE
				local z = first + (row - 1) * TILE
				if math.max(math.abs(x), math.abs(z)) - TILE / 2 >= covered - 0.01 then
					Build.part(floor, {
						Name = string.format("Stone_%d_%d_%d", t, row, col),
						Size = Vector3.new(TILE, 1.5, TILE),
						Position = origin + Vector3.new(x, tier.top - 0.75, z),
						Color = STONE[(row + col) % 2 + 1],
						Material = Enum.Material.Slate, -- turns smooth once painted
						Tags = { Tags.PaintTile },
					})
				end
			end
		end
	end
	floor.Parent = model

	-- Stone sleds on tier 1, one per side, each sliding along its side.
	-- The +Z and -Z sleds slide along X; the +X and -X sleds slide along Z
	-- (MovingPlatform's Axis is the part's own axis). Opposite sides start
	-- half a trip apart.
	local ring = (TIERS[1].half + TIERS[2].half) / 2 -- the middle of tier 1's ring
	local sleds = {
		{ at = Vector3.new(0, 0, ring), size = Vector3.new(4, 3.4, 10), axis = "X", phase = 0 },
		{ at = Vector3.new(0, 0, -ring), size = Vector3.new(4, 3.4, 10), axis = "X", phase = 0.5 },
		{ at = Vector3.new(ring, 0, 0), size = Vector3.new(10, 3.4, 4), axis = "Z", phase = 0.25 },
		{ at = Vector3.new(-ring, 0, 0), size = Vector3.new(10, 3.4, 4), axis = "Z", phase = 0.75 },
	}
	for i, sled in sleds do
		Build.part(model, {
			Name = "Sled" .. i,
			Anchored = false,
			Size = sled.size,
			Position = origin + sled.at + Vector3.new(0, 1.8, 0),
			Color = SLED,
			Material = Enum.Material.Sandstone,
			Tags = { Tags.MovingPlatform, Tags.Knockback },
			Attributes = {
				Axis = sled.axis,
				Travel = SLED_TRAVEL,
				Period = SLED_PERIOD,
				Phase = sled.phase,
				Force = 45,
				Up = 18,
			},
		})
	end

	-- The sun bar on the apex.
	local apex = TIERS[#TIERS]
	Obstacles.sweeper(model, origin + Vector3.new(0, apex.top + 1.6, 0), apex.half * 2 - 1, 1.1, SUN).Name = "SunBar"

	-- Spawns: 6 per side on tier 2, facing the middle.
	local spawns = Instance.new("Folder")
	spawns.Name = "Spawns"
	local tier2 = TIERS[2]
	local out = (tier2.half + TIERS[3].half) / 2
	local index = 0
	for _, side in { Vector3.zAxis, Vector3.xAxis, -Vector3.zAxis, -Vector3.xAxis } do
		local along = Vector3.new(side.Z, 0, -side.X)
		for _, offset in { -15, -9, -3, 3, 9, 15 } do
			index += 1
			local position = origin + side * out + along * offset + Vector3.new(0, tier2.top - 0.5, 0)
			local marker = Instance.new("Part")
			marker.Name = string.format("Spawn%02d", index)
			marker.Anchored = true
			marker.CanCollide = false
			marker.CanQuery = false
			marker.CanTouch = false
			marker.Transparency = 1
			marker.Size = Vector3.new(2, 1, 2)
			marker.CFrame = CFrame.lookAt(position, Vector3.new(origin.X, position.Y, origin.Z))
			marker.Parent = spawns
		end
	end
	spawns.Parent = model

	-- Obelisks at the corners (scenery, beyond the temple).
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local obelisk = Build.box(model, "Obelisk", origin + Vector3.new(sx * 40, 4, sz * 40), Vector3.new(3, 32, 3), BODY)
			obelisk.Material = Enum.Material.Sandstone
			local tip = Build.box(model, "ObeliskTip", origin + Vector3.new(sx * 40, 21, sz * 40), Vector3.new(3, 2, 3), SUN)
			tip.Material = Enum.Material.Neon
		end
	end
	Build.sign(model, "TEMPLE TILES", origin + Vector3.new(0, 18, TIERS[1].half + 8), origin, Vector2.new(28, 6))

	Obstacles.hazardFloor(model, origin + Vector3.new(0, -30, 0), Vector2.new(180, 180), SAND)
end

return {
	id = "TempleTiles",
	displayName = "Temple Tiles",
	mode = "Team",
	description = "Paint every step of the temple for your team. Hop up to dodge the sleds. Fewest stones loses!",
	rounds = true,
	final = false,
	minPlayers = 4,
	weight = 0.8,
	timeLimit = 90,
	-- AI contestants: wander the whole temple and keep moving (painting
	-- happens wherever they walk). The steps are 2 studs, easy to hop.
	botArea = { x = 0, z = 0, radius = 30, margin = 2 },
	botKeepMoving = true,
	build = build,
}
