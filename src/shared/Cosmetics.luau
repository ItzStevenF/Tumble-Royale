--!strict
--[[
	Cosmetics
	=========
	Every cosmetic item in the game: what it is, what it costs, and the
	level that unlocks it. Shared so the shop UI and the server agree.
	The server is the only one that decides who owns what.

	All items are original and built in code from plain parts, colours and
	particles, so no uploaded assets are needed.

	Categories (one item equipped per category):
	  Color    main body colour
	  Accent   arms and legs colour
	  Hat      a hat built from parts (see Services/AppearanceService)
	  Trail    a coloured trail behind you while you run
	  Victory  the burst that plays when you qualify

	Collections (Phase 9): themed sets of items across categories. An item
	names its set with `collection`; items without one are "Classic". The
	shop shows the set name on each tile. A new collection is a row in
	Cosmetics.Collections plus items that name it.

	Adding an item: add a row below with a new unique id. price 0 means
	everyone owns it from the start. Never reuse or rename an id once the
	game is live: saved data refers to items by id.
]]

export type Item = {
	id: string,
	name: string,
	category: string,
	price: number,
	level: number,
	rarity: string,
	color: Color3?,
	colors: { Color3 }?,
	style: string?,
	collection: string?, -- id in Cosmetics.Collections; nil = "Classic"
}

local Cosmetics = {}

Cosmetics.Categories = { "Color", "Accent", "Hat", "Trail", "Victory" }

Cosmetics.Collections = {
	{ id = "Classic", name = "Classic" },
	{ id = "SnackPack", name = "Snack Pack" },
	{ id = "TeamSpirit", name = "Team Spirit" },
}

Cosmetics.CategoryNames = {
	Color = "Body colour",
	Accent = "Limb colour",
	Hat = "Hat",
	Trail = "Trail",
	Victory = "Qualify burst",
}

local rgb = Color3.fromRGB

