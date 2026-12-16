--[[
	Leaderboards panel: all-time crown winners and this server's players.
	Fetched from the server each time the panel opens (GetLeaderboards).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)

local Theme = require(script.Parent.Parent.Theme)

return function()
	return function(container: Frame)
		local C = Theme.Colors
		local remote = Remotes.get("GetLeaderboards") :: RemoteFunction

		local function column(title: string, x: number): Frame
			Theme.label(container, {
				Position = UDim2.new(x, 0, 0, 0),
				Size = UDim2.new(0.5, -6, 0, 26),
				Text = title,
				TextColor3 = C.accent,
				ZIndex = 3,
			})
			local list = Instance.new("Frame")
			list.BackgroundTransparency = 1
			list.Position = UDim2.new(x, 0, 0, 32)
			list.Size = UDim2.new(0.5, -6, 1, -32)
			list.ZIndex = 3
			list.Parent = container
			local layout = Instance.new("UIListLayout")
			layout.Padding = UDim.new(0, 4)
			layout.SortOrder = Enum.SortOrder.LayoutOrder
			layout.Parent = list
			return list
		end

		local allTime = column("ALL TIME", 0)
		local server = column("THIS SERVER", 0.5)

		local function fill(list: Frame, rows: any, showLevel: boolean)
			for _, child in list:GetChildren() do
				if child:IsA("GuiObject") then
					child:Destroy()
				end
			end
			if type(rows) ~= "table" or #rows == 0 then
				Theme.label(list, {
					Size = UDim2.new(1, 0, 0, 24),
					Text = "No crowns yet!",
					TextColor3 = C.muted,
					ZIndex = 3,
				})
				return
			end
			for i, row in rows do
				if i > 10 then
					break
				end
				local text = string.format("%d. %s  -  %d", i, tostring(row.name), tonumber(row.crowns) or 0)
				if showLevel and row.level then
					text ..= string.format("  (Lv %d)", row.level)
				end
				Theme.label(list, {
					LayoutOrder = i,
					Size = UDim2.new(1, 0, 0, 24),
					Text = text,
					TextColor3 = if i == 1 then C.accent else C.text,
					TextXAlignment = Enum.TextXAlignment.Left,
					ZIndex = 3,
				})
			end
		end

		local loading = false
		local function refresh()
			if loading then
				return
			end
			loading = true
			task.spawn(function()
				local ok, result = pcall(function()
					return remote:InvokeServer()
				end)
				loading = false
				if ok and type(result) == "table" and not result.throttled then
					fill(allTime, result.allTime, false)
					fill(server, result.server, true)
				end
			end)
		end

		-- Refresh whenever the panel is shown.
		local panel = container.Parent :: GuiObject
		panel:GetPropertyChangedSignal("Visible"):Connect(function()
			if panel.Visible then
				refresh()
			end
		end)
		refresh()
	end
end
