--[[
	Theme (client UI)
	=================
	Shared look for Tumble Royale screens: font, colours and small builders
	(rounded panels, labels, chunky buttons). New UI should use this so
	every screen matches.

	Theme.attachScale(frame) makes a frame grow and shrink with the
	screen (phones get smaller UI, big monitors a little bigger) and with
	the player's "Screen text size" setting.
]]

local TweenService = game:GetService("TweenService")

local Settings = require(script.Parent.Parent.Settings)

local Theme = {}

Theme.Font = Enum.Font.FredokaOne

Theme.Colors = {
	panel = Color3.fromRGB(38, 24, 82),
	panelLight = Color3.fromRGB(70, 48, 140),
	text = Color3.fromRGB(255, 255, 255),
	muted = Color3.fromRGB(200, 190, 240),
	accent = Color3.fromRGB(255, 215, 90),
	good = Color3.fromRGB(120, 255, 150),
	bad = Color3.fromRGB(255, 95, 110),
	stroke = Color3.fromRGB(30, 16, 70),
	play = Color3.fromRGB(255, 120, 200),
}

function Theme.corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

function Theme.stroke(parent: Instance, thickness: number, color: Color3?)
	local s = Instance.new("UIStroke")
	s.Color = color or Theme.Colors.stroke
	s.Thickness = thickness
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s.Parent = parent
end

function Theme.panel(parent: Instance, props: { [string]: any }): Frame
	local f = Instance.new("Frame")
	f.BackgroundColor3 = Theme.Colors.panel
	f.BackgroundTransparency = 0.15
	f.BorderSizePixel = 0
	for k, v in props do
		if k ~= "Radius" then
			(f :: any)[k] = v
		end
	end
	Theme.corner(f, props.Radius or 16)
	f.Parent = parent
	return f
end

function Theme.label(parent: Instance, props: { [string]: any }): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = Theme.Font
	l.TextColor3 = Theme.Colors.text
	l.TextScaled = true
	for k, v in props do
		(l :: any)[k] = v
	end
	l.Parent = parent
	return l
end

-- A chunky rounded button with a press "squish". `onClick` runs on
-- Activated (mouse, touch and gamepad select all fire it).
function Theme.button(parent: Instance, props: { [string]: any }, onClick: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.AutoButtonColor = false
	b.BackgroundColor3 = props.Color or Theme.Colors.panelLight
	b.Font = Theme.Font
	b.TextColor3 = Theme.Colors.text
	b.TextScaled = true
	b.BorderSizePixel = 0
	for k, v in props do
		if k ~= "Color" then
			(b :: any)[k] = v
		end
	end
	Theme.corner(b, 12)
	Theme.stroke(b, 2)
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0.15, 0)
	padding.PaddingBottom = UDim.new(0.15, 0)
	padding.PaddingLeft = UDim.new(0, 8)
	padding.PaddingRight = UDim.new(0, 8)
	padding.Parent = b
	local scale = Instance.new("UIScale")
	scale.Parent = b
	b.Activated:Connect(function()
		scale.Scale = 0.9
		TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		onClick()
	end)
	b.Parent = parent
	return b
end

-- Screen-size scaling ----------------------------------------------------
local SIZE_FACTOR = { Small = 0.85, Normal = 1, Large = 1.15 }
local scaled: { UIScale } = {}

local function currentScale(): number
	local camera = workspace.CurrentCamera
	local height = if camera then camera.ViewportSize.Y else 720
	-- Designed at 800 px tall; never tinier than 0.6 or bigger than 1.25.
	local base = math.clamp(height / 800, 0.6, 1.25)
	return base * (SIZE_FACTOR[Settings.get("UiSize")] or 1)
end

local function refreshScales()
	local value = currentScale()
	for i = #scaled, 1, -1 do
		local s = scaled[i]
		if s.Parent then
			s.Scale = value
		else
			table.remove(scaled, i)
		end
	end
end

-- Adds a UIScale that follows screen size and the UiSize setting.
-- Don't use on a frame that already has its own UIScale.
function Theme.attachScale(frame: GuiObject): UIScale
	local s = Instance.new("UIScale")
	s.Scale = currentScale()
	s.Parent = frame
	table.insert(scaled, s)
	return s
end

local watching = false
local function watchViewport()
	if watching then
		return
	end
	watching = true
	local connection: RBXScriptConnection? = nil
	local function hook()
		if connection then
			connection:Disconnect()
		end
		local camera = workspace.CurrentCamera
		if camera then
			connection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(refreshScales)
		end
		refreshScales()
	end
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(hook)
	hook()
	Settings.Changed:Connect(function(name)
		if name == "UiSize" then
			refreshScales()
		end
	end)
end
watchViewport()

return Theme
