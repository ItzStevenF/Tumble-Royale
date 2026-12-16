--[[
	Friends panel (Phase 8): invite friends, see what kind of server this
	is, and, on your own private server, choose how many AI contestants
	fill each match.

	  INVITE FRIENDS   opens Roblox's own invite prompt
	                   (SocialService:PromptGameInvite)
	  AI CONTESTANTS   owner only: OFF, or fill each match to 8/12/16/24
	                   (sent with the MatchSettings remote; the server
	                   checks you own the server and the value is allowed)

	Settings show from MatchState attributes published by
	MatchmakingService, so every player sees the current rules.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SocialService = game:GetService("SocialService")

local Config = require(ReplicatedStorage.Shared.Config)
local MatchState = require(ReplicatedStorage.Shared.MatchState)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local Theme = require(script.Parent.Parent.Theme)

local player = Players.LocalPlayer

return function()
	return function(container: Frame)
		local C = Theme.Colors
		local folder = MatchState.getFolder()
		local remote = Remotes.get("MatchSettings") :: RemoteEvent

		local layout = Instance.new("UIListLayout")
		layout.Padding = UDim.new(0, 10)
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		layout.Parent = container

		local serverLine = Theme.label(container, {
			LayoutOrder = 1,
			Size = UDim2.new(1, 0, 0, 26),
			TextColor3 = C.accent,
			ZIndex = 3,
		})
		local botsLine = Theme.label(container, {
			LayoutOrder = 2,
			Size = UDim2.new(1, 0, 0, 22),
			TextColor3 = C.muted,
			ZIndex = 3,
		})

		local inviteMessage: TextLabel
		Theme.button(container, {
			Name = "Invite",
			LayoutOrder = 3,
			Size = UDim2.new(0.8, 0, 0, 48),
			Text = "INVITE FRIENDS",
			Color = C.play,
			ZIndex = 3,
		}, function()
			local ok, canInvite = pcall(SocialService.CanSendGameInviteAsync, SocialService, player)
			if ok and canInvite then
				pcall(SocialService.PromptGameInvite, SocialService, player)
				inviteMessage.Text = ""
			else
				inviteMessage.Text = "Invites aren't available right now."
			end
		end)
		inviteMessage = Theme.label(container, {
			LayoutOrder = 4,
			Size = UDim2.new(1, 0, 0, 20),
			Text = "",
			TextColor3 = C.bad,
			ZIndex = 3,
		})

		-- Owner controls -----------------------------------------------------
		local ownerBox = Instance.new("Frame")
		ownerBox.Name = "OwnerControls"
		ownerBox.BackgroundTransparency = 1
		ownerBox.LayoutOrder = 5
		ownerBox.Size = UDim2.new(1, 0, 0, 120)
		ownerBox.ZIndex = 3
		ownerBox.Parent = container

		Theme.label(ownerBox, {
			Size = UDim2.new(1, 0, 0, 24),
			Text = "AI CONTESTANTS (next match)",
			TextColor3 = C.text,
			ZIndex = 3,
		})
		local row = Instance.new("Frame")
		row.BackgroundTransparency = 1
		row.Position = UDim2.fromOffset(0, 32)
		row.Size = UDim2.new(1, 0, 0, 44)
		row.ZIndex = 3
		row.Parent = ownerBox
		local rowLayout = Instance.new("UIListLayout")
		rowLayout.FillDirection = Enum.FillDirection.Horizontal
		rowLayout.Padding = UDim.new(0, 6)
		rowLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		rowLayout.Parent = row

		local choices = Config.Matchmaking.PrivateFillToChoices
		local buttons: { [number]: TextButton } = {}
		for index, value in choices do
			buttons[value] = Theme.button(row, {
				Name = "Fill" .. value,
				LayoutOrder = index,
				Size = UDim2.new(1 / #choices, -6, 1, 0),
				Text = if value == 0 then "OFF" else tostring(value),
				ZIndex = 3,
			}, function()
				remote:FireServer("BotFillTo", value)
			end)
		end
		Theme.label(ownerBox, {
			Position = UDim2.fromOffset(0, 84),
			Size = UDim2.new(1, 0, 0, 20),
			Text = "Bots fill empty spots up to this many contestants.",
			TextColor3 = C.muted,
			ZIndex = 3,
		})

		local function isOwner(): boolean
			if RunService:IsStudio() then
				return true
			end
			return folder:GetAttribute("ServerType") == "Private" and folder:GetAttribute("PrivateOwner") == player.UserId
		end

		local function render()
			local private = folder:GetAttribute("ServerType") == "Private"
			serverLine.Text = if private then "PRIVATE SERVER" else "PUBLIC SERVER"
			local enabled = folder:GetAttribute("BotsEnabled") == true
			local fillTo = folder:GetAttribute("BotFillTo") or 0
			botsLine.Text = if enabled
				then string.format("AI contestants fill matches to %d", fillTo)
				else "AI contestants are off"
			ownerBox.Visible = isOwner()
			for value, button in buttons do
				local selected = (value == 0 and not enabled) or (enabled and value == fillTo)
				button.BackgroundColor3 = if selected then C.accent else C.panelLight
				button.TextColor3 = if selected then C.stroke else C.text
			end
		end

		for _, name in { "ServerType", "PrivateOwner", "BotsEnabled", "BotFillTo" } do
			folder:GetAttributeChangedSignal(name):Connect(render)
		end
		render()
	end
end
