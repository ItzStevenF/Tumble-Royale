--[[
	ProfileHud (client)
	===================
	Top-right badge while you're in the lobby: level with an XP bar,
	coins and crowns. Hidden during your rounds to keep the screen clear.
	Shows "Progress not saved" when the server couldn't load your data
	(e.g. Studio without API access).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local MatchState = require(ReplicatedStorage.Shared.MatchState)

local Theme = require(script.Parent.Parent.Ui.Theme)

local ProfileHud = {}

local player = Players.LocalPlayer
local C = Theme.Colors

function ProfileHud.init(ProfileController)
	local gui = Instance.new("ScreenGui")
	gui.Name = "ProfileHud"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 4
	gui.Parent = player:WaitForChild("PlayerGui")

	local badge = Theme.panel(gui, {
		Name = "Badge",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 12),
		Size = UDim2.fromOffset(230, 74),
		Visible = false,
	})
	Theme.attachScale(badge)
	local level = Theme.label(badge, {
		Position = UDim2.fromOffset(10, 6),
		Size = UDim2.fromOffset(90, 26),
		Text = "LV 1",
		TextColor3 = C.accent,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	local coins = Theme.label(badge, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 8),
		Size = UDim2.fromOffset(120, 22),
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local bar = Instance.new("Frame")
	bar.Position = UDim2.fromOffset(10, 38)
	bar.Size = UDim2.new(1, -20, 0, 10)
	bar.BackgroundColor3 = C.stroke
	bar.Parent = badge
	Theme.corner(bar, 5)
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = C.good
	fill.Size = UDim2.fromScale(0, 1)
	fill.Parent = bar
	Theme.corner(fill, 5)
	local note = Theme.label(badge, {
		Position = UDim2.fromOffset(10, 52),
		Size = UDim2.new(1, -20, 0, 16),
		Text = "",
		TextColor3 = C.muted,
	})

	local function render()
		local profile = ProfileController.get()
		badge.Visible = profile ~= nil and not MatchState.isInRound(player)
		if not profile then
			return
		end
		level.Text = string.format("LV %d", profile.level)
		coins.Text = string.format("%d coins  |  %d crowns", profile.coins, profile.crowns)
		local fraction = if profile.levelNeeded > 0 then profile.levelInto / profile.levelNeeded else 1
		TweenService:Create(fill, TweenInfo.new(0.4), { Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1) }):Play()
		note.Text = if profile.saved
			then string.format("%d / %d XP", profile.levelInto, profile.levelNeeded)
			else "Progress not saved this session"
		note.TextColor3 = if profile.saved then C.muted else C.bad
	end

	ProfileController.Changed:Connect(render)
	player:GetAttributeChangedSignal(MatchState.Attr.Status):Connect(render)
	render()
end

return ProfileHud