local ITEMS: { Item } = {
	-- Body colours --------------------------------------------------------
	{ id = "color_bubblegum", name = "Bubblegum", category = "Color", price = 0, level = 1, rarity = "Common", color = rgb(255, 120, 200) },
	{ id = "color_sky", name = "Sky", category = "Color", price = 0, level = 1, rarity = "Common", color = rgb(120, 200, 255) },
	{ id = "color_lime", name = "Lime", category = "Color", price = 0, level = 1, rarity = "Common", color = rgb(150, 235, 110) },
	{ id = "color_sunny", name = "Sunny", category = "Color", price = 60, level = 1, rarity = "Common", color = rgb(255, 220, 80) },
	{ id = "color_grape", name = "Grape", category = "Color", price = 60, level = 1, rarity = "Common", color = rgb(150, 100, 230) },
	{ id = "color_tangerine", name = "Tangerine", category = "Color", price = 60, level = 1, rarity = "Common", color = rgb(255, 150, 60) },
	{ id = "color_mint", name = "Mint", category = "Color", price = 120, level = 2, rarity = "Rare", color = rgb(150, 250, 210) },
	{ id = "color_lava", name = "Lava", category = "Color", price = 300, level = 8, rarity = "Epic", color = rgb(230, 60, 40) },
	{ id = "color_midnight", name = "Midnight", category = "Color", price = 150, level = 5, rarity = "Rare", color = rgb(40, 40, 90) },
	{ id = "color_goldrush", name = "Gold Rush", category = "Color", price = 500, level = 10, rarity = "Legendary", color = rgb(255, 200, 60) },

	-- Limb colours --------------------------------------------------------
	{ id = "accent_white", name = "Cloud White", category = "Accent", price = 0, level = 1, rarity = "Common", color = rgb(245, 245, 250) },
	{ id = "accent_ink", name = "Ink", category = "Accent", price = 0, level = 1, rarity = "Common", color = rgb(40, 36, 50) },
	{ id = "accent_cream", name = "Cream", category = "Accent", price = 40, level = 1, rarity = "Common", color = rgb(255, 240, 200) },
	{ id = "accent_teal", name = "Teal", category = "Accent", price = 80, level = 1, rarity = "Common", color = rgb(40, 180, 170) },
	{ id = "accent_ruby", name = "Ruby", category = "Accent", price = 80, level = 2, rarity = "Common", color = rgb(200, 40, 80) },
	{ id = "accent_lilac", name = "Lilac", category = "Accent", price = 120, level = 3, rarity = "Rare", color = rgb(200, 170, 255) },
	{ id = "accent_neon", name = "Neon Green", category = "Accent", price = 200, level = 6, rarity = "Epic", color = rgb(90, 255, 90) },

	-- Hats ------------------------------------------------------------------
	{ id = "hat_none", name = "No hat", category = "Hat", price = 0, level = 1, rarity = "Common", style = "none" },
	{ id = "hat_party", name = "Party Cone", category = "Hat", price = 100, level = 1, rarity = "Common", style = "party", color = rgb(255, 110, 180) },
	{ id = "hat_beanie", name = "Beanie", category = "Hat", price = 120, level = 1, rarity = "Common", style = "beanie", color = rgb(70, 140, 255) },
	{ id = "hat_sprout", name = "Sprout", category = "Hat", price = 150, level = 2, rarity = "Rare", style = "sprout", color = rgb(110, 210, 90) },
	{ id = "hat_cone", name = "Road Cone", category = "Hat", price = 160, level = 2, rarity = "Rare", style = "roadcone", color = rgb(255, 130, 40) },
	{ id = "hat_antenna", name = "Bug Antennae", category = "Hat", price = 180, level = 3, rarity = "Rare", style = "antenna", color = rgb(60, 50, 70) },
	{ id = "hat_chef", name = "Chef Hat", category = "Hat", price = 220, level = 4, rarity = "Rare", style = "chef", color = rgb(250, 250, 250) },
	{ id = "hat_propeller", name = "Propeller Cap", category = "Hat", price = 250, level = 3, rarity = "Epic", style = "propeller", color = rgb(255, 210, 60) },
	{ id = "hat_halo", name = "Halo", category = "Hat", price = 300, level = 5, rarity = "Epic", style = "halo", color = rgb(255, 240, 150) },
	{ id = "hat_tophat", name = "Fancy Top Hat", category = "Hat", price = 400, level = 7, rarity = "Legendary", style = "tophat", color = rgb(30, 28, 40) },

	-- Trails ----------------------------------------------------------------
	{ id = "trail_none", name = "No trail", category = "Trail", price = 0, level = 1, rarity = "Common" },
	{ id = "trail_sparkle", name = "Sparkle", category = "Trail", price = 150, level = 1, rarity = "Common", colors = { rgb(255, 255, 255), rgb(200, 230, 255) } },
	{ id = "trail_bubble", name = "Bubble Blue", category = "Trail", price = 200, level = 2, rarity = "Rare", colors = { rgb(120, 220, 255), rgb(60, 120, 255) } },
	{ id = "trail_fire", name = "Hot Streak", category = "Trail", price = 300, level = 4, rarity = "Epic", colors = { rgb(255, 230, 80), rgb(255, 80, 30) } },
	{ id = "trail_rainbow", name = "Rainbow Dash", category = "Trail", price = 400, level = 6, rarity = "Legendary", colors = { rgb(255, 80, 80), rgb(255, 220, 70), rgb(90, 230, 120), rgb(80, 160, 255), rgb(190, 110, 255) } },

	-- Qualify bursts --------------------------------------------------------
	{ id = "victory_puff", name = "Puff", category = "Victory", price = 0, level = 1, rarity = "Common", colors = { rgb(255, 255, 255) } },
	{ id = "victory_confetti", name = "Confetti Pop", category = "Victory", price = 150, level = 1, rarity = "Common", colors = { rgb(255, 120, 200), rgb(255, 215, 90), rgb(120, 220, 255) } },
	{ id = "victory_stars", name = "Star Burst", category = "Victory", price = 250, level = 3, rarity = "Rare", colors = { rgb(255, 240, 120), rgb(255, 200, 40) } },
	{ id = "victory_gold", name = "Gold Shower", category = "Victory", price = 400, level = 8, rarity = "Legendary", colors = { rgb(255, 215, 60), rgb(255, 170, 20) } },

	-- Snack Pack collection (Phase 9) -----------------------------------------
	{ id = "color_berry", name = "Berry Smoothie", category = "Color", price = 140, level = 3, rarity = "Rare", color = rgb(170, 60, 140), collection = "SnackPack" },
	{ id = "accent_mustard", name = "Mustard", category = "Accent", price = 80, level = 2, rarity = "Common", color = rgb(225, 180, 40), collection = "SnackPack" },
	{ id = "hat_cupcake", name = "Cupcake Cap", category = "Hat", price = 260, level = 4, rarity = "Epic", style = "cupcake", color = rgb(255, 170, 210), collection = "SnackPack" },
	{ id = "hat_snackstack", name = "Snack Stack", category = "Hat", price = 280, level = 5, rarity = "Epic", style = "snackstack", color = rgb(255, 205, 60), collection = "SnackPack" },
	{ id = "trail_sprinkles", name = "Sprinkles", category = "Trail", price = 220, level = 3, rarity = "Rare", colors = { rgb(255, 120, 180), rgb(120, 220, 255), rgb(255, 230, 90), rgb(150, 240, 140) }, collection = "SnackPack" },
	{ id = "victory_popcorn", name = "Popcorn Pop", category = "Victory", price = 200, level = 2, rarity = "Rare", colors = { rgb(255, 250, 225), rgb(255, 220, 110) }, collection = "SnackPack" },

	-- Team Spirit collection (Phase 9) ------------------------------------------
	{ id = "color_coral", name = "Coral", category = "Color", price = 100, level = 2, rarity = "Common", color = rgb(255, 110, 120), collection = "TeamSpirit" },
	{ id = "accent_skystripe", name = "Sky Stripe", category = "Accent", price = 100, level = 2, rarity = "Common", color = rgb(90, 170, 255), collection = "TeamSpirit" },
	{ id = "hat_visor", name = "Sun Visor", category = "Hat", price = 140, level = 2, rarity = "Common", style = "visor", color = rgb(130, 230, 90), collection = "TeamSpirit" },
	{ id = "hat_pennant", name = "Pennant Cap", category = "Hat", price = 200, level = 3, rarity = "Rare", style = "pennant", color = rgb(90, 170, 255), collection = "TeamSpirit" },
	{ id = "trail_teamcolors", name = "Team Colours", category = "Trail", price = 260, level = 4, rarity = "Rare", colors = { rgb(255, 110, 120), rgb(90, 170, 255), rgb(130, 230, 90), rgb(255, 205, 60) }, collection = "TeamSpirit" },
	{ id = "victory_fireworks", name = "Fireworks", category = "Victory", price = 350, level = 6, rarity = "Epic", colors = { rgb(255, 110, 120), rgb(90, 170, 255), rgb(255, 255, 255) }, collection = "TeamSpirit" },
}

