--[[
	Pendulum Pier (Survival)
	========================
	A wooden pier over the sea with five big pendulum hammers swinging
	along it. Get knocked into the water and you're out. To make sure the
	round ends, the pier's outer planks give way in pairs: every 18
	seconds (from 20 s in) the outermost column on each side glows red for
	2.5 seconds and then drops, so the pier narrows from 40 wide to 16 and
	pushes everyone toward the hammers.

	What makes it different from the other survival maps: the danger is
	fixed and learnable (watch the hammers' rhythm), but the safe edges
	disappear, so late in the round there's nowhere to stand still.

	Layout (relative to the map origin, the pier's centre):
	  pier     40 (x) by 64 (z), top at y 0, made of 80 planks: 10 columns
	           4 wide (centres x -18 .. 18) by 8 rows 8 long. Folder
	           "Planks"; each plank has attribute Column (1..10).
	  hammers  swing along z (hinge axis "X"), arm 8, head 4 x 4 deep:
	             row z 0: one hammer at x 0, head 4 wide
	             rows z -20 and 20: two hammers at x -6 and 6, heads 7 wide
	           Heads never overlap each other: the middle one stays within
	           x +-2, the others within x 2.5..9.5 either side.
	  shrink   columns 1 and 10 drop at 20 s, 2 and 9 at 38 s, 3 and 8 at
	           56 s (each after a 2.5 s red warning); x -8..8 is left
	  spawns   24 at x +-11, +-14, +-17 and z -30, -10, 10, 30, out of the
	           hammers' reach
	  sea      y -6 (Hazard): a fall is out

	Bots wander the pier and keep moving. Glowing planks are `Danger`,
	which they treat as no floor once they notice it, and a dropped plank
	can't be stood on or raycast, so they stay on what's left. They feel
	the hammers' knockback like players.
]]

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local PLANK = Color3.fromRGB(165, 120, 80)
local PLANK_ALT = Color3.fromRGB(145, 105, 70)
local GLOW = Color3.fromRGB(255, 70, 50)
local HEAD = Color3.fromRGB(80, 90, 110)
local SEA = Color3.fromRGB(40, 110, 170)

local COLUMNS = 10
local COLUMN_WIDTH = 4
local ROWS = 8
local ROW_LENGTH = 8
local WARN = 2.5
-- When each pair of columns drops (seconds into the round).
local DROPS = {
	{ at = 20, columns = { 1, 10 } },
	{ at = 38, columns = { 2, 9 } },
	{ at = 56, columns = { 3, 8 } },
}
local PIVOT_Y = 13 -- floor + arm (8) + head height (4) + 1 clearance

local function columnX(column: number): number
	return -COLUMNS * COLUMN_WIDTH / 2 + (column - 0.5) * COLUMN_WIDTH
end

local function rowZ(row: number): number
	return -ROWS * ROW_LENGTH / 2 + (row - 0.5) * ROW_LENGTH
end

local function build(model: Model, origin: Vector3)
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z)
	end

	local planks = Instance.new("Folder")
	planks.Name = "Planks"
	for column = 1, COLUMNS do
		for row = 1, ROWS do
			local plank = Build.box(
				planks,
				string.format("Plank_%d_%d", column, row),
				at(columnX(column), -0.5, rowZ(row)),
				Vector3.new(COLUMN_WIDTH, 1, ROW_LENGTH),
				if (column + row) % 2 == 0 then PLANK else PLANK_ALT
			)
			plank.Material = Enum.Material.WoodPlanks
			plank:SetAttribute("Column", column)
		end
	end
	planks.Parent = model

	-- Support posts under the pier (scenery only).
	for _, x in { -18, 18 } do
		for _, z in { -28, 0, 28 } do
			local piling = Build.box(model, "Piling", at(x, -4, z), Vector3.new(1.5, 6, 1.5), PLANK_ALT)
			-- No collide: once the outer planks drop, nobody should be
			-- able to land on a piling and wait out the round.
			piling.CanCollide = false
			piling.CanQuery = false
		end
	end

	-- The hammers.
	local hammers = {
		{ x = 0, z = 0, head = Vector3.new(4, 4, 4), width = 28, period = 2.6, phase = 0 },
		{ x = -6, z = -20, head = Vector3.new(7, 4, 4), width = 12, period = 3.0, phase = 0.25 },
		{ x = 6, z = -20, head = Vector3.new(7, 4, 4), width = 12, period = 3.0, phase = 0.75 },
		{ x = -6, z = 20, head = Vector3.new(7, 4, 4), width = 12, period = 3.3, phase = 0.5 },
		{ x = 6, z = 20, head = Vector3.new(7, 4, 4), width = 12, period = 3.3, phase = 0 },
	}
	for i, h in hammers do
		local hammer = Obstacles.hammer(model, at(h.x, PIVOT_Y, h.z), 8, {
			amplitude = 60,
			period = h.period,
			phase = h.phase,
			axis = "X",
			headSize = h.head,
			gantryWidth = h.width,
			floorY = origin.Y,
			color = HEAD,
		})
		hammer.Name = "Hammer" .. i
	end
	-- Gantry posts over the planks that drop (|x| > 8) don't collide, so
	-- nobody can land on one and wait out the round over the sea.
	for _, child in model:GetChildren() do
		if child.Name == "GantryPost" and child:IsA("BasePart") and math.abs(child.Position.X - origin.X) > 8 then
			child.CanCollide = false
			child.CanQuery = false
		end
	end

	-- Spawns, out of the hammers' reach, facing the middle.
	local spawns = Instance.new("Folder")
	spawns.Name = "Spawns"
	local index = 0
	for _, x in { -17, -14, -11, 11, 14, 17 } do
		for _, z in { -30, -10, 10, 30 } do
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

	Build.sign(model, "PENDULUM PIER", at(0, 20, 36), at(0, 20, 0), Vector2.new(28, 6))

	Obstacles.hazardFloor(model, at(0, -6, 0), Vector2.new(200, 200), SEA)
end

-- Narrow the pier: warn a pair of columns, then drop them.
local function start(loaded, _ctx)
	local folder = loaded.model:FindFirstChild("Planks")
	local byColumn: { [number]: { BasePart } } = {}
	for _, plank in (if folder then folder:GetChildren() else {}) do
		local column = plank:GetAttribute("Column")
		if plank:IsA("BasePart") and type(column) == "number" then
			byColumn[column] = byColumn[column] or {}
			table.insert(byColumn[column], plank)
		end
	end

	local elapsed = 0
	local nextDrop = 1
	local warned = false

	local function each(columns: { number }, fn: (BasePart) -> ())
		for _, column in columns do
			for _, plank in byColumn[column] or {} do
				fn(plank)
			end
		end
	end

	return {
		update = function(dt: number)
			elapsed += dt
			local drop = DROPS[nextDrop]
			if not drop then
				return
			end
			if not warned and elapsed >= drop.at - WARN then
				warned = true
				each(drop.columns, function(plank)
					plank.Color = GLOW
					plank.Material = Enum.Material.Neon
					plank:SetAttribute("Danger", true)
				end)
			end
			if elapsed >= drop.at then
				each(drop.columns, function(plank)
					plank:SetAttribute("Danger", nil)
					plank.CanCollide = false
					plank.CanQuery = false
					plank.CanTouch = false
					plank.Transparency = 1
				end)
				nextDrop += 1
				warned = false
			end
		end,
		cleanup = function() end,
	}
end

return {
	id = "PendulumPier",
	displayName = "Pendulum Pier",
	mode = "Survival",
	description = "Dodge the swinging hammers on a shrinking pier! Get knocked into the sea and you're out.",
	rounds = true,
	final = true,
	minPlayers = 1,
	weight = 0.9,
	timeLimit = 90,
	-- AI contestants wander the pier; glowing planks are `Danger`.
	botArea = { x = 0, z = 0, radius = 20, margin = 3 },
	botKeepMoving = true,
	build = build,
	start = start,
}
