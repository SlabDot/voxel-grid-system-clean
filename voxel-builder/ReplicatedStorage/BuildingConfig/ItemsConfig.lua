--[[
	ItemsConfig - Central configuration for all giftable items

	This file controls:
	- Item categories (weapons, tools, hats, accessories)
	- Item rarities with colors
	- Individual item definitions with stats and prices
	- Toolbar slot configuration (slots 4-9)

	Edit values here to add new items without touching game code.
]]

local ItemsConfig = {
	-- ═══════════════════════════════════════════════════════════════════════════
	-- ITEM CATEGORIES
	-- ═══════════════════════════════════════════════════════════════════════════
	categories = {
		{ id = "weapons", name = "Weapons", icon = "⚔", order = 1 },
		{ id = "tools", name = "Tools", icon = "⛏", order = 2 },
		{ id = "hats", name = "Hats", icon = "👒", order = 3 },
		{ id = "accessories", name = "Accessories", icon = "💎", order = 4 },
	},

	-- ═══════════════════════════════════════════════════════════════════════════
	-- RARITY SYSTEM
	-- ═══════════════════════════════════════════════════════════════════════════
	rarities = {
		Common = {
			color = Color3.fromRGB(180, 180, 180),
			glowColor = Color3.fromRGB(150, 150, 150),
			order = 1,
		},
		Uncommon = {
			color = Color3.fromRGB(100, 200, 100),
			glowColor = Color3.fromRGB(80, 180, 80),
			order = 2,
		},
		Rare = {
			color = Color3.fromRGB(50, 150, 255),
			glowColor = Color3.fromRGB(40, 120, 220),
			order = 3,
		},
		Epic = {
			color = Color3.fromRGB(180, 50, 255),
			glowColor = Color3.fromRGB(150, 40, 220),
			order = 4,
		},
		Legendary = {
			color = Color3.fromRGB(255, 200, 50),
			glowColor = Color3.fromRGB(255, 180, 40),
			order = 5,
		},
	},

	-- ═══════════════════════════════════════════════════════════════════════════
	-- TOOLBAR CONFIGURATION
	-- Slots 1-3 are reserved for Build/Delete/Config
	-- Slots 4-9 are for equipped items (weapons/tools)
	-- ═══════════════════════════════════════════════════════════════════════════
	toolbarSlots = { 4, 5, 6, 7, 8, 9 },
	maxToolbarItems = 6, -- How many items can be equipped to toolbar

	-- ═══════════════════════════════════════════════════════════════════════════
	-- ITEM DEFINITIONS
	-- All giftable/purchasable items in the game
	-- ═══════════════════════════════════════════════════════════════════════════
	items = {
		-- ═════════════════════════════════════════════════════════════════════
		-- WEAPONS
		-- ═════════════════════════════════════════════════════════════════════
		wooden_sword = {
			id = "wooden_sword",
			name = "Wooden Sword",
			description = "A simple sword made of wood",
			category = "weapons",
			rarity = "Common",
			icon = "🗡",
			toolbarSlot = true, -- Can equip in slots 4-9
			stats = { damage = 10 },
			price = { coins = 100 },
		},
		stone_sword = {
			id = "stone_sword",
			name = "Stone Sword",
			description = "A sturdy stone blade",
			category = "weapons",
			rarity = "Common",
			icon = "🗡",
			toolbarSlot = true,
			stats = { damage = 15 },
			price = { coins = 200 },
		},
		iron_sword = {
			id = "iron_sword",
			name = "Iron Sword",
			description = "A reliable iron blade",
			category = "weapons",
			rarity = "Uncommon",
			icon = "🗡",
			toolbarSlot = true,
			stats = { damage = 25 },
			price = { coins = 500 },
		},
		diamond_sword = {
			id = "diamond_sword",
			name = "Diamond Sword",
			description = "A legendary diamond blade",
			category = "weapons",
			rarity = "Legendary",
			icon = "⚔",
			toolbarSlot = true,
			stats = { damage = 50 },
			price = { diamonds = 100 },
		},
		basic_gun = {
			id = "basic_gun",
			name = "Pea Shooter",
			description = "A simple ranged weapon",
			category = "weapons",
			rarity = "Common",
			icon = "🔫",
			toolbarSlot = true,
			stats = { damage = 5, range = 50 },
			price = { coins = 200 },
		},
		laser_gun = {
			id = "laser_gun",
			name = "Laser Blaster",
			description = "Pew pew!",
			category = "weapons",
			rarity = "Rare",
			icon = "🔫",
			toolbarSlot = true,
			stats = { damage = 20, range = 100 },
			price = { diamonds = 50 },
		},
		plasma_cannon = {
			id = "plasma_cannon",
			name = "Plasma Cannon",
			description = "High-powered plasma weapon",
			category = "weapons",
			rarity = "Epic",
			icon = "🔫",
			toolbarSlot = true,
			stats = { damage = 40, range = 75, splash = true },
			price = { diamonds = 150 },
		},

		-- ═════════════════════════════════════════════════════════════════════
		-- TOOLS
		-- ═════════════════════════════════════════════════════════════════════
		wooden_pickaxe = {
			id = "wooden_pickaxe",
			name = "Wooden Pickaxe",
			description = "Basic mining tool",
			category = "tools",
			rarity = "Common",
			icon = "⛏",
			toolbarSlot = true,
			stats = { miningSpeed = 1.0 },
			price = nil, -- Reward only
		},
		stone_pickaxe = {
			id = "stone_pickaxe",
			name = "Stone Pickaxe",
			description = "Faster than wood",
			category = "tools",
			rarity = "Common",
			icon = "⛏",
			toolbarSlot = true,
			stats = { miningSpeed = 1.5 },
			price = { coins = 150 },
		},
		iron_pickaxe = {
			id = "iron_pickaxe",
			name = "Iron Pickaxe",
			description = "Durable and fast",
			category = "tools",
			rarity = "Uncommon",
			icon = "⛏",
			toolbarSlot = true,
			stats = { miningSpeed = 2.0 },
			price = { coins = 300 },
		},
		diamond_pickaxe = {
			id = "diamond_pickaxe",
			name = "Diamond Pickaxe",
			description = "The ultimate mining tool",
			category = "tools",
			rarity = "Rare",
			icon = "⛏",
			toolbarSlot = true,
			stats = { miningSpeed = 3.0 },
			price = { diamonds = 75 },
		},
		magic_wand = {
			id = "magic_wand",
			name = "Magic Wand",
			description = "Build with a wave!",
			category = "tools",
			rarity = "Epic",
			icon = "✨",
			toolbarSlot = true,
			stats = { buildSpeedBonus = 0.25 },
			price = { diamonds = 200 },
		},

		-- ═════════════════════════════════════════════════════════════════════
		-- HATS
		-- ═════════════════════════════════════════════════════════════════════
		builder_helmet = {
			id = "builder_helmet",
			name = "Builder's Helmet",
			description = "Safety first!",
			category = "hats",
			rarity = "Common",
			icon = "🪖",
			toolbarSlot = false, -- Character equip only
			stats = { buildSpeedBonus = 0.05 },
			price = { coins = 150 },
		},
		miner_helmet = {
			id = "miner_helmet",
			name = "Miner's Helmet",
			description = "Light up your world",
			category = "hats",
			rarity = "Uncommon",
			icon = "🪖",
			toolbarSlot = false,
			stats = { miningSpeedBonus = 0.10 },
			price = { coins = 400 },
		},
		wizard_hat = {
			id = "wizard_hat",
			name = "Wizard's Hat",
			description = "Feel the magic",
			category = "hats",
			rarity = "Rare",
			icon = "🧙",
			toolbarSlot = false,
			stats = { xpBonus = 0.15 },
			price = { diamonds = 50 },
		},
		crown = {
			id = "crown",
			name = "Royal Crown",
			description = "Rule your kingdom",
			category = "hats",
			rarity = "Legendary",
			icon = "👑",
			toolbarSlot = false,
			stats = { coinBonus = 0.25 },
			price = { robux = 299 },
		},
		party_hat = {
			id = "party_hat",
			name = "Party Hat",
			description = "Celebrate in style!",
			category = "hats",
			rarity = "Epic",
			icon = "🎉",
			toolbarSlot = false,
			stats = { xpBonus = 0.10 },
			price = nil, -- Reward only
		},

		-- ═════════════════════════════════════════════════════════════════════
		-- ACCESSORIES
		-- ═════════════════════════════════════════════════════════════════════
		speed_boots = {
			id = "speed_boots",
			name = "Speed Boots",
			description = "Run faster!",
			category = "accessories",
			rarity = "Rare",
			icon = "👟",
			toolbarSlot = false,
			stats = { speedBonus = 0.10 },
			price = { diamonds = 25 },
		},
		builder_gloves = {
			id = "builder_gloves",
			name = "Builder's Gloves",
			description = "Build with precision",
			category = "accessories",
			rarity = "Uncommon",
			icon = "🧤",
			toolbarSlot = false,
			stats = { buildRangeBonus = 2 },
			price = { coins = 500 },
		},
		lucky_charm = {
			id = "lucky_charm",
			name = "Lucky Charm",
			description = "Feel the luck!",
			category = "accessories",
			rarity = "Epic",
			icon = "🍀",
			toolbarSlot = false,
			stats = { luckBonus = 0.20 },
			price = { diamonds = 100 },
		},
		jetpack = {
			id = "jetpack",
			name = "Jetpack",
			description = "Fly high!",
			category = "accessories",
			rarity = "Legendary",
			icon = "🚀",
			toolbarSlot = false,
			stats = { canFly = true },
			price = { robux = 499 },
		},
		golden_aura = {
			id = "golden_aura",
			name = "Golden Aura",
			description = "Shine bright like gold",
			category = "accessories",
			rarity = "Legendary",
			icon = "✨",
			toolbarSlot = false,
			stats = { coinBonus = 0.15, xpBonus = 0.15 },
			price = nil, -- Reward only
		},
	},
}

