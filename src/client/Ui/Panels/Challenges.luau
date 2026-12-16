--[[
	Challenges panel: today's and this week's challenges with progress
	bars and a CLAIM button once finished.
]]

local Theme = require(script.Parent.Parent.Theme)

return function(ProfileController)
	return function(container: Frame)
		local C = Theme.Colors
		local list = Instance.new("ScrollingFrame")
		list.BackgroundTransparency = 1
		list.BorderSizePixel = 0
		list.Size = UDim2.fromScale(1, 1)
		list.AutomaticCanvasSize = Enum.AutomaticSize.Y
		list.CanvasSize = UDim2.new()
		list.ScrollBarThickness = 6
		list.ZIndex = 3
		list.Parent = container
		local layout = Instance.new("UIListLayout")
		layout.Padding = UDim.new(0, 8)
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Parent = list

		local function render()
			for _, child in list:GetChildren() do
				if child:IsA("GuiObject") then
					child:Destroy()
				end
			end
			local profile = ProfileController.get()
			if not profile then
				return
			end
			for order, entry in profile.challenges do
				local row = Theme.panel(list, {
					LayoutOrder = order,
					Size = UDim2.new(1, -10, 0, 68),
					BackgroundColor3 = C.panelLight,
					BackgroundTransparency = 0.2,
					ZIndex = 3,
					Radius = 10,
				})
				Theme.label(row, {
					Position = UDim2.fromOffset(10, 6),
					Size = UDim2.fromOffset(70, 18),
					Text = string.upper(entry.kind),
					TextColor3 = if entry.kind == "Weekly" then C.accent else C.muted,
					TextXAlignment = Enum.TextXAlignment.Left,
					ZIndex = 4,
				})
				Theme.label(row, {
					Position = UDim2.fromOffset(10, 24),
					Size = UDim2.new(1, -130, 0, 22),
					Text = entry.text,
					TextXAlignment = Enum.TextXAlignment.Left,
					ZIndex = 4,
				})
				local bar = Instance.new("Frame")
				bar.Position = UDim2.fromOffset(10, 50)
				bar.Size = UDim2.new(1, -130, 0, 10)
				bar.BackgroundColor3 = C.stroke
				bar.ZIndex = 4
				bar.Parent = row
				Theme.corner(bar, 5)
				local fill = Instance.new("Frame")
				fill.Size = UDim2.fromScale(math.clamp(entry.progress / entry.goal, 0, 1), 1)
				fill.BackgroundColor3 = C.good
				fill.ZIndex = 5
				fill.Parent = bar
				Theme.corner(fill, 5)
				local done = entry.progress >= entry.goal
				if entry.claimed then
					Theme.label(row, {
						AnchorPoint = Vector2.new(1, 0.5),
						Position = UDim2.new(1, -10, 0.5, 0),
						Size = UDim2.fromOffset(105, 26),
						Text = "CLAIMED",
						TextColor3 = C.muted,
						ZIndex = 4,
					})
				elseif done then
					Theme.button(row, {
						AnchorPoint = Vector2.new(1, 0.5),
						Position = UDim2.new(1, -10, 0.5, 0),
						Size = UDim2.fromOffset(105, 44),
						Text = "CLAIM",
						Color = C.play,
						ZIndex = 4,
					}, function()
						ProfileController.request("claim", entry.id)
					end)
				else
					Theme.label(row, {
						AnchorPoint = Vector2.new(1, 0.5),
						Position = UDim2.new(1, -10, 0.5, 0),
						Size = UDim2.fromOffset(105, 40),
						Text = string.format("%d / %d\n+%d coins", entry.progress, entry.goal, entry.coins),
						TextColor3 = C.text,
						ZIndex = 4,
					})
				end
			end
		end
		ProfileController.Changed:Connect(render)
		render()
	end
end
