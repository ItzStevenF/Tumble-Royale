--[[
	Customize panel: wear the items you own. Tap a tile to equip it.
	Built by MenuController.setPanel("CUSTOMIZE", ...) in init.client.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)

local ItemGrid = require(script.Parent.Parent.ItemGrid)
local Theme = require(script.Parent.Parent.Theme)

return function(ProfileController)
	return function(container: Frame)
		local grid = ItemGrid.create(container, {
			empty = "You don't own anything in this category yet. Visit the SHOP!",
			include = function(item: Cosmetics.Item, profile)
				return table.find(profile.owned, item.id) ~= nil
			end,
			caption = function(item: Cosmetics.Item, profile)
				if profile.equipped[item.category] == item.id then
					return "WEARING", Theme.Colors.good
				end
				return "Tap to wear", nil
			end,
			onClick = function(item: Cosmetics.Item)
				ProfileController.request("equip", item.id)
			end,
		}, ProfileController.get)
		ProfileController.Changed:Connect(grid.render)
	end
end
