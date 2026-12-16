--[[ Tests for src/shared/Cosmetics catalogue rules ]]

local Cosmetics = require("../src/shared/Cosmetics")

return function(T)
	T.test("every item names a known category and collection", function()
		local categories, collections = {}, {}
		for _, c in Cosmetics.Categories do
			categories[c] = true
		end
		for _, c in Cosmetics.Collections do
			collections[c.id] = true
		end
		for _, item in Cosmetics.all() do
			T.expect(categories[item.category], item.id .. " has an unknown category")
			T.expect(collections[item.collection or "Classic"], item.id .. " has an unknown collection")
			T.expect(item.price >= 0 and item.level >= 1, item.id .. " has a bad price or level")
			T.expect(Cosmetics.RarityColors[item.rarity] ~= nil, item.id .. " has an unknown rarity")
		end
	end)

	T.test("collections split the whole catalogue", function()
		local total = 0
		for _, c in Cosmetics.Collections do
			total += #Cosmetics.byCollection(c.id)
		end
		T.eq(total, #Cosmetics.all())
		T.eq(#Cosmetics.byCollection("SnackPack"), 6)
		T.eq(#Cosmetics.byCollection("TeamSpirit"), 6)
		T.eq(Cosmetics.collectionName(Cosmetics.get("hat_cupcake") :: any), "Snack Pack")
		T.eq(Cosmetics.collectionName(Cosmetics.get("hat_party") :: any), "Classic")
	end)

	T.test("hats with a style list it, colours have a colour", function()
		for _, item in Cosmetics.all() do
			if item.category == "Hat" then
				T.expect(type(item.style) == "string", item.id .. " needs a style")
			elseif item.category == "Color" or item.category == "Accent" then
				T.expect(item.color ~= nil, item.id .. " needs a color")
			end
		end
	end)
end
