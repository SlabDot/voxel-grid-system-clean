--[[
	RewardsConfig - Central configuration for all rewards, items, and prices

	This file controls:
	- Daily login rewards (7-day cycle)
	- Playtime milestone rewards (12 tiers)
	- Spin wheel prizes and costs
	- Store items (Robux and in-game currency)

	Edit values here to change rewards without touching game code.
]]

local RewardsConfig = {
	-- ═══════════════════════════════════════════════════════════════════════════
	-- DAILY REWARDS (7-day cycle, resets at midnight UTC)
	-- Items are granted in addition to currency rewards
	-- ═══════════════════════════════════════════════════════════════════════════
	daily = {
		resetHourUTC = 0, -- Hour when daily resets (0 = midnight UTC)
		rewards = {
			{ day = 1, coins = 50,  diamonds = 0,  icon = "💰" },
			{ day = 2, coins = 75,  diamonds = 0,  icon = "💰" },
			{ day = 3, coins = 100, diamonds = 0,  icon = "💰" },
			{ day = 4, coins = 150, diamonds = 0,  icon = "⛏", item = "wooden_pickaxe" }, -- Free pickaxe!
			{ day = 5, coins = 200, diamonds = 5,  icon = "💎" },
			{ day = 6, coins = 300, diamonds = 0,  icon = "💰" },
			{ day = 7, coins = 500, diamonds = 25, icon = "🎁", item = "builder_helmet" }, -- Weekly hat reward!
		},
	},

	-- ═══════════════════════════════════════════════════════════════════════════
	-- PLAYTIME REWARDS (12 milestones, tracked per session)
	-- Items are granted in addition to currency rewards
	-- ═══════════════════════════════════════════════════════════════════════════
	playtime = {
		-- Note: totalPlaytime is tracked server-side to prevent exploits
		rewards = {
			{ minutes = 5,   coins = 25,   diamonds = 0,  icon = "💰" },
			{ minutes = 10,  coins = 50,   diamonds = 0,  icon = "💰" },
			{ minutes = 15,  coins = 75,   diamonds = 0,  icon = "💰" },
			{ minutes = 20,  coins = 100,  diamonds = 0,  icon = "💰" },
			{ minutes = 30,  coins = 150,  diamonds = 5,  icon = "🗡", item = "wooden_sword" }, -- 30 min: sword!
			{ minutes = 45,  coins = 200,  diamonds = 0,  icon = "💰" },
			{ minutes = 60,  coins = 300,  diamonds = 10, icon = "💎", item = "stone_pickaxe" }, -- 1 hour: pickaxe
			{ minutes = 90,  coins = 400,  diamonds = 0,  icon = "💰" },
			{ minutes = 120, coins = 500,  diamonds = 15, icon = "👟", item = "speed_boots" }, -- 2 hours: boots!
			{ minutes = 180, coins = 750,  diamonds = 0,  icon = "💰" },
			{ minutes = 240, coins = 1000, diamonds = 25, icon = "🎉", item = "party_hat" }, -- 4 hours: party hat!
			{ minutes = 300, coins = 1500, diamonds = 50, icon = "✨", item = "golden_aura" }, -- 5 hours: legendary!
		},
	},

	-- ═══════════════════════════════════════════════════════════════════════════
	-- SPIN WHEEL CONFIGURATION
	-- Items can be included as additional prizes
	-- ═══════════════════════════════════════════════════════════════════════════
	spins = {
		freeSpinCooldown = 3600, -- Seconds between free spins (1 hour)
		startingSpins = 3, -- Spins given to new players

		-- Prize tiers (chances must add up to 100)
		prizes = {
			{ name = "Common",     chance = 35, coins = 25,   diamonds = 0,   color = Color3.fromRGB(150, 150, 160) },
			{ name = "Uncommon",   chance = 22, coins = 75,   diamonds = 0,   color = Color3.fromRGB(100, 200, 100) },
			{ name = "Tool!",      chance = 10, coins = 50,   diamonds = 0,   color = Color3.fromRGB(120, 100, 80), item = "stone_sword" },
			{ name = "Rare",       chance = 18, coins = 200,  diamonds = 0,   color = Color3.fromRGB(80, 150, 220) },
			{ name = "Epic",       chance = 8,  coins = 500,  diamonds = 5,   color = Color3.fromRGB(180, 80, 220), item = "iron_pickaxe" },
			{ name = "Legendary!", chance = 4,  coins = 1000, diamonds = 25,  color = Color3.fromRGB(255, 180, 50), item = "iron_sword" },
			{ name = "JACKPOT",    chance = 3,  coins = 5000, diamonds = 100, color = Color3.fromRGB(255, 100, 100), item = "diamond_sword" },
		},
	},

	-- ═══════════════════════════════════════════════════════════════════════════
	-- STORE: ROBUX PRODUCTS (Developer Products)
	-- NOTE: productId must be set to actual Roblox Developer Product IDs
	-- ═══════════════════════════════════════════════════════════════════════════
	robuxProducts = {
		-- Currency Packs
		{
			id = "coins_500",
			name = "Coin Starter",
			description = "500 Coins",
			productId = 0, -- TODO: Set actual Developer Product ID
			coins = 500,
			diamonds = 0,
			robux = 49,
			icon = "💰",
		},
		{
			id = "coins_2500",
			name = "Coin Bundle",
			description = "2,500 Coins + 10% bonus",
			productId = 0,
			coins = 2500,
			diamonds = 0,
			robux = 199,
			icon = "💰",
		},
		{
			id = "coins_10000",
			name = "Coin Chest",
			description = "10,000 Coins + 25% bonus",
			productId = 0,
			coins = 10000,
			diamonds = 0,
			robux = 699,
			icon = "💰",
		},
		{
			id = "diamonds_50",
			name = "Diamond Pouch",
			description = "50 Diamonds",
			productId = 0,
			coins = 0,
			diamonds = 50,
			robux = 99,
			icon = "💎",
		},
		{
			id = "diamonds_250",
			name = "Diamond Vault",
			description = "250 Diamonds + 25% bonus",
			productId = 0,
			coins = 0,
			diamonds = 250,
			robux = 449,
			icon = "💎",
		},

		-- Special Items (direct Robux purchase)
		{
			id = "slot3",
			name = "Premium Save Slot",
			description = "Unlock 3rd save slot permanently",
			productId = 0,
			special = "slot3",
			robux = 149,
			icon = "💾",
		},
		{
			id = "spin_pack_10",
			name = "Spin Pack",
			description = "10 Spin Wheel tickets",
			productId = 0,
			special = "spins",
			spinsGranted = 10,
			robux = 79,
			icon = "🎰",
		},
	},

	-- ═══════════════════════════════════════════════════════════════════════════
	-- STORE: IN-GAME CURRENCY ITEMS
	-- Items purchasable with coins or diamonds
	-- ═══════════════════════════════════════════════════════════════════════════
	currencyItems = {
		{
			id = "spin_1",
			name = "Single Spin",
			description = "1 Spin Wheel ticket",
			coins = 100,
			diamonds = 0,
			spinsGranted = 1,
			icon = "🎰",
		},
		{
			id = "spin_5",
			name = "Spin Bundle",
			description = "5 Spin Wheel tickets (10% off)",
			coins = 450,
			diamonds = 0,
			spinsGranted = 5,
			icon = "🎰",
		},
		{
			id = "spin_10",
			name = "Spin Mega Pack",
			description = "10 Spin Wheel tickets",
			coins = 0,
			diamonds = 25,
			spinsGranted = 10,
			icon = "🎰",
		},
	},
}

