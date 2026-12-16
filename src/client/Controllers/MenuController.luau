--[[
	MenuController (client)
	=======================
	The main menu and its panels.

	  * Opens when you join (after the loading screen) and with the MENU
	    button (top left) or the M key. B on a gamepad goes back / closes.
	  * PLAY puts you in the queue for the next match (Remotes.SetReady);
	    once you're in, the same button reads LEAVE QUEUE.
	  * Panels: CUSTOMIZE, SHOP, CHALLENGES, LEADERBOARDS, SETTINGS,
	    HOW TO PLAY. Settings and How to Play are complete here. The other
	    four show a short "coming soon" card until Phase 7 fills them in
	    with MenuController.setPanel(name, build).

	Adding a panel later:
		MenuController.setPanel("SHOP", function(container: Frame)
			-- build the shop inside `container`
		end)
]]

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local MatchState = require(ReplicatedStorage.Shared.MatchState)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local Settings = require(script.Parent.Parent.Settings)
local Theme = require(script.Parent.Parent.Ui.Theme)

local MenuController = {}

local player = Players.LocalPlayer
local C = Theme.Colors
local Phase = MatchState.Phase

local PANEL_ORDER = { "CUSTOMIZE", "SHOP", "CHALLENGES", "LEADERBOARDS", "FRIENDS", "SETTINGS", "HOW TO PLAY" }

local COMING_SOON: { [string]: string } = {
	CUSTOMIZE = "Pick your tumbler's colours, patterns, face, hat and victory dance. Coming soon!",
	SHOP = "Spend the coins you win on new outfits and celebrations. Coming soon!",
	CHALLENGES = "Daily and weekly goals that pay out coins and XP. Coming soon!",
	LEADERBOARDS = "See who has the most crowns and wins on this server and all time. Coming soon!",
}

local HOW_TO_PLAY = {
	{
		title = "The goal",
		body = "Up to 24 players start a match. Each round, only some get through. Keep qualifying until the final, then win the final to take the crown.",
	},
	{
		title = "Controls",
		body = "Move: WASD, left stick or thumbstick\nJump: Space, A or the jump button\nDive: E, Ctrl, X/B or the DIVE button\nCamera: right mouse drag, right stick or swipe\nMenu: M",
	},
	{
		title = "Round types",
		body = "RACE: reach the finish before the qualifying spots run out.\nSURVIVAL: stay on the stage. Fall off and you're out.\nTEAM: paint the floor in your team's colour. The team with the fewest tiles is out.\nCROWN: stand in the gold circle to fill your crown time. It keeps moving!\nTHE FINAL: only one player can win it.",
	},
	{
		title = "Tips",
		body = "Dive at the top of a jump to go further.\nDiving also gets you under low beams.\nKnocked over? Tap jump to get up faster.\nKnocked out? You can watch the rest of the match.",
	},
}

local remote: RemoteEvent
local gui: ScreenGui
local main: Frame
local dim: Frame
local playButton: TextButton
local menuButton: TextButton
local queuePill: TextLabel
local panels: { [string]: Frame } = {}
local panelBuilders: { [string]: (Frame) -> () } = {}
local openPanel: string? = nil
local isOpen = false

--------------------------------------------------------------------------
-- Queue
--------------------------------------------------------------------------

local lastSent = 0
local pendingValue: boolean? = nil

local function isReady(): boolean
	return player:GetAttribute(MatchState.Attr.Ready) == true
end

-- Ask the server to put us in (true) or take us out of (false) the
-- queue. Requests faster than the server's cooldown are delayed, not lost.
function MenuController.setReady(ready: boolean)
	local wait = Config.Match.ReadyCooldown + 0.05 - (os.clock() - lastSent)
	if wait > 0 then
		local first = pendingValue == nil
		pendingValue = ready
		if first then
			task.delay(wait, function()
				local value = pendingValue
				pendingValue = nil
				if value ~= nil then
					MenuController.setReady(value)
				end
			end)
		end
		return
	end
	lastSent = os.clock()
	remote:FireServer(ready)
