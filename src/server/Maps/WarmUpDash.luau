--[[
	Warm-Up Dash (race)
	===================
	A short, friendly race used to test the round system in Phase 2. It
	stays in the rotation afterwards as an easy opener.

	Layout (relative to the map origin, players run toward +Z):
	  z   0     start plaza (spawn grid for 24)
	  z  20-60  runway with two rows of low hurdles
	  z  60-100 ramp up to a raised deck            checkpoint 1 at the top
	  z 100-140 deck with a spinning sweeper bar
	  z 140-180 downhill conveyor slide (speeds you up)
	  z 180-230 bumper garden                       checkpoint 2 at the start
	  z 230-262 finish plaza (Finish volume at z 236)
	  Slime (Hazard) underneath everything: falling = back to checkpoint.

	All dimensions are original; built with Util/Build helpers.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tags = require(ReplicatedStorage.Shared.Tags)

local Build = require(script.Parent.Parent.Util.Build)

local C = Build.Colors
local W = 36 -- course width

local function build(model: Model, origin: Vector3)
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z)
	end

	-- Start plaza -------------------------------------------------------------
	Build.box(model, "StartPlaza", at(0, -1, 0), Vector3.new(48, 2, 40), C.floorAlt)
	Build.spawnGrid(model, at(0, 0, 2), Vector3.zAxis, 24, 5)
	Build.sign(model, "WARM-UP DASH", at(0, 12, 22), at(0, 12, 0), Vector2.new(30, 7))

	-- Runway with hurdles -----------------------------------------------------
	Build.box(model, "Runway", at(0, -1, 40), Vector3.new(W, 2, 40), C.floor)
	for row, z in { 32, 48 } do
		-- Each row has a gap in a different place.
		local gapX = if row == 1 then -10 else 10
		for x = -15, 15, 6 do
			if math.abs(x - gapX) > 3 then
				Build.box(model, "Hurdle", at(x, 1.25, z), Vector3.new(5, 2.5, 1.5), C.grape)
			end
		end
	end

	-- Ramp up to the deck ------------------------------------------------------
	local rise, run = 8, 40
	local angle = math.atan2(rise, run)
	Build.part(model, {
		Name = "Ramp",
		Size = Vector3.new(W, 2, math.sqrt(rise * rise + run * run)),
		CFrame = CFrame.new(at(0, rise / 2 - 1, 80)) * CFrame.Angles(-angle, 0, 0),
		Color = C.floor,
	})
	Build.zone(model, "Checkpoint1", CFrame.new(at(0, rise + 3, 102)), Vector3.new(W, 6, 4), { Tags.Checkpoint }, { Order = 1 })

	-- Deck with sweeper ------------------------------------------------------
	local deckTop = rise
	Build.box(model, "Deck", at(0, deckTop - 1, 120), Vector3.new(W + 4, 2, 40), C.floorAlt)
	Build.part(model, {
		Name = "SweeperHub",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(6, 4, 4),
		CFrame = CFrame.new(at(0, deckTop + 3, 120)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = C.edge,
		CanCollide = false,
	})
	Build.part(model, {
		Name = "SweeperBar",
		Anchored = false,
		Size = Vector3.new(W - 2, 1.6, 1.6),
		Position = at(0, deckTop + 1.6, 120),
		Color = C.spinner,
		Tags = { Tags.Spinner, Tags.Knockback },
		Attributes = { Speed = 1.2, Axis = "Y", Force = 50, Up = 24 },
	})

	-- Downhill conveyor slide ---------------------------------------------------
	local downAngle = math.atan2(rise, run)
	Build.part(model, {
		Name = "SlideDown",
		Size = Vector3.new(W, 2, math.sqrt(rise * rise + run * run)),
		-- LookVector points downhill (+Z and down): conveyors push along it.
		CFrame = CFrame.lookAlong(at(0, rise / 2 - 1, 160), Vector3.new(0, -math.sin(downAngle), math.cos(downAngle))),
		Color = C.conveyor,
		Tags = { Tags.Conveyor },
		Attributes = { Speed = 10 },
	})

	-- Bumper garden ------------------------------------------------------------
	Build.box(model, "Garden", at(0, -1, 205), Vector3.new(W, 2, 50), C.floor)
	Build.zone(model, "Checkpoint2", CFrame.new(at(0, 3, 183)), Vector3.new(W, 6, 4), { Tags.Checkpoint }, { Order = 2 })
	for i, pos in { Vector3.new(-9, 0, 196), Vector3.new(9, 0, 204), Vector3.new(0, 0, 214), Vector3.new(-12, 0, 222) } do
		Build.part(model, {
			Name = "Bumper" .. i,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(6, 5, 5),
			CFrame = CFrame.new(at(pos.X, 3, pos.Z)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = C.bumper,
			Material = Enum.Material.Neon,
			Tags = { Tags.Knockback },
			Attributes = { Force = 55, Up = 16 },
		})
	end

	-- Finish plaza -----------------------------------------------------------------
	Build.box(model, "FinishPlaza", at(0, -1, 246), Vector3.new(48, 2, 32), C.finish)
	Build.box(model, "ArchLeft", at(-20, 7, 236), Vector3.new(3, 14, 3), C.edge)
	Build.box(model, "ArchRight", at(20, 7, 236), Vector3.new(3, 14, 3), C.edge)
	Build.box(model, "ArchTop", at(0, 15, 236), Vector3.new(43, 3, 3), C.edge)
	Build.sign(model, "FINISH", at(0, 15, 234.2), at(0, 15, 0), Vector2.new(20, 3))
	Build.zone(model, "FinishLine", CFrame.new(at(0, 4, 238)), Vector3.new(40, 8, 4), { Tags.Finish })

	-- Slime underneath everything ------------------------------------------------
	Build.part(model, {
		Name = "Slime",
		Size = Vector3.new(160, 2, 320),
		Position = at(0, -14, 130),
		Color = C.slime,
		Material = Enum.Material.Neon,
		Transparency = 0.1,
		Tags = { Tags.Hazard },
	})
end

return {
	id = "WarmUpDash",
	displayName = "Warm-Up Dash",
	mode = "Race",
	description = "Hop the hurdles, dodge the sweeper, slide to the finish.",
	rounds = true,
	final = true,
	minPlayers = 1,
	weight = 1,
	timeLimit = 120,
	-- AI contestants (Phase 8): local x/z points toward the finish. Lanes
	-- go through the hurdle gaps; `spread` is how far a bot may wander.
	botRoute = {
		{ x = 0, z = 22, spread = 20 },
		{ x = -10, z = 30, spread = 3 },
		{ x = -10, z = 35, spread = 2 },
		{ x = 10, z = 46, spread = 3 },
		{ x = 10, z = 51, spread = 2 },
		{ x = 0, z = 62, spread = 16 },
		{ x = 0, z = 102, spread = 16 },
		{ x = 0, z = 140, spread = 14 },
		{ x = 0, z = 182, spread = 14 },
		{ x = 0, z = 210, spread = 18 },
		{ x = 0, z = 240, spread = 12 },
	},
	build = build,
}
