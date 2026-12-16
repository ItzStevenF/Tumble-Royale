--[[
	Treadmill Tumble (survival)
	===========================
	The whole floor is one huge treadmill rolling toward an open edge. Keep
	running against it, dodge the blocks that slide across it and knock you
	back, and don't get carried over the front. The belt speeds up as the
	round goes on. Fall and you're out; the last ones on the belt qualify.

	What makes it different from the other survival maps: nothing drops
	away under you. The danger is the floor moving, so standing still is
	the mistake. Four little rest islands sit on the belt (they don't move),
	but they crumble a moment after you step on them and come back a few
	seconds later, so you can only catch your breath.

	Layout (relative to the map origin, the belt's centre):
	  belt      44 wide (x -22..22), 84 long (z -42..42), top at y 0, one
	            Conveyor part pushing toward -Z. Speed starts at BELT_START
	            and climbs to BELT_MAX over RAMP seconds (start()).
	  walls     a tall back wall at z 43 and side rails along both sides,
	            so the only way off is the open front edge at z -42
	  sliders   three blocks sliding side to side across the belt at
	            z 4, -14 and -30 (MovingPlatform + Knockback)
	  islands   four 6 x 6 rest islands (Crumble, comes back after 4 s)
	            at (+-16, 20) and (+-12, -6)
	  spawns    a 5 x 5 grid near the back (z 34 down to 14), facing the
	            back wall, clear of every slider lane
	  pit       y -20 (Hazard): falling knocks you out

	Bots wander near the back of the belt (botArea) and keep moving, so
	they walk against the belt like a player; the belt carries them with
	physics. Slower bots get carried toward the edge as it speeds up.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tags = require(ReplicatedStorage.Shared.Tags)

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local C = Build.Colors
local WALL = Color3.fromRGB(70, 75, 100)
local STRIPE = Color3.fromRGB(255, 200, 40)
local SLIDER = Color3.fromRGB(230, 90, 60)
local ISLAND = Color3.fromRGB(120, 200, 140)
local PIT = Color3.fromRGB(35, 30, 50)

local HALF_WIDTH = 22
local HALF_LENGTH = 42
local BELT_START = 8 -- studs per second toward the edge at GO
local BELT_MAX = 15 -- at the end of the ramp (run speed is about 23)
local RAMP = 75 -- seconds to go from BELT_START to BELT_MAX

local SLIDERS = {
	{ z = 4, period = 5, phase = 0 },
	{ z = -14, period = 6, phase = 0.5 },
	{ z = -30, period = 4.5, phase = 0.25 },
}
local ISLANDS = { { -16, 20 }, { 16, 20 }, { -12, -6 }, { 12, -6 } }

local function build(model: Model, origin: Vector3)
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z)
	end

	-- The belt: one conveyor whose LookVector points at the open edge.
	Build.part(model, {
		Name = "Treadmill",
		Size = Vector3.new(HALF_WIDTH * 2, 1, HALF_LENGTH * 2),
		CFrame = CFrame.lookAlong(at(0, -0.5, 0), -Vector3.zAxis),
		Color = C.conveyor,
		Tags = { Tags.Conveyor },
		Attributes = { Speed = BELT_START },
	})
	-- A yellow warning stripe along the front edge (flush with the belt).
	local stripe = Build.box(model, "EdgeStripe", at(0, -0.45, -HALF_LENGTH + 0.5), Vector3.new(HALF_WIDTH * 2, 1, 1), STRIPE)
	stripe.Material = Enum.Material.Neon
	stripe.CanCollide = false

	-- Back wall and side rails.
	Build.box(model, "BackWall", at(0, 5, HALF_LENGTH + 1), Vector3.new(HALF_WIDTH * 2 + 4, 12, 2), WALL)
	for _, side in { -1, 1 } do
		Build.box(model, "SideRail", at(side * (HALF_WIDTH + 1), 1.5, 1), Vector3.new(2, 5, HALF_LENGTH * 2 + 2), WALL)
	end

	-- Sliders: blocks that slide across the belt and knock you back.
	-- They float 0.1 above the belt so the belt doesn't drag them.
	for i, slider in SLIDERS do
		local block = Obstacles.movingWall(model, at(0, 1.8, slider.z), Vector3.new(7, 3.4, 3), HALF_WIDTH * 2 - 10, slider.period, slider.phase)
		block.Name = "Slider" .. i
		block.Color = SLIDER
		block:AddTag(Tags.Knockback)
		block:SetAttribute("Force", 40)
		block:SetAttribute("Up", 16)
	end

	-- Rest islands: still ground, but they crumble and come back.
	for i, spot in ISLANDS do
		Build.part(model, {
			Name = "RestIsland" .. i,
			Size = Vector3.new(6, 1, 6),
			Position = at(spot[1], 0, spot[2]),
			Color = ISLAND,
			Tags = { Tags.Crumble },
			Attributes = { Delay = 1.2, Respawn = 4 },
		})
	end

	Build.spawnGrid(model, at(0, 0, 34), Vector3.zAxis, 24, 5)
	Build.sign(model, "TREADMILL TUMBLE", at(0, 15, HALF_LENGTH + 1), at(0, 15, 0), Vector2.new(30, 6))

	Obstacles.hazardFloor(model, at(0, -20, -20), Vector2.new(160, 200), PIT)
end

-- Speed the belt up steadily from BELT_START to BELT_MAX.
local function start(loaded, _ctx)
	local belt = loaded.model:FindFirstChild("Treadmill") :: BasePart
	local elapsed = 0
	local shown = BELT_START
	belt:SetAttribute("Speed", BELT_START)
	return {
		update = function(dt: number)
			elapsed += dt
			local speed = BELT_START + (BELT_MAX - BELT_START) * math.clamp(elapsed / RAMP, 0, 1)
			-- Only touch the attribute when it changes by a useful amount.
			if math.abs(speed - shown) >= 0.25 then
				shown = speed
				belt:SetAttribute("Speed", speed)
			end
		end,
	}
end

return {
	id = "TreadmillTumble",
	displayName = "Treadmill Tumble",
	mode = "Survival",
	description = "Keep running on the treadmill! It speeds up, and the front edge is open.",
	rounds = true,
	final = false,
	minPlayers = 1,
	weight = 1,
	timeLimit = 90,
	-- AI contestants: wander the back half of the belt and never stand still.
	botArea = { x = 0, z = 18, radius = 16, margin = 3 },
	botKeepMoving = true,
	build = build,
	start = start,
}
