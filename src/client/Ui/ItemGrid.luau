--[[
	ItemGrid (client UI)
	====================
	Category tabs plus a scrolling grid of cosmetic tiles. Used by the
	Customize panel (your items) and the Shop panel (items to buy).

	ItemGrid.create(container, {
		include = function(item, profile): boolean,   -- show this tile?
		caption = function(item, profile): (string, Color3?), -- line under the name
		onClick = function(item),
		empty = "text when a category has nothing to show",
	}) -> { render: () -> () }
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)

local Theme = require(script.Parent.Theme)

local ItemGrid = {}

local C = Theme.Colors

local function swatchColor(item: Cosmetics.Item): Color3
	if item.color then
		return item.color
	end
	if item.colors and item.colors[1] then
		return item.colors[1]
	end
	return Cosmetics.RarityColors[item.rarity] or C.panelLight
end

function ItemGrid.create(container: Frame, opts: { [string]: any }, getProfile: () -> any)
	local category = Cosmetics.Categories[1]
	local tabs: { [string]: TextButton } = {}

	local tabRow = Instance.new("Frame")
	tabRow.Name = "Tabs"
	tabRow.BackgroundTransparency = 1
	tabRow.Size = UDim2.new(1, 0, 0, 34)
	tabRow.ZIndex = 3
	tabRow.Parent = container
	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0, 6)
	tabLayout.Parent = tabRow

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "Grid"
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.Position = UDim2.fromOffset(0, 42)
	scroll.Size = UDim2.new(1, 0, 1, -42)
	scroll.ScrollBarThickness = 6
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	scroll.ZIndex = 3
	scroll.Parent = container
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(102, 112)
	grid.CellPadding = UDim2.fromOffset(8, 8)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = scroll

	local emptyLabel = Theme.label(container, {
		Position = UDim2.fromOffset(0, 60),
		Size = UDim2.new(1, 0, 0, 60),
		Text = opts.empty or "Nothing here yet.",
		TextColor3 = C.muted,
		TextWrapped = true,
		TextScaled = false,
		TextSize = 20,
		Visible = false,
		ZIndex = 3,
	})

	local api = {}

	function api.render()
		local profile = getProfile()
		for name, tab in tabs do
			tab.BackgroundColor3 = if name == category then C.accent else C.panelLight
			tab.TextColor3 = if name == category then C.stroke else C.text
		end
		for _, child in scroll:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		local shown = 0
		for order, item in Cosmetics.byCategory(category) do
			if profile and opts.include(item, profile) then
				shown += 1
				local tile = Theme.button(scroll, {
					Name = item.id,
					LayoutOrder = order,
					Text = "",
					ZIndex = 3,
				}, function()
					opts.onClick(item)
				end)
				local padding = tile:FindFirstChildOfClass("UIPadding")
				if padding then
					padding:Destroy()
				end
				local swatch = Instance.new("Frame")
				swatch.AnchorPoint = Vector2.new(0.5, 0)
				swatch.Position = UDim2.new(0.5, 0, 0, 8)
				swatch.Size = UDim2.fromOffset(46, 46)
				swatch.BackgroundColor3 = swatchColor(item)
				swatch.ZIndex = 4
				swatch.Parent = tile
				Theme.corner(swatch, 23)
				Theme.stroke(swatch, 2, Cosmetics.RarityColors[item.rarity])
				Theme.label(tile, {
					Position = UDim2.fromOffset(4, 58),
					Size = UDim2.new(1, -8, 0, 22),
					Text = item.name,
					ZIndex = 4,
				})
				if item.collection then
					-- Collection badge (Phase 9), top-left of the tile.
					Theme.label(tile, {
						Position = UDim2.fromOffset(4, 2),
						Size = UDim2.new(1, -8, 0, 12),
						Text = string.upper(Cosmetics.collectionName(item)),
						TextColor3 = C.accent,
						TextXAlignment = Enum.TextXAlignment.Left,
						ZIndex = 5,
					})
				end
				local caption, color = opts.caption(item, profile)
				Theme.label(tile, {
					Position = UDim2.fromOffset(4, 82),
					Size = UDim2.new(1, -8, 0, 20),
					Text = caption,
					TextColor3 = color or C.muted,
					ZIndex = 4,
				})
			end
		end
		emptyLabel.Visible = shown == 0
	end

	for _, name in Cosmetics.Categories do
		tabs[name] = Theme.button(tabRow, {
			Name = name,
			Size = UDim2.new(1 / #Cosmetics.Categories, -6, 1, 0),
			Text = string.upper(name),
			ZIndex = 3,
		}, function()
			category = name
			api.render()
		end)
	end

	api.render()
	return api
end

return ItemGrid
