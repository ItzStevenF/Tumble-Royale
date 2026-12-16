--[[
	Jump Frenzy (survival)
	======================
	A round stage over the slime with two beams sweeping round it:
	  * the LOW beam skims the floor: jump it
	  * the HIGH beam is at head height: dive under it
	They turn at different speeds, so the gaps keep changing, and every
	few seconds both speed up. Get knocked off the edge and you're out.

	Layout (relative to the map origin):
	  stage   disc 60 across, top at y 0
	  beams   both 56 long, around the centre; low beam centre y 1.6,
	          high beam centre y 4.9 (bottom 4.1). They are at different
	          heights, so they can cross each other without touching.
	  slime   y -16
	  spawns  ring of 24 at radius 20, facing the middle

	The beams are still until GO (Speed 0 at build time); this map's
	start() hook sets their speeds and ramps them up.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tags = require(ReplicatedStorage.Shared.Tags)

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local C = Build.Colors

local LOW_START, HIGH_START = 0.9, -0.65 -- rad/s (negative = other way)
local SPEED_UP_EVERY = 8 -- seconds
local SPEED_UP_FACTOR = 1.12
local MAX_SPEED = 3.2

local function build(model: Model, origin: Vector3)
	Build.disc(model, "Stage", origin + Vector3.new(0, -1, 0), 60, 2, C.floorAlt)
	Build.disc(model, "StageRing", origin + Vector3.new(0, -1.05, 0), 62, 1.8, C.edge)
	Build.part(model, {
		Name = "Hub",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(7, 4, 4),
		CFrame = CFrame.new(origin + Vector3.new(0, 3.5, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = C.edge,
		CanCollide = false,
	})
	Build.part(model, {
		Name = "LowBeam",
		Anchored = false,
		Size = Vector3.new(56, 1.6, 1.6),
		Position = origin + Vector3.new(0, 1.6, 0),
		Color = C.spinner,
		Tags = { Tags.Spinner, Tags.Knockback },
		Attributes = { Speed = 0, Axis = "Y", Force = 55, Up = 26 },
	})
	Build.part(model, {
		Name = "HighBeam",
		Anchored = false,
		Size = Vector3.new(56, 1.6, 1.6),
		-- Start at right angles to the low beam.
		CFrame = CFrame.new(origin + Vector3.new(0, 4.9, 0)) * CFrame.Angles(0, math.rad(90), 0),
		Color = C.hazard,
		Tags = { Tags.Spinner, Tags.Knockback },
		Attributes = { Speed = 0, Axis = "Y", Force = 60, Up = 14 },
	})
	Build.spawnRing(model, origin, 20, 24)
	Build.sign(model, "JUMP FRENZY", origin + Vector3.new(0, 20, 40), origin, Vector2.new(28, 6))
	Build.sign(model, "JUMP the yellow, DIVE under the red", origin + Vector3.new(0, 14, 40), origin, Vector2.new(34, 3))
	Obstacles.hazardFloor(model, origin + Vector3.new(0, -16, 0), Vector2.new(180, 180))
end

local function start(loaded, _ctx)
	local low = loaded.model:FindFirstChild("LowBeam") :: BasePart
	local high = loaded.model:FindFirstChild("HighBeam") :: BasePart
	local lowSpeed, highSpeed = LOW_START, HIGH_START
	low:SetAttribute("Speed", lowSpeed)
	high:SetAttribute("Speed", highSpeed)
	local sinceSpeedUp = 0
	return {
		update = function(dt: number)
			sinceSpeedUp += dt
			if sinceSpeedUp >= SPEED_UP_EVERY then
				sinceSpeedUp = 0
				lowSpeed = math.clamp(lowSpeed * SPEED_UP_FACTOR, -MAX_SPEED, MAX_SPEED)
				highSpeed = math.clamp(highSpeed * SPEED_UP_FACTOR, -MAX_SPEED, MAX_SPEED)
				low:SetAttribute("Speed", lowSpeed)
				high:SetAttribute("Speed", highSpeed)
			end
		end,
	}
end

return {
	id = "JumpFrenzy",
	displayName = "Jump Frenzy",
	mode = "Survival",
	description = "Jump the yellow beam, dive under the red one. They keep speeding up!",
	rounds = true,
	final = true,
	minPlayers = 1,
	weight = 1,
	timeLimit = 100,
	-- AI contestants (Phase 8): stay on the disc and hop the beams.
	botArea = { x = 0, z = 0, radius = 24, margin = 4 },
	build = build,
	start = start,
}