-- ═══════════════════════════════════════════════════════════════════════════
-- HELPER FUNCTIONS
-- ═══════════════════════════════════════════════════════════════════════════

-- Get daily reward for a specific day (1-7)
function RewardsConfig.getDailyReward(day)
	local rewards = RewardsConfig.daily.rewards
	return rewards[day] or rewards[#rewards]
end

-- Get playtime reward for a specific index (1-12)
function RewardsConfig.getPlaytimeReward(index)
	local rewards = RewardsConfig.playtime.rewards
	return rewards[index]
end

-- Get playtime reward index that matches given minutes
function RewardsConfig.getPlaytimeRewardByMinutes(minutes)
	for i, reward in ipairs(RewardsConfig.playtime.rewards) do
		if reward.minutes == minutes then
			return i, reward
		end
	end
	return nil, nil
end

-- Select a random spin prize based on weighted chances
function RewardsConfig.selectSpinPrize()
	local prizes = RewardsConfig.spins.prizes
	local totalChance = 0
	for _, prize in ipairs(prizes) do
		totalChance = totalChance + prize.chance
	end

	local roll = math.random() * totalChance
	local cumulative = 0

	for i, prize in ipairs(prizes) do
		cumulative = cumulative + prize.chance
		if roll <= cumulative then
			return i, prize
		end
	end

	-- Fallback to last prize
	return #prizes, prizes[#prizes]
end

-- Find a Robux product by ID
function RewardsConfig.getRobuxProduct(productId)
	for _, product in ipairs(RewardsConfig.robuxProducts) do
		if product.productId == productId then
			return product
		end
	end
	return nil
end

-- Find a Robux product by string ID
function RewardsConfig.getRobuxProductById(id)
	for _, product in ipairs(RewardsConfig.robuxProducts) do
		if product.id == id then
			return product
		end
	end
	return nil
end

-- Find a currency item by ID
function RewardsConfig.getCurrencyItem(id)
	for _, item in ipairs(RewardsConfig.currencyItems) do
		if item.id == id then
			return item
		end
	end
	return nil
end

return RewardsConfig