Cosmetics.Defaults = {
	Color = "color_bubblegum",
	Accent = "accent_white",
	Hat = "hat_none",
	Trail = "trail_none",
	Victory = "victory_puff",
}

Cosmetics.RarityColors = {
	Common = rgb(200, 200, 215),
	Rare = rgb(110, 190, 255),
	Epic = rgb(200, 120, 255),
	Legendary = rgb(255, 205, 70),
}

local byId: { [string]: Item } = {}
for _, item in ITEMS do
	assert(byId[item.id] == nil, "duplicate cosmetic id " .. item.id)
	byId[item.id] = item
end

function Cosmetics.get(id: string): Item?
	return byId[id]
end

-- Display name of an item's collection ("Classic" when it has none).
function Cosmetics.collectionName(item: Item): string
	for _, c in Cosmetics.Collections do
		if c.id == (item.collection or "Classic") then
			return c.name
		end
	end
	return "Classic"
end

-- Items in a collection, catalogue order. "Classic" = items with none.
function Cosmetics.byCollection(id: string): { Item }
	local out = {}
	for _, item in ITEMS do
		if (item.collection or "Classic") == id then
			table.insert(out, item)
		end
	end
	return out
end

function Cosmetics.all(): { Item }
	return ITEMS
end

-- Items in a category, cheapest first (keeps catalogue order on ties).
function Cosmetics.byCategory(category: string): { Item }
	local list = {}
	for index, item in ITEMS do
		if item.category == category then
			table.insert(list, { item = item, index = index })
		end
	end
	table.sort(list, function(a, b)
		if a.item.price ~= b.item.price then
			return a.item.price < b.item.price
		end
		return a.index < b.index
	end)
	local out = {}
	for _, entry in list do
		table.insert(out, entry.item)
	end
	return out
end

-- Ids everyone owns from the start.
function Cosmetics.freeIds(): { string }
	local out = {}
	for _, item in ITEMS do
		if item.price == 0 then
			table.insert(out, item.id)
		end
	end
	return out
end

-- Can a player with this level and coins buy the item? Returns ok, reason.
function Cosmetics.canBuy(id: string, owned: { [string]: boolean }, level: number, coins: number): (boolean, string?)
	local item = byId[id]
	if not item then
		return false, "That item doesn't exist."
	end
	if owned[id] then
		return false, "You already own it."
	end
	if level < item.level then
		return false, string.format("Unlocks at level %d.", item.level)
	end
	if coins < item.price then
		return false, "Not enough coins."
	end
	return true, nil
end

return Cosmetics
