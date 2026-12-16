--[[ Tests for src/shared/PlayerData and Cosmetics working together ]]

local Cosmetics = require("../src/shared/Cosmetics")
local PlayerData = require("../src/shared/PlayerData")
local SettingsSchema = require("../src/shared/SettingsSchema")

local catalog = {
	categoryOf = function(id)
		local item = Cosmetics.get(id)
		return item and item.category
	end,
	defaults = Cosmetics.Defaults,
	freeIds = Cosmetics.freeIds(),
	sanitizeSettings = SettingsSchema.sanitize,
}

return function(T)
	T.test("new data has defaults equipped and free items owned", function()
		local d = PlayerData.new(catalog, 1000)
		T.eq(d.coins, 0)
		T.eq(d.equipped.Color, Cosmetics.Defaults.Color)
		T.eq(d.owned.color_sky, true)
		T.eq(d.owned.hat_party, nil)
		T.eq(d.settings.UiSize, "Normal")
		T.eq(d.firstJoin, 1000)
	end)

	T.test("bad values are cleaned", function()
		local d = PlayerData.reconcile({
			coins = -50,
			xp = "lots",
			crowns = 0 / 0,
			owned = { hat_party = true, not_a_real_item = true, hat_halo = "yes" },
			equipped = { Hat = "hat_halo", Color = "hat_party", Trail = "trail_none" },
			settings = { CameraShake = "no", UiSize = "Large", Unknown = 1 },
			stats = { matches = 3.7 },
		}, catalog, 1)
		T.eq(d.coins, 0)
		T.eq(d.xp, 0)
		T.eq(d.crowns, 0)
		T.eq(d.owned.hat_party, true)
		T.eq(d.owned.not_a_real_item, nil)
		T.eq(d.owned.hat_halo, nil)
		T.eq(d.equipped.Hat, "hat_none", "not owned -> default")
		T.eq(d.equipped.Color, Cosmetics.Defaults.Color, "wrong category -> default")
		T.eq(d.settings.CameraShake, true)
		T.eq(d.settings.UiSize, "Large")
		T.eq(d.settings.Unknown, nil)
		T.eq(d.stats.matches, 3)
	end)

	T.test("shop rules", function()
		local owned = { color_sky = true }
		T.eq((Cosmetics.canBuy("color_sunny", owned, 1, 100)), true)
		T.eq(select(2, Cosmetics.canBuy("color_sunny", owned, 1, 10)), "Not enough coins.")
		T.eq(select(2, Cosmetics.canBuy("color_goldrush", owned, 3, 9999)), "Unlocks at level 10.")
		T.eq(select(2, Cosmetics.canBuy("color_sky", owned, 1, 100)), "You already own it.")
		T.eq(select(2, Cosmetics.canBuy("nope", owned, 1, 100)), "That item doesn't exist.")
	end)

	T.test("every category has its default and it is free", function()
		for _, category in Cosmetics.Categories do
			local id = Cosmetics.Defaults[category]
			local item = Cosmetics.get(id)
			T.expect(item ~= nil, category)
			T.eq(item and item.price, 0, category)
			T.eq(item and item.category, category, category)
		end
	end)
end
