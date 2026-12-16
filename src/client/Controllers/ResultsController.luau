--[[
	ResultsController (client)
	==========================
	The "match over" card you see back in the lobby after playing a
	match: your place, how many rounds you got through, and your crowns
	this session. KEEP PLAYING keeps you in the queue for the next match;
	TAKE A BREAK leaves the queue.

	Counts rounds on the client: every time your status turns Qualified
	during a match is one round survived. (Phase 7 moves stats like this
	to the server so they can be saved.)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local MatchState = require(ReplicatedStorage.Shared.MatchState)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local Theme = require(script.Parent.Parent.Ui.Theme)

local ResultsController = {}

local player = Players.LocalPlayer
local C = Theme.Colors
local Phase = MatchState.Phase
local Status = MatchState.Status
local Attr = MatchState.Attr

local card: Frame
local ui: { [string]: TextLabel } = {}
local inMatch = false
local roundsSurvived = 0
local rewards: { [string]: any }? = nil

local function hide()
	card.Visible = false
end

local function show()
	local place = player:GetAttribute(Attr.MatchPlace) or 0
	local size = player:GetAttribute(Attr.MatchSize) or 0
	if place == 1 then
		ui.place.Text = "CHAMPION!"
		ui.place.TextColor3 = C.accent
	elseif place > 0 then
		ui.place.Text = string.format("%s of %d", MatchRules.ordinal(place), size)
		ui.place.TextColor3 = C.text
	else
		ui.place.Text = "Match over"
		ui.place.TextColor3 = C.text
	end
	ui.rounds.Text = string.format(
		"Rounds survived: %d     Crowns this session: %d",
		roundsSurvived,
		player:GetAttribute(Attr.Crowns) or 0
	)
	if rewards then
		local text = string.format("+%d XP    +%d coins", rewards.xp or 0, rewards.coins or 0)
		if (rewards.levelAfter or 0) > (rewards.levelBefore or 0) then
			text ..= string.format("    LEVEL UP! Level %d", rewards.levelAfter)
		end
		ui.rewards.Text = text
	else
		ui.rewards.Text = ""
	end
	rewards = nil
	card.Visible = true
end

local function build(onKeep: () -> (), onBreak: () -> ())
	local gui = Instance.new("ScreenGui")
	gui.Name = "Results"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 8
	gui.Parent = player:WaitForChild("PlayerGui")

	card = Theme.panel(gui, {
		Name = "Card",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromOffset(440, 280),
		BackgroundTransparency = 0.05,
		Visible = false,
	})
	Theme.stroke(card, 3)
	Theme.attachScale(card)
	Theme.label(card, {
		Position = UDim2.fromOffset(20, 14),
		Size = UDim2.new(1, -40, 0, 30),
		Text = "MATCH RESULTS",
		TextColor3 = C.muted,
	})
	ui.place = Theme.label(card, {
		Position = UDim2.fromOffset(20, 50),
		Size = UDim2.new(1, -40, 0, 64),
		Text = "",
	})
	ui.rounds = Theme.label(card, {
		Position = UDim2.fromOffset(20, 120),
		Size = UDim2.new(1, -40, 0, 26),
		Text = "",
		TextColor3 = C.muted,
	})
	ui.rewards = Theme.label(card, {
		Position = UDim2.fromOffset(20, 150),
		Size = UDim2.new(1, -40, 0, 28),
		Text = "",
		TextColor3 = C.good,
	})
	Theme.button(card, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 20, 1, -18),
		Size = UDim2.new(0.5, -30, 0, 56),
		Text = "KEEP PLAYING",
		Color = C.play,
	}, function()
		onKeep()
		hide()
	end)
	Theme.button(card, {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -20, 1, -18),
		Size = UDim2.new(0.5, -30, 0, 56),
		Text = "TAKE A BREAK",
	}, function()
		onBreak()
		hide()
	end)
end

-- `setReady` comes from MenuController so both screens share one queue.
function ResultsController.init(setReady: (boolean) -> ())
	build(function()
		setReady(true)
	end, function()
		setReady(false)
	end)
	local folder = MatchState.getFolder()
	local rewardsRemote = Remotes.get("MatchRewards") :: RemoteEvent
	rewardsRemote.OnClientEvent:Connect(function(data)
		if type(data) == "table" then
			rewards = data
		end
	end)

	player:GetAttributeChangedSignal(Attr.MatchSize):Connect(function()
		if (player:GetAttribute(Attr.MatchSize) or 0) > 0 then
			inMatch = true
			roundsSurvived = 0
			hide()
		end
	end)
	player:GetAttributeChangedSignal(Attr.Status):Connect(function()
		local status = MatchState.getStatus(player)
		if inMatch and status == Status.Qualified then
			roundsSurvived += 1
		elseif status == Status.Contestant then
			hide()
		end
	end)
	folder:GetAttributeChangedSignal("Phase"):Connect(function()
		local phase = folder:GetAttribute("Phase")
		if inMatch and (phase == Phase.Lobby or phase == Phase.Intermission) then
			inMatch = false
			show()
		end
	end)
end

return ResultsController
