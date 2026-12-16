--[[
	SpectateController (client)
	===========================
	Lets players who are not in the current round watch those who are.

	  * Knocked out? After a few seconds the camera switches to a player
	    still in the round. Players waiting for the next match get a
	    WATCH button instead.
	  * Switch players: the arrow buttons, Q / E, or L1 / R1 on a gamepad.
	    STOP (or B on a gamepad) returns the camera to your own character.
	  * When the match ends, everyone's camera shows the champion on the
	    podium for a few seconds (the "victory cam").

	The camera follows the target with Roblox's own camera (CameraSubject),
	so orbiting and zoom still work. The server is told who you watch so
	the arena streams in around them (Services/SpectateService).
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BotDirectory = require(ReplicatedStorage.Shared.BotDirectory)
local Config = require(ReplicatedStorage.Shared.Config)
local MatchState = require(ReplicatedStorage.Shared.MatchState)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local Settings = require(script.Parent.Parent.Settings)
local Theme = require(script.Parent.Parent.Ui.Theme)

local SpectateController = {}

local player = Players.LocalPlayer
local Phase = MatchState.Phase
local Status = MatchState.Status

local AUTO_SPECTATE_DELAY = 3 -- seconds after being knocked out
local ROUND_PHASES = {
	[Phase.Intro] = true,
	[Phase.Countdown] = true,
	[Phase.Playing] = true,
	[Phase.Results] = true,
}

local folder: Folder
local remote: RemoteEvent
local ui: { [string]: any } = {}
local target: Player? = nil
local victoryCamUntil = 0

local function phase(): string
	return folder:GetAttribute("Phase") or Phase.Lobby
end

local function ownHumanoid(): Humanoid?
	return player.Character and player.Character:FindFirstChildOfClass("Humanoid")
end

local function humanoidOf(p: Player): Humanoid?
	return p.Character and p.Character:FindFirstChildOfClass("Humanoid")
end

-- Players worth watching: still in the round, with a character.
local function candidates(): { Player }
	local list = {}
	-- Players and AI bots (bots are read from ReplicatedStorage.Bots).
	for _, p in BotDirectory.everyone() do
		if p ~= player and MatchState.isInRound(p) and humanoidOf(p) then
			table.insert(list, p)
		end
	end
	-- Still racing first, then those already qualified; then by name.
	table.sort(list, function(a, b)
		local aq = MatchState.getStatus(a) == Status.Qualified
		local bq = MatchState.getStatus(b) == Status.Qualified
		if aq ~= bq then
			return not aq
		end
		return a.DisplayName < b.DisplayName
	end)
	return list
end

local function eligible(): boolean
	local status = MatchState.getStatus(player)
	return ROUND_PHASES[phase()] == true and not MatchState.isInRound(player) and status ~= Status.Champion
end

local function setCameraSubject(humanoid: Humanoid?)
	local camera = workspace.CurrentCamera
	if camera and humanoid then
		camera.CameraSubject = humanoid
	end
end

local function render()
	local spectating = target ~= nil
	ui.panel.Visible = spectating
	ui.watch.Visible = not spectating and eligible() and #candidates() > 0
	ui.keys.Visible = Settings.get("KeyHints") ~= false
	if target then
		ui.name.Text = target.DisplayName
		local status = MatchState.getStatus(target)
		ui.caption.Text = if status == Status.Qualified then "SPECTATING  -  QUALIFIED" else "SPECTATING"
	end
end

local function unbindKeys()
	ContextActionService:UnbindAction("TumbleSpectatePrev")
	ContextActionService:UnbindAction("TumbleSpectateNext")
	ContextActionService:UnbindAction("TumbleSpectateStop")
end

local function stop()
	if target then
		target = nil
		remote:FireServer(0)
	end
	unbindKeys()
	setCameraSubject(ownHumanoid())
	render()
end

local function watch(p: Player)
	target = p
	setCameraSubject(humanoidOf(p))
	remote:FireServer(p.UserId)
	render()
end

local function cycle(step: number)
	local list = candidates()
	if #list == 0 then
		stop()
		return
	end
	local index = (target and table.find(list, target)) or 0
	index = ((index - 1 + step) % #list) + 1
	watch(list[index])
end

local function bindKeys()
	ContextActionService:BindAction("TumbleSpectatePrev", function(_, state)
		if state == Enum.UserInputState.Begin then
			cycle(-1)
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.Q, Enum.KeyCode.ButtonL1)
	ContextActionService:BindAction("TumbleSpectateNext", function(_, state)
		if state == Enum.UserInputState.Begin then
			cycle(1)
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.E, Enum.KeyCode.ButtonR1)
	ContextActionService:BindAction("TumbleSpectateStop", function(_, state)
		if state == Enum.UserInputState.Begin then
			stop()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.ButtonB)
end

local function start()
	if not eligible() then
		return
	end
	local list = candidates()
	if #list == 0 then
		return
	end
	bindKeys()
	watch(list[1])
end

local function build()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Spectate"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	gui.Parent = player:WaitForChild("PlayerGui")

	local panel = Theme.panel(gui, {
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -24),
		Size = UDim2.new(0, 420, 0, 86),
		Visible = false,
	})
	local fit = Instance.new("UISizeConstraint")
	fit.MaxSize = Vector2.new(420, 86)
	fit.Parent = panel
	Theme.attachScale(panel)
	ui.panel = panel
	ui.caption = Theme.label(panel, {
		Name = "Caption",
		Position = UDim2.new(0.2, 0, 0, 8),
		Size = UDim2.new(0.6, 0, 0, 18),
		TextColor3 = Theme.Colors.muted,
		Text = "SPECTATING",
	})
	ui.name = Theme.label(panel, {
		Name = "TargetName",
		Position = UDim2.new(0.2, 0, 0, 28),
		Size = UDim2.new(0.6, 0, 0, 34),
		TextColor3 = Theme.Colors.accent,
		Text = "",
	})
	ui.keys = Theme.label(panel, {
		Name = "Keys",
		Position = UDim2.new(0.2, 0, 0, 64),
		Size = UDim2.new(0.6, 0, 0, 14),
		TextColor3 = Theme.Colors.muted,
		Text = "Q / E or L1 / R1 to switch",
	})
	Theme.button(panel, {
		Name = "Prev",
		Position = UDim2.new(0, 10, 0.5, -24),
		Size = UDim2.new(0, 56, 0, 48),
		Text = "<",
	}, function()
		cycle(-1)
	end)
	Theme.button(panel, {
		Name = "Next",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0.5, -24),
		Size = UDim2.new(0, 56, 0, 48),
		Text = ">",
	}, function()
		cycle(1)
	end)
	Theme.button(panel, {
		Name = "Stop",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 1, 6),
		Size = UDim2.new(0, 120, 0, 34),
		Text = "STOP",
		Color = Theme.Colors.bad,
	}, stop)

	ui.watch = Theme.button(gui, {
		Name = "Watch",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -24),
		Size = UDim2.new(0, 220, 0, 52),
		Text = "WATCH MATCH",
		Color = Theme.Colors.play,
		Visible = false,
	}, function()
		start()
	end)
