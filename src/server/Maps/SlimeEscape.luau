--[[
	Slime Escape (race, falls knock you out)
	========================================
	A climb up and away from slime that keeps rising. Ten seconds after GO
	the slime starts to climb; anyone it catches, or who falls into it, is
	out of the round. Reach the summit to qualify.

	Layout (relative to the map origin, players run toward +Z and up):
	  z -16..16    start plaza, y 0
	  z  16..56    first ramp up to y 10
	  z  56..76    ledge with a sweeper bar (y 10)
	  z  76..112   stepping pads climbing 2 studs per hop (y 12..18)
	  z 112..124   rest ledge (y 18)
	  z 124..164   "Backslide": an uphill belt that pushes you back down,
	               with bumpers; side stairs are slower but safe
	  z 164..176   ledge (y 30)
	  z 176..204   two moving platforms across a gap
	  z 204..232   final ramp up to the summit (y 40)
	  z 232..260   summit plaza with the finish line at z 244

	The slime is one big Hazard part moved by this map's start() hook, so
	it rises the same for everyone. The hook also checks every contestant's
	height, so nobody survives inside the slime because a Touched event was
	missed.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchState = require(ReplicatedStorage.Shared.MatchState)
local Tags = require(ReplicatedStorage.Shared.Tags)

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)
local CharacterService = require(script.Parent.Parent.Services.CharacterService)
local Contestants = require(script.Parent.Parent.Match.Contestants)

local C = Build.Colors
local W = 30

local SLIME_START_Y = -8 -- top of the slime at GO
local SLIME_DELAY = 10 -- seconds before it starts to rise
local SLIME_SPEED = 0.55 -- studs per second
local SLIME_MAX_Y = 38 -- stops just below the summit
local SLIME_THICKNESS = 40

local function build(model: Model, origin: Vector3)
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z)
	end
	local function slab(name: string, z0: number, z1: number, top: number, width: number?, x: number?, color: Color3?)
		return Build.box(model, name, at(x or 0, top - 1, (z0 + z1) / 2), Vector3.new(width or W, 2, z1 - z0), color)
	end
	local function ramp(name: string, z0: number, z1: number, y0: number, y1: number, color: Color3?, tags: { string }?, attrs: { [string]: any }?)
		local run, rise = z1 - z0, y1 - y0
		local length = math.sqrt(run * run + rise * rise)
		local mid = at(0, (y0 + y1) / 2 - 1, (z0 + z1) / 2)
		local up = Vector3.new(0, rise, run).Unit
		-- lookAlong(-up) makes the LookVector point DOWN the slope, so a
		-- Conveyor tag on it pushes players back down.
		return Build.part(model, {
			Name = name,
			Size = Vector3.new(W, 2, length),
			CFrame = CFrame.lookAlong(mid, -up),
			Color = color or C.floor,
			Tags = tags,
			Attributes = attrs,
		})
	end

	-- Start ---------------------------------------------------------------------
	slab("StartPlaza", -16, 16, 0, 40, 0, C.floorAlt)
	Build.spawnGrid(model, at(0, 0, 10), Vector3.zAxis, 24, 5)
	Build.sign(model, "SLIME ESCAPE", at(0, 14, 15), at(0, 14, -20), Vector2.new(30, 6))

	-- First ramp and sweeper ledge ---------------------------------------------
	ramp("Ramp1", 16, 56, 0, 10)
	slab("SweeperLedge", 56, 76, 10)
	Obstacles.sweeper(model, at(0, 11.6, 66), 26, 1.3)

	-- Stepping pads: 6x6, 2 studs higher each, zig-zagging --------------------
	local y = 10
	for i, z in { 80, 88, 96, 104, 110 } do
		y += if i == 5 then 0 else 2
		local x = if i % 2 == 0 then 6 else -6
		Build.box(model, "Step", at(x, y - 0.75, z), Vector3.new(7, 1.5, 6), C.grape)
	end
	slab("RestLedge", 112, 124, 18)

	-- Backslide: belt pushes down; side stairs are the safe, slow way --------
	ramp("Backslide", 124, 164, 18, 30, C.conveyor, { Tags.Conveyor }, { Speed = 7 })
	for _, spot in { Vector3.new(-6, 0, 134), Vector3.new(7, 0, 144), Vector3.new(-2, 0, 154) } do
		local slopeY = 18 + (spot.Z - 124) / 40 * 12
		Obstacles.bumper(model, at(spot.X, slopeY - 0.5, spot.Z), 3, 3.5, 40)
	end
	for k = 0, 7 do
		-- Separate hop blocks along the right edge, outside the belt: no
		-- push-back, but every hop is a chance to fall into the slime.
		Build.box(model, "SideHop", at(W / 2 + 3.5, 19.5 + k * 1.5 - 0.5, 128 + k * 4.75), Vector3.new(4, 1, 3), C.floorAlt)
	end
	slab("UpperLedge", 164, 176, 30, W + 12)

	-- Moving platforms over a gap --------------------------------------------
	for i, z in { 184, 196 } do
		Build.part(model, {
			Name = "Ferry",
			Anchored = false,
			Size = Vector3.new(10, 1.5, 8),
			Position = at(0, 29.25, z),
			Color = C.platform,
			Tags = { Tags.MovingPlatform },
			Attributes = { Axis = "X", Travel = 16, Period = 4, Phase = (i - 1) * 0.5 },
		})
	end

	-- Final ramp and summit --------------------------------------------------
	ramp("SummitRamp", 204, 232, 30, 40)
	slab("Summit", 232, 260, 40, 44, 0, C.finish)
	Obstacles.finishArch(model, at(0, 40, 244), W)

	-- The rising slime. Name it so start() can find it.
	Build.part(model, {
		Name = "RisingSlime",
		Size = Vector3.new(220, SLIME_THICKNESS, 340),
		Position = at(0, SLIME_START_Y - SLIME_THICKNESS / 2, 120),
		Color = C.slime,
		Material = Enum.Material.Neon,
		Transparency = 0.15,
		CanCollide = false,
		Tags = { Tags.Hazard },
	})
