--[[
	MatchHud
	========
	The Phase 2 match interface, built in code:
	  * top banner: what is happening + timer (lobby wait, round name, ...)
	  * qualified counter during rounds ("QUALIFIED 3 / 8")
	  * big centre text: round intro, 3-2-1-GO, QUALIFIED / ELIMINATED,
	    champion
	  * small feed (top right): "Alex qualified (2nd)"
	  * hint line at the bottom when you are waiting or out

	It only READS state: ReplicatedStorage.MatchState attributes, the
	player's own MatchStatus / FinishPlace attributes and the MatchEvent
	remote. Phase 6 replaces the look; the data flow can stay the same.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local CrownLogic = require(ReplicatedStorage.Shared.CrownLogic)
local CollectLogic = require(ReplicatedStorage.Shared.CollectLogic)
local PadLogic = require(ReplicatedStorage.Shared.PadLogic)
local FreezeLogic = require(ReplicatedStorage.Shared.FreezeLogic)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local MatchState = require(ReplicatedStorage.Shared.MatchState)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local Settings = require(script.Parent.Parent.Settings)
local Theme = require(script.Parent.Parent.Ui.Theme)

local MatchHud = {}

local player = Players.LocalPlayer
local Phase = MatchState.Phase
local Status = MatchState.Status

local FONT = Enum.Font.FredokaOne
local COLORS = {
	panel = Color3.fromRGB(38, 24, 82),
	text = Color3.fromRGB(255, 255, 255),
	accent = Color3.fromRGB(255, 215, 90),
	good = Color3.fromRGB(120, 255, 150),
	bad = Color3.fromRGB(255, 95, 110),
	stroke = Color3.fromRGB(30, 16, 70),
}

local folder: Folder
local ui: { [string]: any } = {}
local lastCountdownShown = -1
local lastPhase = ""

--------------------------------------------------------------------------
-- Building blocks
--------------------------------------------------------------------------
local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function label(parent: Instance, props: { [string]: any }): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = FONT
	l.TextColor3 = COLORS.text
	l.TextScaled = true
	for k, v in props do
		(l :: any)[k] = v
	end
	l.Parent = parent
	return l
end

local function stroke(parent: Instance, thickness: number)
	local s = Instance.new("UIStroke")
	s.Color = COLORS.stroke
	s.Thickness = thickness
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s.Parent = parent
end

local function build()
	local gui = Instance.new("ScreenGui")
	gui.Name = "MatchHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")

	-- Top banner ------------------------------------------------------------
	local top = Instance.new("Frame")
	top.Name = "TopBanner"
	top.AnchorPoint = Vector2.new(0.5, 0)
	top.Position = UDim2.new(0.5, 0, 0, 8)
	top.Size = UDim2.new(0.6, 0, 0, 48)
	top.BackgroundColor3 = COLORS.panel
	top.BackgroundTransparency = 0.15
	top.Parent = gui
	Theme.attachScale(top)
	corner(top, 16)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(560, 48)
	limit.Parent = top
	ui.title = label(top, {
		Name = "Title",
		Position = UDim2.new(0, 16, 0.15, 0),
		Size = UDim2.new(1, -110, 0.7, 0),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
	})
	ui.timer = label(top, {
		Name = "Timer",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0.12, 0),
		Size = UDim2.new(0, 84, 0.76, 0),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = COLORS.accent,
		Text = "",
	})

	-- Qualified counter chip under the banner -----------------------------------
	local chip = Instance.new("Frame")
	chip.Name = "Counter"
	chip.AnchorPoint = Vector2.new(0.5, 0)
	chip.Position = UDim2.new(0.5, 0, 0, 62)
	chip.Size = UDim2.new(0, 220, 0, 34)
	chip.BackgroundColor3 = COLORS.panel
	chip.BackgroundTransparency = 0.25
	chip.Visible = false
	chip.Parent = gui
	Theme.attachScale(chip)
	corner(chip, 12)
	ui.chip = chip
	ui.counter = label(chip, {
		Position = UDim2.new(0, 10, 0.12, 0),
		Size = UDim2.new(1, -20, 0.76, 0),
		Text = "",
	})

	-- Big centre text --------------------------------------------------------
	local center = Instance.new("Frame")
	center.Name = "Center"
	center.AnchorPoint = Vector2.new(0.5, 0.5)
	center.Position = UDim2.fromScale(0.5, 0.38)
	center.Size = UDim2.fromScale(0.8, 0.3)
	center.BackgroundTransparency = 1
	center.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = center
	ui.centerScale = scale
	ui.big = label(center, {
		Name = "Big",
		Size = UDim2.fromScale(1, 0.62),
		Text = "",
	})
	stroke(ui.big, 4)
	ui.sub = label(center, {
		Name = "Sub",
		Position = UDim2.fromScale(0.1, 0.64),
		Size = UDim2.fromScale(0.8, 0.26),
		Text = "",
	})
	stroke(ui.sub, 2.5)

	-- Feed (top right) ---------------------------------------------------------
	local feed = Instance.new("Frame")
	feed.Name = "Feed"
	feed.AnchorPoint = Vector2.new(1, 0)
	feed.Position = UDim2.new(1, -12, 0, 110)
	feed.Size = UDim2.new(0.28, 0, 0, 170)
	feed.BackgroundTransparency = 1
	feed.Parent = gui
	Theme.attachScale(feed)
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 4)
	list.HorizontalAlignment = Enum.HorizontalAlignment.Right
	list.Parent = feed
	ui.feed = feed

	-- Hint (bottom) ------------------------------------------------------------
	ui.hint = label(gui, {
		Name = "Hint",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -110),
		Size = UDim2.new(0.7, 0, 0, 30),
		Text = "",
	})
	stroke(ui.hint, 2)
