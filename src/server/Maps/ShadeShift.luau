--[[
	Shade Shift (survival)
	======================
	A square floor of coloured tiles over a deep pit, with a big board at
	one end. The board calls a colour (shown as the colour and written as
	its name) and counts down; when it hits zero, every tile of any other
	colour drops away for a moment. Get onto the right colour in time.
	Then the floor comes back with fresh colours for the next call. Calls
	get quicker and more colours come into play. Fall and you're out.

	Layout (relative to the map origin, the floor's centre):
	  floor    8 x 8 tiles on a 7-stud grid (56 x 56), top at y 0
	  board    a big panel 34 studs north of the centre, facing the floor
	  spawns   a grid of 24 in the middle, facing the board
	  pit      y -20 (Hazard: touching it knocks you out)

	The rules (dealing colours, picking calls, timings) are in
	Shared/ShadeLogic.luau and unit-tested. While a colour is called, every
	tile of another colour carries the attribute Danger = true: that is
	exactly what a player knows from the board (bots treat those tiles as
	gaps and head for a safe one after their reaction time).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ShadeLogic = require(ReplicatedStorage.Shared.ShadeLogic)

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local C = Build.Colors

local GRID = 8
local PITCH = 7
local TILE = 6.8
local BOARD_OUT = 34
local NEUTRAL = Color3.fromRGB(235, 235, 240)
local PIT = Color3.fromRGB(30, 30, 45)

-- Timings (seconds).
local FIRST_CALL = 3
local SHOW_SLOW, SHOW_FAST, SHOW_STEP = 5, 2.5, 0.3
local DROP_TIME = 2.5 -- how long the wrong tiles stay gone
local CALM_TIME = 1.5 -- pause with a full white floor before the next call
local MIN_EACH = 3 -- tiles of each colour in play, at least

local function build(model: Model, origin: Vector3)
	local floor = Instance.new("Folder")
	floor.Name = "ShadeTiles"
	local first = -(GRID - 1) / 2 * PITCH
	local index = 0
	for row = 1, GRID do
		for col = 1, GRID do
			index += 1
			local part = Build.part(floor, {
				Name = string.format("Tile_%d_%d", row, col),
				Size = Vector3.new(TILE, 1.5, TILE),
				Position = origin + Vector3.new(first + (col - 1) * PITCH, -0.75, first + (row - 1) * PITCH),
				Color = NEUTRAL,
				Material = Enum.Material.SmoothPlastic,
			})
			part:SetAttribute("TileIndex", index)
		end
	end
	floor.Parent = model
	-- A frame under the tile edges so the grid reads as one floor.
	local half = GRID * PITCH / 2
	for _, side in { -1, 1 } do
		Build.box(model, "Frame", origin + Vector3.new(side * (half + 0.5), -1, 0), Vector3.new(1, 2, GRID * PITCH + 2), C.edge)
		Build.box(model, "Frame", origin + Vector3.new(0, -1, side * (half + 0.5)), Vector3.new(GRID * PITCH, 2, 1), C.edge)
	end

	Build.spawnGrid(model, origin, Vector3.zAxis, 24, 5)

	-- The board: a big panel on two legs, facing the floor, with a
	-- SurfaceGui for the colour's name and the countdown.
	local boardAt = origin + Vector3.new(0, 14, BOARD_OUT)
	for _, side in { -1, 1 } do
		Build.box(model, "BoardLeg", boardAt + Vector3.new(side * 13, -16, 1.5), Vector3.new(2, 36, 2), C.edge)
	end
	local board = Build.part(model, {
		Name = "Board",
		Size = Vector3.new(32, 14, 1),
		CFrame = CFrame.lookAt(boardAt, Vector3.new(origin.X, boardAt.Y, origin.Z)),
		Color = NEUTRAL,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
	})
	local gui = Instance.new("SurfaceGui")
	gui.Name = "BoardGui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Name = "Call"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0
	label.Text = "SHADE SHIFT"
	label.Parent = gui

	Obstacles.hazardFloor(model, origin + Vector3.new(0, -20, 0), Vector2.new(160, 160), PIT)
end

local function start(loaded, _ctx)
	local tiles: { [number]: BasePart } = {}
	local count = 0
	local folder = loaded.model:FindFirstChild("ShadeTiles")
	if folder then
		for _, part in folder:GetChildren() do
			local index = part:GetAttribute("TileIndex")
			if part:IsA("BasePart") and type(index) == "number" then
				tiles[index] = part
				count = math.max(count, index)
			end
		end
	end
	local board = loaded.model:FindFirstChild("Board") :: BasePart?
	local label = board and board:FindFirstChild("Call", true) :: TextLabel?

	local rng = Random.new()
	local rand = function()
		return rng:NextNumber()
	end

	local function setBoard(color: Color3, text: string)
		if board and board.Color ~= color then
			board.Color = color
		end
		if label and label.Text ~= text then
			label.Text = text
		end
	end

	local function restoreAll()
		for _, part in tiles do
			part.CanCollide = true
			part.CanQuery = true
			part.Transparency = 0
			part:SetAttribute("Danger", nil)
		end
	end

	-- state: "calm" (white floor), "show" (colour called, counting down),
	-- "drop" (wrong tiles gone)
	local state = "calm"
	local stateEnds = FIRST_CALL
	local call = 0
	local lastShade: number? = nil
	local dealt: { number } = {}
	local shade = 1
	local elapsed = 0

	local function beginCall()
		call += 1
		local colors = ShadeLogic.colorsFor(call)
		dealt = ShadeLogic.deal(count, colors, MIN_EACH, rand)
		shade = ShadeLogic.pickCall(dealt, colors, lastShade, rand)
		lastShade = shade
		for i, part in tiles do
			part.Color = ShadeLogic.Shades[dealt[i]].color
			-- Every other colour is now known to be going: mark it.
			part:SetAttribute("Danger", if dealt[i] ~= shade then true else nil)
		end
		state = "show"
		stateEnds = elapsed + ShadeLogic.showTime(call, SHOW_SLOW, SHOW_FAST, SHOW_STEP)
	end

	return {
		update = function(dt: number)
			elapsed += dt
			if state == "show" then
				local info = ShadeLogic.Shades[shade]
				setBoard(info.color, string.format("%s  %d", info.name, math.ceil(math.max(0, stateEnds - elapsed))))
			end
			if elapsed < stateEnds then
				return
			end
			if state == "calm" then
				beginCall()
			elseif state == "show" then
				for _, i in ShadeLogic.dropping(dealt, shade) do
					local part = tiles[i]
					if part then
						part.CanCollide = false
						part.CanQuery = false
						part.Transparency = 0.85
					end
				end
				state = "drop"
				stateEnds = elapsed + DROP_TIME
			else
				restoreAll()
				for _, part in tiles do
					part.Color = NEUTRAL
				end
				setBoard(NEUTRAL, "GET READY")
				state = "calm"
				stateEnds = elapsed + CALM_TIME
			end
		end,
		cleanup = function()
			restoreAll()
		end,
	}
end

return {
	id = "ShadeShift",
	displayName = "Shade Shift",
	mode = "Survival",
	description = "Stand on the colour the board calls before the rest of the floor drops!",
	rounds = true,
	final = true,
	minPlayers = 1,
	weight = 0.9,
	timeLimit = 150,
	-- AI contestants wander the floor; called-off tiles carry Danger, so
	-- they pick a tile of the called colour (after their reaction time).
	botArea = { x = 0, z = 0, radius = 24, margin = 3 },
	build = build,
	start = start,
}