end

-- Called at GO by MatchService. Raises the slime and knocks out anyone below it.
local function start(loaded, _ctx)
	local slime = loaded.model:FindFirstChild("RisingSlime") :: BasePart
	local baseY = loaded.origin.Y
	local elapsed = 0
	local top = SLIME_START_Y
	return {
		update = function(dt: number)
			elapsed += dt
			if elapsed > SLIME_DELAY then
				top = math.min(SLIME_MAX_Y, top + SLIME_SPEED * dt)
			end
			local pos = slime.Position
			slime.Position = Vector3.new(pos.X, baseY + top - SLIME_THICKNESS / 2, pos.Z)
			for _, player in Contestants.all() do
				-- Only players still climbing; finishers are safe on the summit.
				if MatchState.getStatus(player) == MatchState.Status.Contestant then
					local character = player.Character
					local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
					if root and root.Position.Y < baseY + top + 0.5 then
						CharacterService.reportFall(player, "Hazard")
					end
				end
			end
		end,
	}
end

return {
	id = "SlimeEscape",
	displayName = "Slime Escape",
	mode = "Race",
	fallEliminates = true,
	description = "The slime is rising. Climb! Falling in knocks you out.",
	rounds = true,
	final = false,
	minPlayers = 1,
	weight = 1,
	timeLimit = 110,
	-- AI contestants (Phase 8): zig-zag the pads, then either fight up
	-- the Backslide (bold) or take the side stairs (careful).
	botRoute = {
		{ x = 0, z = 20, spread = 16 },
		{ x = 0, z = 56, spread = 14 },
		{ x = 0, z = 74, spread = 10 },
		{ x = -6, z = 80, spread = 2 },
		{ x = 6, z = 88, spread = 2 },
		{ x = -6, z = 96, spread = 2 },
		{ x = 6, z = 104, spread = 2 },
		{ x = -6, z = 110, spread = 2 },
		{ x = 0, z = 118, spread = 10 },
		{
			branch = {
				{ risk = 0.6, points = { { x = 0, z = 126, spread = 12 }, { x = 0, z = 164, spread = 12 } } },
				{
					risk = 0.2,
					points = { { x = W / 2 + 3.5, z = 126, spread = 0 }, { x = W / 2 + 3.5, z = 166, spread = 0 } },
				},
			},
		},
		{ x = 0, z = 172, spread = 10 },
		{ x = 0, z = 184, spread = 3 },
		{ x = 0, z = 196, spread = 3 },
		{ x = 0, z = 206, spread = 10 },
		{ x = 0, z = 232, spread = 10 },
		{ x = 0, z = 246, spread = 10 },
	},
	build = build,
	start = start,
}