end

local function inLobbyArea(): boolean
	return not MatchState.isInRound(player)
end

local function renderQueue()
	local ready = isReady()
	if playButton then
		playButton.Text = if ready then "LEAVE QUEUE" else "PLAY"
		playButton.BackgroundColor3 = if ready then C.panelLight else C.play
	end
	if queuePill then
		queuePill.Visible = inLobbyArea()
		queuePill.Text = if ready then "IN THE QUEUE" else "NOT IN QUEUE"
		queuePill.TextColor3 = if ready then C.good else C.muted
	end
	if menuButton then
		menuButton.Visible = inLobbyArea()
	end
end

--------------------------------------------------------------------------
-- Open / close
--------------------------------------------------------------------------

local function usingGamepad(): boolean
	local last = UserInputService:GetLastInputType()
	return last.Name:find("Gamepad") ~= nil
end

local function showOnly(name: string?)
	openPanel = name
	main.Visible = isOpen and name == nil
	for panelName, frame in panels do
		frame.Visible = isOpen and panelName == name
	end
	dim.Visible = isOpen
	if isOpen and usingGamepad() then
		if name == nil then
			GuiService.SelectedObject = playButton
		else
			local first = panels[name]:FindFirstChildWhichIsA("TextButton", true)
			GuiService.SelectedObject = first
		end
	end
end

function MenuController.close()
	isOpen = false
	ContextActionService:UnbindAction("TumbleMenuBack")
	GuiService.SelectedObject = nil
	showOnly(nil)
end

local function back()
	if openPanel then
		showOnly(nil)
	else
		MenuController.close()
	end
end

function MenuController.open(panel: string?)
	isOpen = true
	ContextActionService:BindAction("TumbleMenuBack", function(_, state)
		if state == Enum.UserInputState.Begin then
			back()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.ButtonB)
	showOnly(panel)
	renderQueue()
end

function MenuController.isOpen(): boolean
	return isOpen
end

--------------------------------------------------------------------------
-- Panels
--------------------------------------------------------------------------

local function makePanel(name: string): (Frame, Frame)
	local frame = Theme.panel(gui, {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(480, 460),
		BackgroundTransparency = 0.05,
		Visible = false,
		ZIndex = 2,
	})
	Theme.stroke(frame, 3)
	Theme.attachScale(frame)
	Theme.label(frame, {
		Name = "Title",
		Position = UDim2.fromOffset(20, 14),
		Size = UDim2.new(1, -40, 0, 40),
		Text = name,
		TextColor3 = C.accent,
		ZIndex = 3,
	})
	local container = Instance.new("Frame")
	container.Name = "Content"
	container.BackgroundTransparency = 1
	container.Position = UDim2.fromOffset(20, 64)
	container.Size = UDim2.new(1, -40, 1, -136)
	container.ZIndex = 3
	container.Parent = frame
	Theme.button(frame, {
		Name = "Back",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -14),
		Size = UDim2.fromOffset(160, 48),
		Text = "BACK",
		ZIndex = 3,
	}, back)
	return frame, container
end

local function buildComingSoon(text: string): (Frame) -> ()
	return function(container: Frame)
		Theme.label(container, {
			Size = UDim2.fromScale(1, 1),
			Text = text,
			TextWrapped = true,
			TextScaled = false,
			TextSize = 24,
			ZIndex = 3,
		})
	end
end