-- ═══════════════════════════════════════════════════════════════════════════
-- HELPER FUNCTIONS
-- ═══════════════════════════════════════════════════════════════════════════

-- Get item by ID
function ItemsConfig.getItem(itemId)
	return ItemsConfig.items[itemId]
end

-- Get all items in a category
function ItemsConfig.getItemsByCategory(categoryId)
	local result = {}
	for _, item in pairs(ItemsConfig.items) do
		if item.category == categoryId then
			table.insert(result, item)
		end
	end
	return result
end

-- Get all items with toolbar support (weapons/tools)
function ItemsConfig.getToolbarItems()
	local result = {}
	for _, item in pairs(ItemsConfig.items) do
		if item.toolbarSlot then
			table.insert(result, item)
		end
	end
	return result
end

-- Get all items of a specific rarity
function ItemsConfig.getItemsByRarity(rarity)
	local result = {}
	for _, item in pairs(ItemsConfig.items) do
		if item.rarity == rarity then
			table.insert(result, item)
		end
	end
	return result
end

-- Get rarity data
function ItemsConfig.getRarity(rarity)
	return ItemsConfig.rarities[rarity]
end

-- Get category data
function ItemsConfig.getCategory(categoryId)
	for _, category in ipairs(ItemsConfig.categories) do
		if category.id == categoryId then
			return category
		end
	end
	return nil
end

-- Get all purchasable items (have a price)
function ItemsConfig.getPurchasableItems()
	local result = {}
	for _, item in pairs(ItemsConfig.items) do
		if item.price then
			table.insert(result, item)
		end
	end
	return result
end

-- Get all reward-only items (no price)
function ItemsConfig.getRewardOnlyItems()
	local result = {}
	for _, item in pairs(ItemsConfig.items) do
		if not item.price then
			table.insert(result, item)
		end
	end
	return result
end

-- Check if item can be purchased with coins
function ItemsConfig.canPurchaseWithCoins(itemId)
	local item = ItemsConfig.items[itemId]
	return item and item.price and item.price.coins ~= nil
end

-- Check if item can be purchased with diamonds
function ItemsConfig.canPurchaseWithDiamonds(itemId)
	local item = ItemsConfig.items[itemId]
	return item and item.price and item.price.diamonds ~= nil
end

-- Check if item requires Robux
function ItemsConfig.requiresRobux(itemId)
	local item = ItemsConfig.items[itemId]
	return item and item.price and item.price.robux ~= nil
end

return ItemsConfig
