--[[
	PurchaseHandler - Server-side Robux purchase processing

	Handles Developer Products purchased via MarketplaceService:
	- Currency packs (coins, diamonds)
	- Spin packs
	- Save slot unlocks

	All purchases are validated and granted server-side.
]]

local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Load dependencies
local DataManagerFolder = game:GetService("ServerScriptService"):WaitForChild("DataManager")
local DataStoreCore = require(DataManagerFolder.DataStoreCore)
local PlayerStatsManager = require(DataManagerFolder.PlayerStatsManager)
local PlotSaveManager = require(DataManagerFolder.PlotSaveManager)

-- Load config
local RewardsConfig = require(ReplicatedStorage:WaitForChild("BuildingConfig"):WaitForChild("RewardsConfig"))

-- Track processed receipts to prevent double-granting
local processedReceipts = {}

local PurchaseHandler = {}

-- ============================================================================
-- RECEIPT TRACKING
-- ============================================================================

-- Check if we already processed this receipt
local function isReceiptProcessed(receiptId)
	return processedReceipts[receiptId] == true
end

-- Mark receipt as processed
local function markReceiptProcessed(receiptId)
	processedReceipts[receiptId] = true
end

-- ============================================================================
-- GRANT PRODUCTS
-- ============================================================================

local function grantCurrencyProduct(player, product)
	local granted = false

	if product.coins and product.coins > 0 then
		PlayerStatsManager.addCoins(player, product.coins)
		granted = true
		print("[PurchaseHandler] Granted", product.coins, "coins to", player.Name)
	end

	if product.diamonds and product.diamonds > 0 then
		PlayerStatsManager.addDiamonds(player, product.diamonds)
		granted = true
		print("[PurchaseHandler] Granted", product.diamonds, "diamonds to", player.Name)
	end

	return granted
end

local function grantSpecialProduct(player, product)
	local special = product.special

	if special == "slot3" then
		-- Unlock premium save slot
		local success, data = DataStoreCore.loadPlayerData(player)
		if success and data then
			data = PlotSaveManager.migrateData(data)
			data.hasSlot3 = true
			DataStoreCore.savePlayerData(player, data)
			print("[PurchaseHandler] Unlocked slot 3 for", player.Name)
			return true
		end
		return false
	end

	if special == "spins" then
		-- Grant spins
		local spinsAmount = product.spinsGranted or 10
		local RewardsHandler = require(DataManagerFolder.RewardsHandler)
		RewardsHandler.addSpins(player, spinsAmount)
		print("[PurchaseHandler] Granted", spinsAmount, "spins to", player.Name)
		return true
	end

	warn("[PurchaseHandler] Unknown special product:", special)
	return false
end

-- ============================================================================
-- PROCESS RECEIPT
-- ============================================================================

local function processReceipt(receiptInfo)
	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	if not player then
		-- Player left - we'll retry later
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local receiptId = receiptInfo.PurchaseId

	-- Check if already processed
	if isReceiptProcessed(receiptId) then
		print("[PurchaseHandler] Receipt already processed:", receiptId)
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	-- Find product in config
	local product = RewardsConfig.getRobuxProduct(receiptInfo.ProductId)
	if not product then
		warn("[PurchaseHandler] Unknown product ID:", receiptInfo.ProductId)
		-- Grant anyway to prevent stuck purchase, but log it
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	-- Grant the product
	local granted = false

	if product.special then
		granted = grantSpecialProduct(player, product)
	else
		granted = grantCurrencyProduct(player, product)
	end

	if granted then
		markReceiptProcessed(receiptId)
		print("[PurchaseHandler]", player.Name, "purchased:", product.name or product.id)
		return Enum.ProductPurchaseDecision.PurchaseGranted
	else
		warn("[PurchaseHandler] Failed to grant product:", product.id)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
end

-- ============================================================================
-- IN-GAME CURRENCY PURCHASES
-- ============================================================================

-- Buy an item with in-game currency (coins or diamonds)
function PurchaseHandler.buyCurrencyItem(player, itemId)
	local item = RewardsConfig.getCurrencyItem(itemId)
	if not item then
		return false, "Item not found"
	end

	-- Check player has enough currency
	local stats = PlayerStatsManager.getStats(player)

	local coinCost = item.coins or 0
	local diamondCost = item.diamonds or 0

	if coinCost > 0 and stats.coins < coinCost then
		return false, "Not enough coins! Need " .. coinCost
	end

	if diamondCost > 0 and stats.diamonds < diamondCost then
		return false, "Not enough diamonds! Need " .. diamondCost
	end

	-- Deduct currency
	if coinCost > 0 then
		PlayerStatsManager.addCoins(player, -coinCost)
	end
	if diamondCost > 0 then
		PlayerStatsManager.addDiamonds(player, -diamondCost)
	end

	-- Grant the item
	if item.spinsGranted and item.spinsGranted > 0 then
		local RewardsHandler = require(DataManagerFolder.RewardsHandler)
		RewardsHandler.addSpins(player, item.spinsGranted)
		print("[PurchaseHandler]", player.Name, "bought", item.spinsGranted, "spins for", coinCost, "coins /", diamondCost, "diamonds")
	end

	-- Fire stats update to client
	local Remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local StatsUpdated = Remotes and Remotes:FindFirstChild("StatsUpdated")
	if StatsUpdated then
		StatsUpdated:FireClient(player, PlayerStatsManager.getStats(player))
	end

	return true, "Purchased " .. (item.name or itemId) .. "!"
