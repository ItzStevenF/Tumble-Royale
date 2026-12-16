--[[
	DebugHud (client)
	=================
	Small overlay for playtesting movement: state, speed, grounded, the part
	under you and FPS, plus the server's FPS and awake parts (published by
	Services/PerfService). Shown by default in Studio. In a live game F3
	does nothing unless Config.Release.DebugHudInLive is true.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local MatchState = require(ReplicatedStorage.Shared.MatchState)

local DebugHud = {}

local label: TextLabel
local Movement

local function build()
	local gui = Instance.new("ScreenGui")
	gui.Name = "TumbleDebugHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.DisplayOrder = 100
	gui.Enabled = RunService:IsStudio()
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	label = Instance.new("TextLabel")
	label.Size = UDim2.fromOffset(280, 130)
	label.Position = UDim2.fromOffset(10, 10)
	label.BackgroundColor3 = Color3.fromRGB(20, 16, 40)
	label.BackgroundTransparency = 0.35
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Font = Enum.Font.Code
	label.TextSize = 14
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Top
	label.Text = ""
	label.Parent = gui
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 8)
	padding.PaddingTop = UDim.new(0, 6)
	padding.Parent = label
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = label
	return gui
end

function DebugHud.init(movementController, inputController)
	Movement = movementController
	local gui = build()
	inputController.ToggleDebug:Connect(function()
		if RunService:IsStudio() or Config.Release.DebugHudInLive then
			gui.Enabled = not gui.Enabled
		end
	end)
	local function serverStat(name: string): string
		-- Don't wait for the folder here: init must not yield.
		local folder = ReplicatedStorage:FindFirstChild(MatchState.FOLDER_NAME)
		local value = folder and folder:GetAttribute(name)
		return if value ~= nil then tostring(value) else "-"
	end

	local frames, elapsed, fps = 0, 0, 0
	RunService.Heartbeat:Connect(function(dt)
		frames += 1
		elapsed += dt
		if elapsed >= 0.5 then
			fps = frames / elapsed
			frames, elapsed = 0, 0
		end
		if not gui.Enabled then
			return
		end
		local r = Movement.getRig()
		if not r then
			label.Text = "No character"
			return
		end
		local v = r.root.AssemblyLinearVelocity
		local ground = r.groundPart
		label.Text = string.format(
			"State: %s\nSpeed: %.1f  (vy %.1f)\nWalkSpeed: %.1f\nGrounded: %s\nGround: %s\nFPS: %d\nServer FPS: %s  awake parts: %s",
			r.machine.state,
			Vector3.new(v.X, 0, v.Z).Magnitude,
			v.Y,
			r.humanoid.WalkSpeed,
			tostring(r.grounded),
			if ground then ground.Name else "-",
			fps,
			serverStat("ServerFps"),
			serverStat("ServerAwakeParts")
		)
	end)
end

return DebugHud
