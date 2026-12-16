--[[
	False Footing (race)
	====================
	Two fields of round stepping pads over the slime. Every pad looks the
	same, but only some hold: the rest wobble for a moment when you land and
	then drop away for good. A pad that held keeps a glowing footprint, so
	the people behind you can follow your lead (or wait for someone brave).

	Fair by design: which pads hold is decided in the map's start hook and
	kept in a server-side table only. Real and fake pads are identical parts
	until stepped on, so neither players' clients nor bots can tell them
	apart. One safe path always runs across each field
	(Shared/FootingLayout.luau, unit-tested).

	Layout (relative to the map origin, players run toward +Z):
	  z -16..20    start plaza
	  field 1      6 rows at z 26..76, 5 pads per row at x -18, -9, 0, 9, 18
	               (pads 7 across, 3-stud gaps), about half hold
	  z  83..96    Breather Island, checkpoint 1 at z 89
	  field 2      7 rows at z 101..161, the safe path plus one decoy per row
	  z 167..185   finish plaza, finish line at z 172
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FootingLayout = require(ReplicatedStorage.Shared.FootingLayout)

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local C = Build.Colors

local XS = { -18, -9, 0, 9, 18 }
local PAD_SIZE = 7
local PAD_HEIGHT = 1
local FIELDS = {
	{ name = "Field1", firstZ = 26, rows = 6, decoys = 1 },
	{ name = "Field2", firstZ = 101, rows = 7, decoys = 0 },
}
local ROW_STEP = 10
local WIDTH = 46
local PAD_COLORS = { C.peach, C.sky, C.mint, C.grape }
local WOBBLE_TIME = 0.35 -- how long a fake pad shakes before it drops
local FOOTPRINT_MIX = 0.55 -- how far a held pad's colour moves toward white

local function rowZs(field): { number }
	local zs = {}
	for r = 1, field.rows do
		zs[r] = field.firstZ + (r - 1) * ROW_STEP
	end
	return zs
end

local function build(model: Model, origin: Vector3)
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z)
	end

	Build.box(model, "StartPlaza", at(0, -1, 2), Vector3.new(50, 2, 36), C.floorAlt)
	Build.spawnGrid(model, at(0, 0, 2), Vector3.zAxis, 24, 5)
	Build.sign(model, "FALSE FOOTING", at(0, 12, 22), at(0, 12, -20), Vector2.new(30, 6))

	for f, field in FIELDS do
		local folder = Instance.new("Folder")
		folder.Name = field.name
		for r, z in rowZs(field) do
			for c, x in XS do
				-- Every pad gets the same name and look; the start hook
				-- decides which hold. Row/Col attributes are public layout
				-- info only (they say where a pad is, not whether it holds).
				local pad = Build.disc(folder, "Pad", at(x, -PAD_HEIGHT / 2, z), PAD_SIZE, PAD_HEIGHT, PAD_COLORS[(r + f) % #PAD_COLORS + 1])
				pad:SetAttribute("Row", r)
				pad:SetAttribute("Col", c)
			end
		end
		folder.Parent = model
	end

	Build.box(model, "BreatherIsland", at(0, -1, 89.5), Vector3.new(WIDTH, 2, 13), C.floorAlt)
	Obstacles.checkpoint(model, at(0, 0, 89), WIDTH, 1)

	Build.box(model, "FinishPlaza", at(0, -1, 176), Vector3.new(50, 2, 18), C.finish)
	Obstacles.finishArch(model, at(0, 0, 172), WIDTH)

	Obstacles.hazardFloor(model, at(0, -14, 85), Vector2.new(120, 240))
end

-- Fake pad: shake in place, then fall away and stop being solid.
local function drop(pad: BasePart)
	local home = pad.CFrame
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < WOBBLE_TIME and pad.Parent do
			local k = (os.clock() - t0) / WOBBLE_TIME
			pad.CFrame = home * CFrame.new((math.random() - 0.5) * 0.4 * k, 0, (math.random() - 0.5) * 0.4 * k)
			task.wait(0.03)
		end
		if not pad.Parent then
			return
		end
		pad.CanCollide = false
		pad.CanQuery = false -- bots' ground checks now see the hole
		pad.CanTouch = false
		pad:SetAttribute("Gone", true)
		for i = 1, 10 do
			if not pad.Parent then
				return
			end
			pad.CFrame = home * CFrame.new(0, -i * 0.8, 0)
			pad.Transparency = i / 10
			task.wait(0.04)
		end
	end)
end

-- Held pad: leave a glowing footprint everyone can see.
local function footprint(pad: BasePart)
	pad.Color = pad.Color:Lerp(C.white, FOOTPRINT_MIX)
	pad.Material = Enum.Material.Neon
	pad:SetAttribute("Stepped", true)
end

local function start(loaded, _ctx)
	local rng = Random.new()
	local rand = function()
		return rng:NextNumber()
	end
	local connections: { RBXScriptConnection } = {}
	for _, field in FIELDS do
		local folder = loaded.model:FindFirstChild(field.name)
		if not folder then
			continue
		end
		-- Server-only secret: never written to an attribute or tag.
		local safe = FootingLayout.make(field.rows, #XS, field.decoys, rand)
		for _, pad in folder:GetChildren() do
			if not pad:IsA("BasePart") then
				continue
			end
			local holds = safe[pad:GetAttribute("Row")][pad:GetAttribute("Col")] == true
			local used = false
			table.insert(
				connections,
				pad.Touched:Connect(function(hit: BasePart)
					if used or not hit.Parent or not hit.Parent:FindFirstChildOfClass("Humanoid") then
						return
					end
					used = true
					if holds then
						footprint(pad)
					else
						drop(pad)
					end
				end)
			)
		end
	end
	return {
		cleanup = function()
			for _, connection in connections do
				connection:Disconnect()
			end
		end,
	}
end

return {
	id = "FalseFooting",
	displayName = "False Footing",
	mode = "Race",
	description = "Some pads hold, some drop away. Follow the glowing footprints!",
	rounds = true,
	final = false,
	minPlayers = 1,
	weight = 1,
	timeLimit = 120,
	-- AI contestants: each row is a `pads` step. Bots pick a pad from what
	-- they can see (dropped pads, footprints) with BotLogic.choosePad.
	botRoute = (function()
		local route: { any } = { { x = 0, z = 14, spread = 24 } }
		for i, field in FIELDS do
			for _, z in rowZs(field) do
				table.insert(route, { pads = { z = z, xs = XS } })
			end
			if i == 1 then
				table.insert(route, { x = 0, z = 92, spread = 24 })
			end
		end
		table.insert(route, { x = 0, z = 176, spread = 16 })
		return route
	end)(),
	build = build,
	start = start,
}