end

--------------------------------------------------------------------------
-- Effects
--------------------------------------------------------------------------
local bigToken = 0

-- Show big centre text for `duration` seconds (nil = until replaced).
local function showBig(text: string, sub: string?, color: Color3?, duration: number?)
	bigToken += 1
	local token = bigToken
	ui.big.Text = text
	ui.big.TextColor3 = color or COLORS.text
	ui.sub.Text = sub or ""
	ui.centerScale.Scale = 0.6
	TweenService:Create(ui.centerScale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = 1,
	}):Play()
	if duration then
		task.delay(duration, function()
			if bigToken == token then
				ui.big.Text = ""
				ui.sub.Text = ""
			end
		end)
	end
end

local function clearBig()
	bigToken += 1
	ui.big.Text = ""
	ui.sub.Text = ""
end

local feedOrder = 0
local function addFeed(text: string, color: Color3?)
	feedOrder += 1
	local row = Instance.new("Frame")
	row.LayoutOrder = -feedOrder -- newest on top
	row.Size = UDim2.new(1, 0, 0, 28)
	row.BackgroundColor3 = COLORS.panel
	row.BackgroundTransparency = 0.3
	row.Parent = ui.feed
	corner(row, 10)
	local l = label(row, {
		Position = UDim2.new(0, 10, 0.1, 0),
		Size = UDim2.new(1, -20, 0.8, 0),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = color or COLORS.text,
		Text = text,
	})
	-- Keep at most 5 rows.
	local rows = {}
	for _, child in ui.feed:GetChildren() do
		if child:IsA("Frame") then
			table.insert(rows, child)
		end
	end
	table.sort(rows, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	for i = 6, #rows do
		rows[i]:Destroy()
	end
	task.delay(5, function()
		if row.Parent then
			local info = TweenInfo.new(0.4)
			TweenService:Create(row, info, { BackgroundTransparency = 1 }):Play()
			TweenService:Create(l, info, { TextTransparency = 1 }):Play()
			task.wait(0.45)
			row:Destroy()
		end
	end)
end

--------------------------------------------------------------------------
-- Rendering from state
--------------------------------------------------------------------------
local function attr(name: string): any
	return folder:GetAttribute(name)
end

local function formatTime(seconds: number): string
	seconds = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

local function remaining(): number?
	local endsAt = attr("PhaseEndsAt") or 0
	if endsAt <= 0 then
		return nil
	end
	return endsAt - workspace:GetServerTimeNow()
end

local function roundTitle(): string
	local round, total = attr("Round") or 0, attr("TotalRounds") or 0
	local map = attr("MapName") or ""
	if attr("IsFinal") then
		return "FINAL  ·  " .. string.upper(map)
	end
	return string.format("ROUND %d/%d  ·  %s", round, total, string.upper(map))
end

local function renderBanner()
	local phase = attr("Phase") or Phase.Lobby
	local message = attr("Message") or ""
	if phase == Phase.Lobby or phase == Phase.Champion then
		ui.title.Text = message
	elseif phase == Phase.Intermission then
		ui.title.Text = "Match starting"
	else
		ui.title.Text = roundTitle()
	end
	local showCounter = phase == Phase.Playing or phase == Phase.Results
	ui.chip.Visible = showCounter
	if showCounter then
		local custom = attr("CounterText")
		ui.counter.Text = if type(custom) == "string" and custom ~= ""
			then custom
			else string.format("QUALIFIED %d / %d", attr("QualifiedCount") or 0, attr("QualifyTarget") or 0)
	end
end

local function renderHint()
	ui.hint.Visible = Settings.get("KeyHints") ~= false
	local status = MatchState.getStatus(player)
	local phase = attr("Phase") or Phase.Lobby
	if status == Status.Waiting then
		ui.hint.Text = "A match is in progress. You'll play in the next one!"
	elseif status == Status.Eliminated and phase ~= Phase.Lobby and phase ~= Phase.Intermission then
		ui.hint.Text = "You're out this time. Next match soon!"
	elseif phase == Phase.Playing and type(player:GetAttribute("Team")) == "string" then
		-- Team mode (Phase 9) sets "Team" on each contestant.
		ui.hint.Text = if player:GetAttribute("TeamObjective") == "collect"
			then "You're on team " .. player:GetAttribute("Team") .. "! Grab the glowing pick-ups for your team."
			else "You're on team " .. player:GetAttribute("Team") .. "! Run over tiles to paint them your colour."
	elseif status == Status.Qualified and phase == Phase.Playing then
		ui.hint.Text = "Qualified! Wait for the others to finish."
	elseif phase == Phase.Playing and type(player:GetAttribute("Collected")) == "number" then
		-- Collection mode sets "Collected" and "CollectGoal" on each contestant.
		ui.hint.Text = CollectLogic.hintText(player:GetAttribute("Collected"), player:GetAttribute("CollectGoal") or 8)
	elseif phase == Phase.Playing and type(player:GetAttribute("FreezeRole")) == "string" then
		-- Freeze Tag mode sets "FreezeRole" (and "ThawProgress" while frozen).
		ui.hint.Text = FreezeLogic.hintText(player:GetAttribute("FreezeRole"), player:GetAttribute("ThawProgress"))
	elseif phase == Phase.Playing and type(player:GetAttribute("PadState")) == "string" then
		-- Pad Grab mode sets "PadState" and "HasPad" on each contestant.
		ui.hint.Text = PadLogic.hintText(player:GetAttribute("PadState"), player:GetAttribute("HasPad") == true)
	elseif phase == Phase.Playing and type(player:GetAttribute("HasBomb")) == "boolean" then
		-- Hot Bomb mode sets "HasBomb" on each contestant.
		ui.hint.Text = if player:GetAttribute("HasBomb")
			then "You have a BOMB! Touch someone without one to pass it on before time runs out."
			else "Keep away from anyone with a bomb over their head!"
	elseif phase == Phase.Playing and type(player:GetAttribute("CrownTime")) == "number" then
		-- Crown mode sets "CrownTime" and "CrownGoal" on each contestant.
		ui.hint.Text = CrownLogic.hintText(player:GetAttribute("CrownTime"), player:GetAttribute("CrownGoal") or 15)
	elseif phase == Phase.Lobby or phase == Phase.Intermission then
		if player:GetAttribute(MatchState.Attr.Ready) == true then
			ui.hint.Text = "You're in! Try the bounce pads or the practice course while you wait."
		else
			ui.hint.Text = "Press PLAY in the menu (or M) to join the next match."
		end
	else
		ui.hint.Text = ""
	end
end

local function onPhaseChanged()
	local phase = attr("Phase") or Phase.Lobby
	if phase == lastPhase then
		return
	end
	local previous = lastPhase
	lastPhase = phase
	lastCountdownShown = -1
	if phase == Phase.Intro then
		showBig(string.upper(attr("MapName") or ""), attr("Objective") or "", COLORS.accent)
	elseif phase == Phase.Countdown then
		clearBig()
	elseif phase == Phase.Playing then
		if previous == Phase.Countdown then
			showBig("GO!", nil, COLORS.good, 0.9)
		end
	elseif phase == Phase.Results then
		local status = MatchState.getStatus(player)
		if status ~= Status.Eliminated and status ~= Status.Qualified then
			showBig("ROUND OVER", attr("Message") or "", COLORS.text, 4)
		else
			-- Personal QUALIFIED / ELIMINATED is already on screen; add the summary.
			ui.sub.Text = attr("Message") or ""
		end
	elseif phase == Phase.Champion then
		local name = attr("ChampionName") or ""
		if MatchState.getStatus(player) == Status.Champion then
			showBig("YOU WIN!", "Champion of Tumble Royale", COLORS.accent, 7)
		elseif name ~= "" then
			local place = player:GetAttribute(MatchState.Attr.MatchPlace) or 0
			local sub = if place > 1 and MatchState.getStatus(player) ~= Status.Lobby
				then string.format("You placed %s. Back to the lobby...", MatchRules.ordinal(place))
				else "Back to the lobby..."
			showBig(string.upper(name) .. " WINS!", sub, COLORS.accent, 7)
		else
			showBig("NO WINNER", "Back to the lobby...", COLORS.text, 6)
		end
	elseif phase == Phase.Lobby or phase == Phase.Intermission then
		if previous ~= Phase.Intermission and previous ~= Phase.Lobby then
			clearBig()
		end
	end
end

local function onStatusChanged()
	local status = MatchState.getStatus(player)
	if status == Status.Qualified then
		local place = player:GetAttribute(MatchState.Attr.FinishPlace) or 0
		local sub = if place > 0 then MatchRules.ordinal(place) .. " place" else nil
		showBig("QUALIFIED!", sub, COLORS.good, 3)
	elseif status == Status.Eliminated then
		-- MatchPlace is set by the server just before the status changes.
		local place = player:GetAttribute(MatchState.Attr.MatchPlace) or 0
		local size = player:GetAttribute(MatchState.Attr.MatchSize) or 0
		local sub = "Better luck next time!"
		if place > 0 and size > 0 then
			sub = string.format("You placed %s of %d", MatchRules.ordinal(place), size)
		end
		showBig("ELIMINATED", sub, COLORS.bad, 3.5)
	end
	renderHint()
end

local function tick()
	local phase = attr("Phase") or Phase.Lobby
	local left = remaining()
	if phase == Phase.Countdown and left then
		local n = math.ceil(left)
		if n >= 1 and n ~= lastCountdownShown then
			lastCountdownShown = n
			showBig(tostring(n), nil, COLORS.accent)
		end
		ui.timer.Text = ""
	elseif phase == Phase.Intermission and left then
		ui.timer.Text = tostring(math.max(0, math.ceil(left)))
	elseif (phase == Phase.Playing or phase == Phase.Results) and left then
		ui.timer.Text = formatTime(left)
	else
		ui.timer.Text = ""
	end
end

--------------------------------------------------------------------------

function MatchHud.init()
	folder = MatchState.getFolder()
	build()

	folder.AttributeChanged:Connect(function(name)
		if name == "Phase" then
			onPhaseChanged()
			renderHint()
		end
		renderBanner()
	end)
	player:GetAttributeChangedSignal(MatchState.Attr.Status):Connect(onStatusChanged)
	player:GetAttributeChangedSignal(MatchState.Attr.Ready):Connect(renderHint)
	player:GetAttributeChangedSignal("Team"):Connect(renderHint)
	player:GetAttributeChangedSignal("CrownTime"):Connect(renderHint)
	player:GetAttributeChangedSignal("HasBomb"):Connect(renderHint)
	player:GetAttributeChangedSignal("Collected"):Connect(renderHint)
	player:GetAttributeChangedSignal("PadState"):Connect(renderHint)
	player:GetAttributeChangedSignal("HasPad"):Connect(renderHint)
	player:GetAttributeChangedSignal("FreezeRole"):Connect(renderHint)
	player:GetAttributeChangedSignal("ThawProgress"):Connect(renderHint)
	Settings.Changed:Connect(function(name)
		if name == "KeyHints" then
			renderHint()
		end
	end)

	local matchEvent = Remotes.get("MatchEvent") :: RemoteEvent
	matchEvent.OnClientEvent:Connect(function(kind: string, data: { [string]: any })
		if type(data) ~= "table" then
			return
		end
		if kind == "Qualified" then
			local place = tonumber(data.place) or 0
			addFeed(string.format("%s qualified (%s)", tostring(data.name), MatchRules.ordinal(place)), COLORS.good)
		elseif kind == "Eliminated" then
			local place = tonumber(data.place) or 0
			local suffix = if place > 0 then string.format(" (%s)", MatchRules.ordinal(place)) else ""
			addFeed(tostring(data.name) .. " was eliminated" .. suffix, COLORS.bad)
		elseif kind == "Champion" then
			addFeed(tostring(data.name) .. " is the champion!", COLORS.accent)
		elseif kind == "ExtraFinal" then
			addFeed(string.format("%s players survived the final: play it again!", tostring(data.count)), COLORS.accent)
		end
	end)

	-- Show the right thing for a player who joins mid-match.
	lastPhase = ""
	onPhaseChanged()
	renderBanner()
	renderHint()

	task.spawn(function()
		while true do
			tick()
			task.wait(0.1)
		end
	end)
end

return MatchHud