end

-- ============================================================================
-- FAKE ROBUX PURCHASE (for testing - grants items without real payment)
-- ============================================================================

function PurchaseHandler.fakePurchaseRobuxProduct(player, productStringId)
	print("[PurchaseHandler] Attempting fake purchase for:", productStringId)

	local product = RewardsConfig.getRobuxProductById(productStringId)
	if not product then
		-- Debug: list available products
		print("[PurchaseHandler] Available products:")
		for _, p in ipairs(RewardsConfig.robuxProducts) do
			print("  -", p.id)
		end
		return false, "Product not found: " .. tostring(productStringId)
	end

	-- Grant the product directly (fake purchase for testing)
	local granted = false

	if product.special then
		granted = grantSpecialProduct(player, product)
	else
		granted = grantCurrencyProduct(player, product)
	end

	if granted then
		print("[PurchaseHandler] FAKE PURCHASE:", player.Name, "got", product.name or product.id)

		-- Fire stats update to client
		local Remotes = ReplicatedStorage:FindFirstChild("Remotes")
		local StatsUpdated = Remotes and Remotes:FindFirstChild("StatsUpdated")
		if StatsUpdated then
			StatsUpdated:FireClient(player, PlayerStatsManager.getStats(player))
		end

		return true, "Purchased " .. (product.name or product.id) .. "!"
	else
		return false, "Failed to grant product"
	end
end

-- ============================================================================
-- INITIALIZATION
-- ============================================================================

function PurchaseHandler.init()
	-- Set up receipt processing
	MarketplaceService.ProcessReceipt = processReceipt

	-- Set up remote handlers
	local Remotes = ReplicatedStorage:WaitForChild("Remotes")

	-- BuyCurrencyItem - purchase with in-game currency
	local BuyCurrencyItem = Remotes:FindFirstChild("BuyCurrencyItem")
	if BuyCurrencyItem then
		BuyCurrencyItem.OnServerInvoke = function(player, itemId)
			if type(itemId) ~= "string" then
				return false, "Invalid item ID"
			end
			return PurchaseHandler.buyCurrencyItem(player, itemId)
		end
	end

	-- PromptRobuxPurchase - for now, fake purchase (grants immediately)
	local PromptRobuxPurchase = Remotes:FindFirstChild("PromptRobuxPurchase")
	if PromptRobuxPurchase then
		PromptRobuxPurchase.OnServerInvoke = function(player, productStringId)
			if type(productStringId) ~= "string" then
				return false, "Invalid product ID"
			end
			-- TODO: Replace with real MarketplaceService prompt when product IDs are set
			-- For now, grant directly for testing
			return PurchaseHandler.fakePurchaseRobuxProduct(player, productStringId)
		end
	end

	-- Clean up processed receipts periodically (keep memory clean)
	task.spawn(function()
		while true do
			task.wait(3600) -- Every hour
			local count = 0
			for _ in pairs(processedReceipts) do count = count + 1 end
			if count > 10000 then
				-- Reset if too many (shouldn't happen in normal gameplay)
				processedReceipts = {}
				print("[PurchaseHandler] Reset receipt cache")
			end
		end
	end)

	print("[PurchaseHandler] Initialized!")
end

-- ============================================================================
-- PROMPT HELPERS (for client to call)
-- ============================================================================

-- These are called via remote from client
function PurchaseHandler.promptPurchase(player, productStringId)
	local product = RewardsConfig.getRobuxProductById(productStringId)
	if not product then
		warn("[PurchaseHandler] Product not found:", productStringId)
		return false, "Product not found"
	end

	if product.productId == 0 then
		warn("[PurchaseHandler] Product has no Developer Product ID set:", productStringId)
		return false, "Product not configured"
	end

	-- Prompt the purchase
	local success, err = pcall(function()
		MarketplaceService:PromptProductPurchase(player, product.productId)
	end)

	if not success then
		warn("[PurchaseHandler] Failed to prompt purchase:", err)
		return false, "Purchase failed"
	end

	return true, "Purchase prompted"
end

return PurchaseHandler
