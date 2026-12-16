--[[
	Ice Breaker (survival)
	======================
	A frozen pond of slippery ice slabs around a small snow island. Every
	few seconds a crack runs straight across the pond: the slabs along it
	go white and shake for a moment, then break and sink into the icy
	water. Cracks come faster as the round goes on, and a slow sweeper on
	the island keeps the safe middle busy. Fall in and you're out.

	Layout (relative to the map origin, the pond's centre):
	  slabs        8 x 8 ice slabs on an 8.4 grid, top at y 0, filling a
	               circle 44 studs out (Slippery, low friction)
	  snow island  15 across in the middle, on top of the ice; never breaks
	  sweeper      30 long on the island, slow
	  spawn ring   radius 30
	  water        y -12 (Hazard: touching it knocks you out)

	The crack maths (where a line hits, how big a crack may be, how fast
	waves come) is in Shared/IceLogic.luau and unit-tested. A cracked slab
	gets the attribute Cracked = true: a public warning, the same thing
	players see as the white colour (bots read it to step away).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local IceLogic = require(ReplicatedStorage.Shared.IceLogic)
local Tags = require(ReplicatedStorage.Shared.Tags)

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local C = Build.Colors

local SLAB = 8
local PITCH = 8.4
local POND_RADIUS = 44
local ISLAND_RADIUS = 7.5
local ICE_COLORS = { Color3.fromRGB(170, 230, 255), Color3.fromRGB(150, 215, 250) }
local CRACKED_COLOR = Color3.fromRGB(245, 250, 255)
local WATER = Color3.fromRGB(40, 110, 200)

local FIRST_WAVE = 6 -- seconds after GO
local SLOW, FAST, RAMP = 7, 3, 70 -- wave interval eases from 7 s to 3 s over 70 s
local CRACK_WIDTH = 4.5 -- slabs within this of the line crack
local MAX_SHARE = 0.2 -- one crack breaks at most this share of what's left
local WARNING = 1.8 -- seconds a slab shakes before it sinks

local function build(model: Model, origin: Vector3)
	local folder = Instance.new("Folder")
	folder.Name = "Ice"
	local n = math.floor(POND_RADIUS * 2 / PITCH)
	local first = -(n - 1) / 2 * PITCH
	for row = 1, n do
		for col = 1, n do
			local x, z = first + (col - 1) * PITCH, first + (row - 1) * PITCH
			local d = math.sqrt(x * x + z * z)
			if d <= POND_RADIUS - SLAB / 2 then
				Build.part(folder, {
					Name = "Slab",
					Size = Vector3.new(SLAB, 1.5, SLAB),
					Position = origin + Vector3.new(x, -0.75, z),
					Color = ICE_COLORS[(row + col) % 2 + 1],
					Material = Enum.Material.Ice,
					Tags = { Tags.Slippery },
					Attributes = { Friction = 0.12 },
				})
			end
		end
	end
	folder.Parent = model

	-- The island sits a hair above the ice (no flicker where they overlap)
	-- and stays when the slabs under it break.
	Build.disc(model, "SnowIsland", origin + Vector3.new(0, -0.85, 0), ISLAND_RADIUS * 2, 2, C.white)
	Obstacles.sweeper(model, origin + Vector3.new(0, 1.6, 0), 30, 0.7, C.spinner)

	Build.spawnRing(model, origin, 30, 24)
	Build.sign(model, "ICE BREAKER", origin + Vector3.new(0, 18, POND_RADIUS + 6), origin, Vector2.new(28, 6))
	Obstacles.hazardFloor(model, origin + Vector3.new(0, -12, 0), Vector2.new(170, 170), WATER)
end

-- Shake a slab in place for WARNING seconds, then let it sink.
local function breakSlab(slab: BasePart)
	local home = slab.CFrame
	slab:SetAttribute("Cracked", true)
	slab.Color = CRACKED_COLOR
	slab.Material = Enum.Material.Glacier
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < WARNING and slab.Parent do
			local k = 0.1 + 0.3 * (os.clock() - t0) / WARNING
			slab.CFrame = home * CFrame.new((math.random() - 0.5) * k, 0, (math.random() - 0.5) * k)
			task.wait(0.05)
		end
		if not slab.Parent then
			return
		end
		slab.CanCollide = false
		slab.CanQuery = false
		slab.CanTouch = false
		for i = 1, 12 do
			if not slab.Parent then
				return
			end
			slab.CFrame = home * CFrame.new(0, -i * 0.6, 0) * CFrame.Angles(i * 0.02, 0, i * 0.015)
			slab.Transparency = i / 12
			task.wait(0.05)
		end
	end)
end

local function start(loaded, _ctx)
	local folder = loaded.model:FindFirstChild("Ice")
	local parts: { BasePart } = {}
	local slabs = {}
	if folder then
		for _, slab in folder:GetChildren() do
			if slab:IsA("BasePart") then
				local p = slab.Position - loaded.origin
				table.insert(parts, slab)
				table.insert(slabs, { x = p.X, z = p.Z, alive = true })
			end
		end
	end
	local rng = Random.new()
	local rand = function()
		return rng:NextNumber()
	end
	local elapsed = 0
	local nextWave = FIRST_WAVE
	return {
		update = function(dt: number)
			elapsed += dt
			if elapsed < nextWave then
				return
			end
			nextWave = elapsed + IceLogic.waveInterval(elapsed, SLOW, FAST, RAMP)
			local hit = IceLogic.pickCrack(slabs, POND_RADIUS - 8, CRACK_WIDTH, MAX_SHARE, rand)
			for _, i in hit or {} do
				slabs[i].alive = false
				breakSlab(parts[i])
			end
		end,
	}
end

return {
	id = "IceBreaker",
	displayName = "Ice Breaker",
	mode = "Survival",
	description = "Cracks race across the frozen pond. Slide clear before the ice gives way!",
	rounds = true,
	final = true,
	minPlayers = 1,
	weight = 0.9,
	timeLimit = 120,
	-- AI contestants wander the pond and step off slabs marked Cracked
	-- (BotBrain checks the ground under its target).
	botArea = { x = 0, z = 0, radius = 34, margin = 4 },
	build = build,
	start = start,
}