end

-- Victory cam: everyone looks at the champion for a moment.
local function onChampionPhase()
	stop()
	for _, p in BotDirectory.everyone() do
		if MatchState.getStatus(p) == Status.Champion and p ~= player then
			local humanoid = humanoidOf(p)
			if humanoid then
				local duration = Config.Match.ChampionTime - 1.5
				victoryCamUntil = os.clock() + duration
				setCameraSubject(humanoid)
				task.delay(duration, function()
					if os.clock() >= victoryCamUntil - 0.05 and target == nil then
						setCameraSubject(ownHumanoid())
					end
				end)
			end
		end
	end
end

function SpectateController.init()
	folder = MatchState.getFolder()
	remote = Remotes.get("Spectate") :: RemoteEvent
	build()

	folder:GetAttributeChangedSignal("Phase"):Connect(function()
		local p = phase()
		if p == Phase.Champion then
			onChampionPhase()
		elseif not ROUND_PHASES[p] then
			stop()
		end
		render()
	end)

	player:GetAttributeChangedSignal(MatchState.Attr.Status):Connect(function()
		local status = MatchState.getStatus(player)
		if MatchState.isInRound(player) then
			stop() -- you're playing again
		elseif status == Status.Eliminated then
			task.delay(AUTO_SPECTATE_DELAY, function()
				if target == nil and MatchState.getStatus(player) == Status.Eliminated then
					start()
				end
			end)
		end
		render()
	end)

	player.CharacterAdded:Connect(function(character)
		-- Respawning resets the camera subject to you; keep watching.
		local humanoid = character:WaitForChild("Humanoid", 5)
		if target and humanoid then
			setCameraSubject(humanoidOf(target))
		end
	end)

	-- Keep the target valid: if they're out or gone, move on.
	task.spawn(function()
		while true do
			task.wait(0.25)
			if target then
				if not BotDirectory.isPresent(target) or not MatchState.isInRound(target) or not humanoidOf(target) then
					cycle(1)
				else
					-- A respawned target has a new Humanoid.
					local camera = workspace.CurrentCamera
					local humanoid = humanoidOf(target)
					if camera and humanoid and camera.CameraSubject ~= humanoid then
						setCameraSubject(humanoid)
					end
				end
			end
			render()
		end
	end)
	render()
end

return SpectateController
