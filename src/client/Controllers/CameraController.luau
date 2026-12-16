--[[
	CameraController (client)
	=========================
	Keeps Roblox's default camera (it already handles mouse, touch-drag and
	gamepad right-stick orbiting, zoom and wall occlusion on every platform)
	and layers party-game feel on top:

	  * zoom range suited to obstacle courses, starting a bit further out
	  * focus point raised so you see more of the course ahead
	  * speed-based FOV (feels faster at full run)
	  * FOV kick when diving
	  * small screen shake on knockbacks and hard landings

	All numbers are in Config.Camera.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Spring = require(ReplicatedStorage.Shared.Spring)
local Settings = require(script.Parent.Parent.Settings)

local CameraController = {}

local C = Config.Camera
local player = Players.LocalPlayer
local Movement

local fov = Spring.new(C.BaseFov, C.FovSpringSpeed)
local diveKick = 0
local shake = 0

local function applyZoomRange()
	-- Trick to set a starting zoom: briefly force min = max = StartZoom,
	-- then release the range on the next frame.
	player.CameraMaxZoomDistance = C.StartZoom
	player.CameraMinZoomDistance = C.StartZoom
	task.delay(0.1, function()
		player.CameraMaxZoomDistance = C.MaxZoom
		player.CameraMinZoomDistance = C.MinZoom
	end)
end

local function onCharacterAdded(character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.CameraOffset = Vector3.new(0, C.HeightOffset, 0)
	applyZoomRange()
end

local function step(dt: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local r = Movement.getRig()

	-- Speed-based FOV ----------------------------------------------------
	local speedFraction = 0
	if r then
		local v = r.root.AssemblyLinearVelocity
		local flatSpeed = Vector3.new(v.X, 0, v.Z).Magnitude
		speedFraction = math.clamp(
			(flatSpeed - Config.Movement.StartSpeed) / (Config.Movement.MaxSpeed - Config.Movement.StartSpeed),
			0,
			1
		)
	end
	diveKick = math.max(diveKick - dt * C.DiveFovKick * 2.5, 0)
	if not Settings.get("SpeedEffects") then
		speedFraction, diveKick = 0, 0
	end
	fov.target = C.BaseFov + speedFraction * C.SpeedFovBonus + diveKick
	camera.FieldOfView = fov:step(dt)

	-- Shake -----------------------------------------------------------------
	if shake > 0.001 then
		local t = os.clock() * 40
		local offset = Vector3.new(math.noise(t, 0, 1), math.noise(0, t, 2), 0) * shake
		camera.CFrame *= CFrame.new(offset)
		shake *= math.exp(-C.Shake.Decay * dt)
	else
		shake = 0
	end
end

function CameraController.addShake(amount: number)
	if not Settings.get("CameraShake") then
		return
	end
	shake = math.max(shake, amount)
end

function CameraController.init(movementController)
	Movement = movementController
	player.CharacterAdded:Connect(onCharacterAdded)
	if player.Character then
		task.spawn(onCharacterAdded, player.Character)
	end

	Movement.StateChanged:Connect(function(newState)
		if newState == "Diving" then
			diveKick = C.DiveFovKick
		end
	end)
	Movement.Knocked:Connect(function(_strength, knockedOver)
		if knockedOver then
			CameraController.addShake(C.Shake.KnockbackAmount)
		end
	end)
	Movement.HardLanded:Connect(function()
		CameraController.addShake(C.Shake.HardLandingAmount)
	end)

	-- After Roblox's camera has positioned itself this frame.
	RunService:BindToRenderStep("TumbleCamera", Enum.RenderPriority.Camera.Value + 1, step)
end

return CameraController