local function buildSettings(container: Frame)
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = container
	for index, def in Settings.Definitions do
		local row = Instance.new("Frame")
		row.Name = def.name
		row.LayoutOrder = index
		row.BackgroundTransparency = 1
		row.Size = UDim2.new(1, 0, 0, 48)
		row.ZIndex = 3
		row.Parent = container
		Theme.label(row, {
			Size = UDim2.new(0.6, 0, 0.7, 0),
			Position = UDim2.fromScale(0, 0.15),
			Text = def.label,
			TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = 3,
		})
		local button = Theme.button(row, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.new(0.35, 0, 1, 0),
			Text = "",
			ZIndex = 3,
		}, function()
			if def.kind == "toggle" then
				Settings.set(def.name, not Settings.get(def.name))
			else
				Settings.cycle(def.name)
			end
		end)
		local function render()
			local value = Settings.get(def.name)
			if def.kind == "toggle" then
				button.Text = if value then "ON" else "OFF"
				button.BackgroundColor3 = if value then Color3.fromRGB(60, 150, 90) else Color3.fromRGB(150, 60, 75)
			else
				button.Text = string.upper(tostring(value))
			end
		end
		Settings.Changed:Connect(function(name)
			if name == def.name then
				render()
			end
		end)
		render()
	end
end

local function buildHowToPlay(container: Frame)
	local page = 1
	local title = Theme.label(container, {
		Size = UDim2.new(1, 0, 0, 32),
		Text = "",
		TextColor3 = C.accent,
		ZIndex = 3,
	})
	local body = Theme.label(container, {
		Position = UDim2.fromOffset(0, 42),
		Size = UDim2.new(1, 0, 1, -100),
		Text = "",
		TextWrapped = true,
		TextScaled = false,
		TextSize = 22,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 3,
	})
	local counter = Theme.label(container, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1),
		Size = UDim2.new(0.4, 0, 0, 28),
		TextColor3 = C.muted,
		Text = "",
		ZIndex = 3,
	})
	local function render()
		local entry = HOW_TO_PLAY[page]
		title.Text = entry.title
		body.Text = entry.body
		counter.Text = string.format("%d / %d", page, #HOW_TO_PLAY)
	end
	local function turn(step: number)
		page = (page - 1 + step) % #HOW_TO_PLAY + 1
		render()
	end
	Theme.button(container, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.fromOffset(56, 44),
		Text = "<",
		ZIndex = 3,
	}, function()
		turn(-1)
	end)
	Theme.button(container, {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.fromScale(1, 1),
		Size = UDim2.fromOffset(56, 44),
		Text = ">",
		ZIndex = 3,
	}, function()
		turn(1)
	end)
	render()
end

-- Replace (or add) a panel's contents. Safe to call before or after init.
function MenuController.setPanel(name: string, build: (Frame) -> ())
	panelBuilders[name] = build
	local existing = panels[name]
	if existing then
		local container = existing:FindFirstChild("Content") :: Frame
		container:ClearAllChildren()
		build(container)
	end
end

--------------------------------------------------------------------------
-- Build
--------------------------------------------------------------------------

