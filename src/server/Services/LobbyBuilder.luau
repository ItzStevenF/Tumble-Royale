--[[
	LobbyBuilder
	============
	Builds the lobby players spawn in between matches (Phase 2 layout; the
	polished 3D menu scene comes in Phase 6). Built in code so a fresh
	Rojo build works with no manual Studio work.

	Layout (centred on Config.Places.LobbyCenter, players face +Z):
	  * round hangout floor with a raised rim
	  * spawn pad in the middle (the only SpawnLocation in the game)
	  * champion podium at the front
	  * a few bounce pads to play with while waiting
	  * practice pad that teleports to the movement test arena (if built)

	If workspace already has a "Lobby" (e.g. built by hand in Studio), this
	does nothing, so a hand-made lobby can replace it later. A hand-made
	lobby needs a SpawnLocation and a part named "Podium".
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Tags = require(ReplicatedStorage.Shared.Tags)

local Build = require(script.Parent.Parent.Util.Build)

local LobbyBuilder = {}

local C = Build.Colors

function LobbyBuilder.init()
	if workspace:FindFirstChild("Lobby") then
		return
	end
	local lobby = Instance.new("Model")
	lobby.Name = "Lobby"

	local center = Config.Places.LobbyCenter
	local radius = 70

	-- Floor and rim -------------------------------------------------------
	Build.disc(lobby, "Floor", center + Vector3.new(0, -1, 0), radius * 2, 2, C.floor)
	Build.disc(lobby, "Rim", center + Vector3.new(0, -1.5, 0), radius * 2 + 8, 2, C.edge)
	Build.disc(lobby, "Ring", center + Vector3.new(0, 0.05, 0), 46, 0.1, C.floorAlt)

	-- Spawn ---------------------------------------------------------------
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "LobbySpawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(14, 1, 14)
	spawn.CFrame = CFrame.new(center + Vector3.new(0, 0.5, 0))
	spawn.Color = C.grape
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Neutral = true
	spawn.Duration = 0 -- no force field bubble
	spawn.Parent = lobby
	local decal = spawn:FindFirstChildOfClass("Decal")
	if decal then
		decal:Destroy()
	end

	-- Title sign and podium -----------------------------------------------
	local front = center + Vector3.new(0, 0, 52)
	Build.sign(lobby, "TUMBLE ROYALE", front + Vector3.new(0, 16, 6), center, Vector2.new(40, 10))
	Build.box(lobby, "PodiumBase", front + Vector3.new(0, 1, 0), Vector3.new(16, 2, 12), C.edge)
	local podium = Build.box(lobby, "Podium", front + Vector3.new(0, 3, 0), Vector3.new(10, 2, 8), C.finish)
	podium:SetAttribute("Note", "Champion stands here after a match")
	Build.sign(lobby, "CHAMPION", front + Vector3.new(0, 7.5, 4.5), center, Vector2.new(12, 2.5))

	-- Bounce pads to mess around on ------------------------------------------
	for i, angle in { -50, 50, 130, 230 } do
		local a = math.rad(angle)
		local pos = center + Vector3.new(math.sin(a) * 40, 0.2, math.cos(a) * 40)
		Build.part(lobby, {
			Name = "LobbyBouncer" .. i,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.6, 9, 9),
			CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)),
			Color = C.bounce,
			Material = Enum.Material.Neon,
			Attributes = { Power = 85 },
			Tags = { Tags.Bouncy },
		})
	end

	-- Practice pad ----------------------------------------------------------
	if Config.World.BuildTestArena then
		local padPos = center + Vector3.new(-48, 0.25, -30)
		Build.part(lobby, {
			Name = "PracticePad",
			Size = Vector3.new(12, 0.5, 12),
			Position = padPos,
			Color = C.mint,
			Material = Enum.Material.Neon,
			Attributes = { Destination = Config.Places.PracticeStart, SetCheckpoint = true },
			Tags = { Tags.Teleporter },
		})
		Build.sign(lobby, "PRACTICE COURSE", padPos + Vector3.new(0, 7, 0), center, Vector2.new(14, 3.5))
	end

	lobby.Parent = workspace
end

-- Where to put a player returning to the lobby (spread around the spawn).
function LobbyBuilder.randomSpot(): CFrame
	local center = Config.Places.LobbyCenter
	local a = math.random() * math.pi * 2
	local r = 8 + math.random() * 14
	return CFrame.lookAlong(center + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r), Vector3.new(0, 0, 1))
end

-- Top of the champion podium.
function LobbyBuilder.podiumSpot(): CFrame
	local lobby = workspace:FindFirstChild("Lobby")
	local podium = lobby and lobby:FindFirstChild("Podium") :: BasePart?
	if podium then
		return CFrame.lookAlong(podium.Position + Vector3.new(0, podium.Size.Y / 2, 0), Vector3.new(0, 0, -1))
	end
	return LobbyBuilder.randomSpot()
end

return LobbyBuilder
