--[[
	Shop panel: items you don't own yet, with price and unlock level.
	Tap to buy; the server checks coins and level.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)

local ItemGrid = require(script.Parent.Parent.ItemGrid)
local Theme = require(script.Parent.Parent.Theme)

return function(ProfileController)
	return function(container: Frame)
		local C = Theme.Colors
		local coins = Theme.label(container, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 0, 0, -50),
			Size = UDim2.fromOffset(160, 30),
			Text = "",
			TextColor3 = C.accent,
			TextXAlignment = Enum.TextXAlignment.Right,
			ZIndex = 3,
		})
		local message = Theme.label(container, {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 0, 1, 26),
			Size = UDim2.new(1, -170, 0, 22),
			Text = "",
			TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = 3,
		})
		local grid = ItemGrid.create(container, {
			empty = "You own everything in this category!",
			include = function(item: Cosmetics.Item, profile)
				return table.find(profile.owned, item.id) == nil
			end,
			caption = function(item: Cosmetics.Item, profile)
				if profile.level < item.level then
					return string.format("Level %d", item.level), C.bad
				end
				local color = if profile.coins >= item.price then C.accent else C.muted
				return string.format("%d coins", item.price), color
			end,
			onClick = function(item: Cosmetics.Item)
				local result = ProfileController.request("buy", item.id)
				message.Text = result.message or (if result.ok then "Bought!" else "Can't buy that.")
				message.TextColor3 = if result.ok then C.good else C.bad
			end,
		}, ProfileController.get)
		local function render()
			local profile = ProfileController.get()
			coins.Text = if profile then string.format("%d coins", profile.coins) else ""
			grid.render()
		end
		ProfileController.Changed:Connect(render)
		render()
	end
end