local function buildMain()
	main = Theme.panel(gui, {
		Name = "Main",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(360, 560),
		BackgroundTransparency = 0.05,
		Visible = false,
		ZIndex = 2,
	})
	Theme.stroke(main, 3)
	Theme.attachScale(main)

	local logo = Theme.label(main, {
		Name = "Logo",
		Position = UDim2.fromOffset(16, 14),
		Size = UDim2.new(1, -32, 0, 54),
		Text = "TUMBLE ROYALE",
		TextColor3 = C.accent,
		ZIndex = 3,
	})
	Theme.stroke(logo, 3)
	Theme.label(main, {
		Name = "Tagline",
		Position = UDim2.fromOffset(16, 68),
		Size = UDim2.new(1, -32, 0, 22),
		Text = "Tumble. Bounce. Be the last one standing.",
		TextColor3 = C.muted,
		ZIndex = 3,
	})
	-- Build version (Config.Release.Version), bottom right. Handy when
	-- someone reports a bug.
	Theme.label(main, {
		Name = "Version",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -10, 1, -6),
		Size = UDim2.fromOffset(120, 16),
		Text = "v" .. Config.Release.Version,
		TextColor3 = C.muted,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 3,
	})

	local list = Instance.new("Frame")
	list.Name = "Buttons"
	list.BackgroundTransparency = 1
	list.Position = UDim2.fromOffset(30, 104)
	list.Size = UDim2.new(1, -60, 1, -120)
	list.ZIndex = 3
	list.Parent = main
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Parent = list

	playButton = Theme.button(list, {
		Name = "Play",
		LayoutOrder = 0,
		Size = UDim2.new(1, 0, 0, 66),
		Text = "PLAY",
		Color = C.play,
		ZIndex = 3,
	}, function()
		if isReady() then
			MenuController.setReady(false)
		else
			MenuController.setReady(true)
			MenuController.close()
		end
	end)

	for index, name in PANEL_ORDER do
		Theme.button(list, {
			Name = name,
			LayoutOrder = index,
			Size = UDim2.new(1, 0, 0, 40), -- 7 buttons + PLAY fit the 560 tall panel
			Text = name,
			ZIndex = 3,
		}, function()
			showOnly(name)
		end)
	end

	Theme.button(main, {
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 8, 0, -8),
		Size = UDim2.fromOffset(40, 40),
		Text = "X",
		Color = C.bad,
		ZIndex = 4,
	}, MenuController.close)
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "Menu"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 10
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")

	dim = Instance.new("Frame")
	dim.Name = "Dim"
	dim.BackgroundColor3 = Color3.new(0, 0, 0)
	dim.BackgroundTransparency = 0.45
	dim.Size = UDim2.fromScale(1, 1)
	dim.Visible = false
	dim.ZIndex = 1
	dim.Parent = gui

	buildMain()

	for _, name in PANEL_ORDER do
		local frame, container = makePanel(name)
		panels[name] = frame
		local builder = panelBuilders[name]
		if not builder then
			if name == "SETTINGS" then
				builder = buildSettings
			elseif name == "HOW TO PLAY" then
				builder = buildHowToPlay
			else
				builder = buildComingSoon(COMING_SOON[name] or "Coming soon!")
			end
		end
		builder(container)
	end

	-- The always-there MENU button and queue pill (below Roblox's top bar).
	local corner = Instance.new("ScreenGui")
	corner.Name = "MenuButton"
	corner.ResetOnSpawn = false
	corner.DisplayOrder = 9
	corner.Parent = player.PlayerGui
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Position = UDim2.fromOffset(12, 12)
	holder.Size = UDim2.fromOffset(260, 44)
	holder.Parent = corner
	Theme.attachScale(holder)
	menuButton = Theme.button(holder, {
		Name = "Menu",
		Size = UDim2.fromOffset(100, 44),
		Text = "MENU",
		Color = C.panel,
	}, function()
		if isOpen then
			MenuController.close()
		else
			MenuController.open()
		end
	end)
	queuePill = Theme.label(holder, {
		Name = "Queue",
		Position = UDim2.fromOffset(110, 8),
		Size = UDim2.fromOffset(140, 28),
		Text = "",
		BackgroundTransparency = 0.25,
		BackgroundColor3 = C.panel,
	})
	Theme.corner(queuePill, 14)
end

--------------------------------------------------------------------------

function MenuController.init()
	remote = Remotes.get("SetReady") :: RemoteEvent
	build()

	ContextActionService:BindAction("TumbleMenuToggle", function(_, state)
		if state == Enum.UserInputState.Begin and inLobbyArea() then
			if isOpen then
				MenuController.close()
			else
				MenuController.open()
			end
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.M)

	player:GetAttributeChangedSignal(MatchState.Attr.Ready):Connect(renderQueue)
	player:GetAttributeChangedSignal(MatchState.Attr.Status):Connect(function()
		if MatchState.isInRound(player) and isOpen then
			MenuController.close() -- your round is starting
		end
		renderQueue()
	end)
	renderQueue()

	-- Open once the loading screen (ReplicatedFirst) has gone.
	task.spawn(function()
		local playerGui = player:WaitForChild("PlayerGui")
		local deadline = os.clock() + 20
		while playerGui:FindFirstChild("TumbleLoading") and os.clock() < deadline do
			task.wait(0.2)
		end
		local folder = MatchState.getFolder()
		local phase = folder:GetAttribute("Phase")
		if not MatchState.isInRound(player) and phase ~= Phase.Champion then
			MenuController.open()
		end
	end)
end

return MenuController
