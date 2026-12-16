--[[
	Last Tile (survival)
	====================
	Two floors of tiles hang over the slime. A tile you stand on blinks red
	and drops away a moment later (tag `Crumble`, see BreakablesService).
	Fall through the top floor and you land on the bottom one; fall through
	that and you are out. Keep moving, and try to leave holes behind you.

	Layout (relative to the map origin):
	  top floor     9 x 9 tiles, top surface at y 0
	  bottom floor 10 x 10 tiles, top surface at y -22 (bigger, so falls
	               from the top floor land on it)
	  slime         y -45 (Hazard: touching it knocks you out)
	  Corner towers are decoration only.

	Survival mode: the last N standing qualify; in the final, the last one
	on a tile wins.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tags = require(ReplicatedStorage.Shared.Tags)

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local C = Build.Colors

local TILE = 7 -- tile width (studs)
local GAP = 0.5 -- thin seam between tiles (too narrow to fall through)

local TOP_COLORS = { C.mint, C.sky }
local BOTTOM_COLORS = { C.peach, C.grape }

local function tileFloor(model: Model, name: string, centre: Vector3, count: number, delay: number, colors: { Color3 })
	local folder = Instance.new("Folder")
	folder.Name = name
	local pitch = TILE + GAP
	local first = -(count - 1) / 2 * pitch
	for row = 1, count do
		for col = 1, count do
			local x = first + (col - 1) * pitch
			local z = first + (row - 1) * pitch
			Build.part(folder, {
				Name = string.format("Tile_%d_%d", row, col),
				Size = Vector3.new(TILE, 1.5, TILE),
				Position = centre + Vector3.new(x, -0.75, z),
				Color = colors[(row + col) % 2 + 1],
				Tags = { Tags.Crumble },
				Attributes = { Delay = delay },
			})
		end
	end
	folder.Parent = model
end

local function build(model: Model, origin: Vector3)
	tileFloor(model, "TopFloor", origin, 9, 0.55, TOP_COLORS)
	tileFloor(model, "BottomFloor", origin + Vector3.new(0, -22, 0), 10, 0.45, BOTTOM_COLORS)

	-- 24 spawns spread over the middle of the top floor.
	Build.spawnGrid(model, origin + Vector3.new(0, 0, 12), Vector3.zAxis, 24, 6)

	-- Corner towers (decoration; they stand outside both floors).
	local reach = 10 * (TILE + GAP) / 2 + 5
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local base = origin + Vector3.new(sx * reach, -45, sz * reach)
			Build.box(model, "Tower", base + Vector3.new(0, 30, 0), Vector3.new(4, 60, 4), C.edge)
			Build.box(model, "TowerCap", base + Vector3.new(0, 61, 0), Vector3.new(6, 2, 6), C.spinner)
		end
	end
	Build.sign(model, "LAST TILE", origin + Vector3.new(0, 16, 42), origin, Vector2.new(26, 6))

	Obstacles.hazardFloor(model, origin + Vector3.new(0, -45, 0), Vector2.new(160, 160))
end

return {
	id = "LastTile",
	displayName = "Last Tile",
	mode = "Survival",
	description = "Tiles drop after you step on them. Don't be the one who runs out.",
	rounds = true,
	final = true,
	minPlayers = 1,
	weight = 1,
	timeLimit = 150,
	-- AI contestants (Phase 8): wander to tiles that still exist, never
	-- standing still for long (tiles crumble underfoot).
	botArea = { x = 0, z = 0, radius = 30, margin = 3 },
	botKeepMoving = true,
	build = build,
}
