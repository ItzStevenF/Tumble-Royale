--[[
	Door Disaster (race)
	====================
	Five walls of doors stand between the start and the finish. In each
	wall some doors burst open when you run into them (tag BreakableDoor)
	and the rest are solid. They all look the same, and which ones are real
	is shuffled every time the map loads. Once a door has burst it stays
	open for everyone behind you.

	Layout (relative to the map origin, players run toward +Z):
	  z -16..16    start plaza
	  z  16..156   course floor, 44 wide, open sides over the slime
	  walls at z 32, 54, 76, 98, 120 with 6 doors each; real doors per wall:
	               3, 3, 2, 2, 1 (it gets meaner)
	  checkpoints after walls 2 and 4 (z 64, 108)
	  bumpers between walls 3 and 4, a sweeper between walls 4 and 5
	  finish line at z 144, finish plaza to z 156
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tags = require(ReplicatedStorage.Shared.Tags)

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local C = Build.Colors

local DOORS = 6
local DOOR_W = 6
local POST_W = 1.2
local DOOR_H = 9
local WALL_W = DOORS * DOOR_W + (DOORS + 1) * POST_W -- 43.2
local WALL_ZS = { 32, 54, 76, 98, 120 } -- door walls (local z)
local DOOR_COLORS = { C.peach, C.sky, C.mint }

-- Picks `count` different indexes from 1..n.
local function pickReal(rng: Random, n: number, count: number): { [number]: boolean }
	local order = {}
	for i = 1, n do
		order[i] = i
	end
	for i = n, 2, -1 do -- Fisher-Yates shuffle
		local j = rng:NextInteger(1, i)
		order[i], order[j] = order[j], order[i]
	end
	local real = {}
	for i = 1, count do
		real[order[i]] = true
	end
	return real
end

local function wall(model: Model, centre: Vector3, realCount: number, rng: Random, color: Color3)
	local folder = Instance.new("Folder")
	folder.Name = "DoorWall"
	local real = pickReal(rng, DOORS, realCount)
	local left = -WALL_W / 2
	for i = 0, DOORS do
		-- Posts between and around the doors.
		local x = left + POST_W / 2 + i * (DOOR_W + POST_W)
		Build.box(folder, "Post", centre + Vector3.new(x, (DOOR_H + 1) / 2, 0), Vector3.new(POST_W, DOOR_H + 1, 2), C.edge)
	end
	Build.box(folder, "Lintel", centre + Vector3.new(0, DOOR_H + 1.5, 0), Vector3.new(WALL_W, 1.5, 2), C.edge)
	for i = 1, DOORS do
		local x = left + POST_W + (i - 1) * (DOOR_W + POST_W) + DOOR_W / 2
		Build.part(folder, {
			-- Same name and look for real and fake doors: no peeking in the
			-- Explorer either.
			Name = "Door",
			Size = Vector3.new(DOOR_W - 0.1, DOOR_H, 1),
			Position = centre + Vector3.new(x, DOOR_H / 2, 0),
			Color = color,
			Tags = if real[i] then { Tags.BreakableDoor } else nil,
		})
	end
	folder.Parent = model
end

local function build(model: Model, origin: Vector3)
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z)
	end
	local rng = Random.new()

	Build.box(model, "StartPlaza", at(0, -1, 0), Vector3.new(50, 2, 32), C.floorAlt)
	Build.spawnGrid(model, at(0, 0, 8), Vector3.zAxis, 24, 5)
	Build.sign(model, "DOOR DISASTER", at(0, 14, 15), at(0, 14, -20), Vector2.new(30, 6))
	Build.box(model, "Course", at(0, -1, 86), Vector3.new(WALL_W, 2, 140), C.floor)

	for i, z in WALL_ZS do
		local realCount = ({ 3, 3, 2, 2, 1 })[i]
		wall(model, at(0, 0, z), realCount, rng, DOOR_COLORS[(i - 1) % #DOOR_COLORS + 1])
	end

	Obstacles.checkpoint(model, at(0, 0, 64), WALL_W, 1)
	Obstacles.checkpoint(model, at(0, 0, 108), WALL_W, 2)

	for _, spot in { Vector3.new(-12, 0, 83), Vector3.new(0, 0, 88), Vector3.new(12, 0, 83), Vector3.new(-6, 0, 92), Vector3.new(6, 0, 92) } do
		Obstacles.bumper(model, at(spot.X, spot.Y, spot.Z), 3, 3, 45)
	end
	Obstacles.sweeper(model, at(0, 1.6, 109), 18, 1.6)

	Build.box(model, "FinishPlaza", at(0, -1, 150), Vector3.new(50, 2, 12), C.finish)
	Obstacles.finishArch(model, at(0, 0, 144), WALL_W)

	Obstacles.hazardFloor(model, at(0, -14, 70), Vector2.new(140, 220))
end

return {
	id = "DoorDisaster",
	displayName = "Door Disaster",
	mode = "Race",
	description = "Some doors burst open, some are solid. Guess fast!",
	rounds = true,
	final = false,
	minPlayers = 1,
	weight = 1,
	timeLimit = 120,
	-- AI contestants (Phase 8): at each wall a bot picks a door
	-- (BotLogic.chooseDoor), runs at it, and tries another if it holds.
	botRoute = (function()
		local xs = {}
		for i = 1, DOORS do
			xs[i] = -WALL_W / 2 + POST_W + (i - 1) * (DOOR_W + POST_W) + DOOR_W / 2
		end
		local route: { any } = { { x = 0, z = 22, spread = 20 } }
		for _, z in WALL_ZS do
			table.insert(route, { doors = { z = z, xs = xs } })
		end
		table.insert(route, { x = 0, z = 146, spread = 14 })
		return route
	end)(),
	build = build,
}
