--[[
	LoadingScreen (ReplicatedFirst)
	===============================
	Runs before anything else on the client. Replaces Roblox's default
	loading screen with a Tumble Royale one: the logo, three bouncing
	jelly blobs and a rotating tip. It fades out once the game has loaded
	and your character exists (or after 15 seconds, whichever is first).

	Its ScreenGui is called "TumbleLoading"; the menu waits for it to go
	before opening.

	This script can't require Shared modules (they may not have arrived
	yet), so its colours are written out here. Keep them in step with
	src/client/Ui/Theme.luau.
]]

local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer

local FONT = Enum.Font.FredokaOne
local BG = Color3.fromRGB(38, 24, 82)
local ACCENT = Color3.fromRGB(255, 215, 90)
local MUTED = Color3.fromRGB(200, 190, 240)
local BLOB_COLORS = {
	Color3.fromRGB(255, 120, 200),
	Color3.fromRGB(120, 220, 255),
	Color3.fromRGB(150, 255, 140),
}
local TIPS = {
	"Dive at the top of a jump to go further.",
	"Knocked over? Tap jump to get up faster.",
	"Diving gets you under low beams.",
	"Some doors are fake. Pick a different one!",
	"Bounce pads launch you higher if you're moving fast.",
}
local MIN_TIME = 1.5
local MAX_TIME = 15

ReplicatedFirst:RemoveDefaultLoadingScreen()

local gui = Instance.new("ScreenGui")
gui.Name = "TumbleLoading"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 100

local background = Instance.new("Frame")
background.BackgroundColor3 = BG
background.BorderSizePixel = 0
background.Size = UDim2.fromScale(1, 1)
background.Parent = gui

local gradient = Instance.new("UIGradient")
gradient.Color = ColorSequence.new(BG, Color3.fromRGB(90, 50, 160))
gradient.Rotation = 90
gradient.Parent = background

local function label(text: string, y: number, height: number, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = FONT
	l.Text = text
	l.TextColor3 = color
	l.TextScaled = true
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Position = UDim2.fromScale(0.5, y)
	l.Size = UDim2.new(0.8, 0, height, 0)
	l.Parent = background
	return l
end

local logo = label("TUMBLE ROYALE", 0.32, 0.12, ACCENT)
local logoStroke = Instance.new("UIStroke")
logoStroke.Thickness = 4
logoStroke.Color = Color3.fromRGB(30, 16, 70)
logoStroke.Parent = logo
local tip = label(TIPS[math.random(1, #TIPS)], 0.78, 0.045, MUTED)
label("Loading...", 0.68, 0.04, Color3.new(1, 1, 1))

-- Three jelly blobs that hop in turn.
local blobs = {}
for i, color in BLOB_COLORS do
	local blob = Instance.new("Frame")
	blob.AnchorPoint = Vector2.new(0.5, 1)
	blob.BackgroundColor3 = color
	blob.BorderSizePixel = 0
	blob.Position = UDim2.new(0.5, (i - 2) * 70, 0.58, 0)
	blob.Size = UDim2.fromOffset(46, 54)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = blob
	blob.Parent = background
	blobs[i] = blob
end

gui.Parent = player:WaitForChild("PlayerGui")

local started = os.clock()
local running = true

task.spawn(function()
	local index = 1
	while running do
		local blob = blobs[index]
		local base = blob.Position
		local up = TweenService:Create(
			blob,
			TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Position = base - UDim2.fromOffset(0, 34), Size = UDim2.fromOffset(40, 60) }
		)
		up:Play()
		up.Completed:Wait()
		local down = TweenService:Create(
			blob,
			TweenInfo.new(0.2, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out),
			{ Position = base, Size = UDim2.fromOffset(46, 54) }
		)
		down:Play()
		down.Completed:Wait()
		index = index % #blobs + 1
	end
end)

task.spawn(function()
	while running do
		task.wait(3)
		tip.Text = TIPS[math.random(1, #TIPS)]
	end
end)

if not game:IsLoaded() then
	game.Loaded:Wait()
end
while not player.Character and os.clock() - started < MAX_TIME do
	task.wait(0.1)
end
local remaining = MIN_TIME - (os.clock() - started)
if remaining > 0 then
	task.wait(remaining)
end

-- Fade out, then remove.
running = false
local fade = TweenInfo.new(0.5)
TweenService:Create(background, fade, { BackgroundTransparency = 1 }):Play()
for _, child in background:GetDescendants() do
	if child:IsA("TextLabel") then
		TweenService:Create(child, fade, { TextTransparency = 1 }):Play()
	elseif child:IsA("Frame") then
		TweenService:Create(child, fade, { BackgroundTransparency = 1 }):Play()
	elseif child:IsA("UIStroke") then
		TweenService:Create(child, fade, { Transparency = 1 }):Play()
	end
end
task.wait(0.55)
gui:Destroy()
