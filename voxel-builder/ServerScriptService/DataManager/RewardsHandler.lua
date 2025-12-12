--[[
	RewardsHandler - Server-side rewards management

	Handles:
	- Daily rewards claiming
	- Playtime rewards claiming
	- Spin wheel with server-side prize determination
	- Currency item purchases

	All rewards are validated server-side to prevent exploits.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Load dependencies
local DataManagerFolder = script.Parent
local DataStoreCore = require(DataManagerFolder.DataStoreCore)
local PlayerStatsManager = require(DataManagerFolder.PlayerStatsManager)
local PlotSaveManager = require(DataManagerFolder.PlotSaveManager)

-- InventoryHandler loaded lazily to avoid circular dependency
local InventoryHandler = nil
local function getInventoryHandler()
	if not InventoryHandler then
		InventoryHandler = require(DataManagerFolder.InventoryHandler)
	end
	return InventoryHandler
end

-- Load config
local RewardsConfig = require(ReplicatedStorage:WaitForChild("BuildingConfig"):WaitForChild("RewardsConfig"))

-- Remotes (will be set during init)
local Remotes = nil
local GetRewardData = nil
local ClaimDailyReward = nil
local ClaimPlaytimeReward = nil
local SpinWheel = nil
local BuyCurrencyItem = nil
local RewardDataChanged = nil

-- Track playtime per session
local sessionStartTimes = {}

local RewardsHandler = {}

-- ============================================================================
-- HELPERS
-- ============================================================================

-- Get current UTC timestamp
local function getUTCTime()
	return os.time()
end

-- Get start of current UTC day (midnight)
local function getUTCDayStart()
	local now = os.date("!*t", getUTCTime())
	return os.time({
		year = now.year,
		month = now.month,
		day = now.day,
		hour = RewardsConfig.daily.resetHourUTC or 0,
		min = 0,
		sec = 0,
	})
end

-- Check if two timestamps are on the same UTC day
local function isSameUTCDay(time1, time2)
	local date1 = os.date("!*t", time1)
	local date2 = os.date("!*t", time2)
	return date1.year == date2.year and date1.yday == date2.yday
end

-- Check if time2 is exactly one day after time1
local function isNextDay(time1, time2)
	local date1 = os.date("!*t", time1)
	local date2 = os.date("!*t", time2)

	-- Handle year boundary
	if date2.year == date1.year then
		return date2.yday == date1.yday + 1
	elseif date2.year == date1.year + 1 and date1.yday >= 365 then
		return date2.yday == 1
	end
	return false
end

-- Get player's rewards data (with defaults)
local function getRewardsData(player)
	local success, data = DataStoreCore.loadPlayerData(player)
	if not success or not data then
		data = PlotSaveManager.migrateData(nil)
	else
		data = PlotSaveManager.migrateData(data)
	end

	return data.rewards or {
		dailyStreak = 0,
		lastDailyClaim = 0,
		totalPlaytime = 0,
		claimedPlaytimeRewards = {},
		spins = 3,
		lastFreeSpin = 0,
	}
end

-- Save rewards data
local function saveRewardsData(player, rewards)
	local success, data = DataStoreCore.loadPlayerData(player)
	if not success or not data then
		data = PlotSaveManager.migrateData(nil)
	else
		data = PlotSaveManager.migrateData(data)
	end

	data.rewards = rewards
	DataStoreCore.savePlayerData(player, data)
end

-- Broadcast reward data change to client
local function notifyRewardChange(player, rewards)
	if RewardDataChanged then
		RewardDataChanged:FireClient(player, rewards)
	end
end

-- ============================================================================
-- PLAYTIME TRACKING
-- ============================================================================

function RewardsHandler.startPlaytimeTracking(player)
	sessionStartTimes[player.UserId] = getUTCTime()
end

function RewardsHandler.stopPlaytimeTracking(player)
	local startTime = sessionStartTimes[player.UserId]
	if startTime then
		local sessionDuration = getUTCTime() - startTime
		sessionStartTimes[player.UserId] = nil

		-- Update total playtime in DataStore
		local rewards = getRewardsData(player)
		rewards.totalPlaytime = (rewards.totalPlaytime or 0) + sessionDuration
		saveRewardsData(player, rewards)

		print("[RewardsHandler] Added", sessionDuration, "seconds playtime for", player.Name)
	end
end

-- Get current session + saved playtime
function RewardsHandler.getTotalPlaytime(player)
	local rewards = getRewardsData(player)
	local savedPlaytime = rewards.totalPlaytime or 0

	-- Add current session time
	local startTime = sessionStartTimes[player.UserId]
	if startTime then
		savedPlaytime = savedPlaytime + (getUTCTime() - startTime)
	end

	return savedPlaytime
end

-- ============================================================================
-- DAILY REWARDS
-- ============================================================================

function RewardsHandler.claimDailyReward(player)
	local rewards = getRewardsData(player)
	local now = getUTCTime()
	local lastClaim = rewards.lastDailyClaim or 0

	-- Check if already claimed today
	if lastClaim > 0 and isSameUTCDay(lastClaim, now) then
		return false, "Already claimed today!", rewards
	end

	-- Determine streak
	local newStreak = 1
	if lastClaim > 0 then
		if isNextDay(lastClaim, now) then
			-- Consecutive day - increment streak
			newStreak = math.min((rewards.dailyStreak or 0) + 1, 7)
		else
			-- Streak broken - reset to day 1
			newStreak = 1
		end
	end

	-- Get reward for this day
	local rewardData = RewardsConfig.getDailyReward(newStreak)
	if not rewardData then
		return false, "Invalid reward day", rewards
	end

	-- Grant rewards
	if rewardData.coins and rewardData.coins > 0 then
		PlayerStatsManager.addCoins(player, rewardData.coins)
	end
	if rewardData.diamonds and rewardData.diamonds > 0 then
		PlayerStatsManager.addDiamonds(player, rewardData.diamonds)
	end

	-- Grant item if present
	if rewardData.item then
		local invHandler = getInventoryHandler()
		if invHandler then
			invHandler.grantItem(player, rewardData.item, 1)
		end
	end

	-- Update tracking
	rewards.dailyStreak = newStreak
	rewards.lastDailyClaim = now
	saveRewardsData(player, rewards)

	-- Notify client
	notifyRewardChange(player, rewards)

	print("[RewardsHandler]", player.Name, "claimed Day", newStreak, "reward:", rewardData.coins, "coins,", rewardData.diamonds, "diamonds", rewardData.item and ("+ " .. rewardData.item) or "")

	return true, "Claimed Day " .. newStreak .. " reward!", rewards, rewardData
end

-- ============================================================================
-- PLAYTIME REWARDS
-- ============================================================================

function RewardsHandler.claimPlaytimeReward(player, rewardIndex)
	local rewards = getRewardsData(player)
	local totalPlaytime = RewardsHandler.getTotalPlaytime(player)
	local playtimeMinutes = math.floor(totalPlaytime / 60)

	-- Validate index
	local rewardData = RewardsConfig.getPlaytimeReward(rewardIndex)
	if not rewardData then
		return false, "Invalid reward index", rewards
	end

	-- Check if already claimed
	if rewards.claimedPlaytimeRewards[tostring(rewardIndex)] then
		return false, "Already claimed!", rewards
	end

	-- Check if enough playtime
	if playtimeMinutes < rewardData.minutes then
		local remaining = rewardData.minutes - playtimeMinutes
		return false, "Need " .. remaining .. " more minutes!", rewards
	end

	-- Grant rewards
	if rewardData.coins and rewardData.coins > 0 then
		PlayerStatsManager.addCoins(player, rewardData.coins)
	end
	if rewardData.diamonds and rewardData.diamonds > 0 then
		PlayerStatsManager.addDiamonds(player, rewardData.diamonds)
	end

	-- Grant item if present
	if rewardData.item then
		local invHandler = getInventoryHandler()
		if invHandler then
			invHandler.grantItem(player, rewardData.item, 1)
		end
	end

	-- Mark as claimed
	rewards.claimedPlaytimeRewards[tostring(rewardIndex)] = true
	-- Also update totalPlaytime to include current session
	rewards.totalPlaytime = totalPlaytime
	saveRewardsData(player, rewards)

	-- Notify client
	notifyRewardChange(player, rewards)

	print("[RewardsHandler]", player.Name, "claimed playtime reward", rewardIndex, ":", rewardData.coins, "coins,", rewardData.diamonds, "diamonds", rewardData.item and ("+ " .. rewardData.item) or "")

	return true, "Claimed playtime reward!", rewards, rewardData
end

-- ============================================================================
-- SPIN WHEEL
-- ============================================================================

function RewardsHandler.spinWheel(player, useFree)
	local rewards = getRewardsData(player)
	local now = getUTCTime()

	-- Check if using free spin
	if useFree then
		local lastFree = rewards.lastFreeSpin or 0
		local cooldown = RewardsConfig.spins.freeSpinCooldown or 3600
		local timeSince = now - lastFree

		if timeSince < cooldown then
			local remaining = cooldown - timeSince
			return false, "Free spin available in " .. math.ceil(remaining / 60) .. " minutes", rewards
		end

		-- Use free spin
		rewards.lastFreeSpin = now
	else
		-- Use paid spin
		if (rewards.spins or 0) < 1 then
			return false, "No spins available!", rewards
		end
		rewards.spins = rewards.spins - 1
	end

	-- Select prize (server-side RNG)
	local prizeIndex, prize = RewardsConfig.selectSpinPrize()

	-- Grant prize
	if prize.coins and prize.coins > 0 then
		PlayerStatsManager.addCoins(player, prize.coins)
	end
	if prize.diamonds and prize.diamonds > 0 then
		PlayerStatsManager.addDiamonds(player, prize.diamonds)
	end

	-- Grant item if present
	if prize.item then
		local invHandler = getInventoryHandler()
		if invHandler then
			invHandler.grantItem(player, prize.item, 1)
		end
	end

	-- Save
	saveRewardsData(player, rewards)

	-- Notify client
	notifyRewardChange(player, rewards)

	print("[RewardsHandler]", player.Name, "spun wheel and won", prize.name, ":", prize.coins, "coins,", prize.diamonds, "diamonds", prize.item and ("+ " .. prize.item) or "")

	return true, "You won " .. prize.name .. "!", rewards, prizeIndex, prize
end

function RewardsHandler.addSpins(player, amount)
	local rewards = getRewardsData(player)
	rewards.spins = (rewards.spins or 0) + amount
	saveRewardsData(player, rewards)
	notifyRewardChange(player, rewards)
	return true, rewards
end

-- ============================================================================
-- CURRENCY ITEM PURCHASE
-- ============================================================================

function RewardsHandler.buyCurrencyItem(player, itemId)
	local item = RewardsConfig.getCurrencyItem(itemId)
	if not item then
		return false, "Item not found"
	end

	-- Get player stats
	local stats = PlayerStatsManager.getStats(player)

	-- Check if player can afford
	local coinCost = item.coins or 0
	local diamondCost = item.diamonds or 0

	if coinCost > 0 and stats.coins < coinCost then
		return false, "Not enough coins!"
	end
	if diamondCost > 0 and stats.diamonds < diamondCost then
		return false, "Not enough diamonds!"
	end

	-- Deduct currency
	if coinCost > 0 then
		PlayerStatsManager.addCoins(player, -coinCost)
	end
	if diamondCost > 0 then
		PlayerStatsManager.addDiamonds(player, -diamondCost)
	end

	-- Grant item benefits
	if item.spinsGranted and item.spinsGranted > 0 then
		RewardsHandler.addSpins(player, item.spinsGranted)
	end

	print("[RewardsHandler]", player.Name, "purchased", item.name, "for", coinCost, "coins,", diamondCost, "diamonds")

	return true, "Purchased " .. item.name .. "!"
end

-- ============================================================================
-- REMOTE HANDLERS
-- ============================================================================

function RewardsHandler.init()
	Remotes = ReplicatedStorage:WaitForChild("Remotes")

	-- Get or create remotes
	GetRewardData = Remotes:FindFirstChild("GetRewardData")
	ClaimDailyReward = Remotes:FindFirstChild("ClaimDailyReward")
	ClaimPlaytimeReward = Remotes:FindFirstChild("ClaimPlaytimeReward")
	SpinWheel = Remotes:FindFirstChild("SpinWheel")
	BuyCurrencyItem = Remotes:FindFirstChild("BuyCurrencyItem")
	RewardDataChanged = Remotes:FindFirstChild("RewardDataChanged")

	-- GetRewardData
	if GetRewardData then
		GetRewardData.OnServerInvoke = function(player)
			local rewards = getRewardsData(player)
			-- Include current session playtime
			local totalPlaytime = RewardsHandler.getTotalPlaytime(player)
			rewards.totalPlaytime = totalPlaytime
			return rewards
		end
	end

	-- ClaimDailyReward
	if ClaimDailyReward then
		ClaimDailyReward.OnServerInvoke = function(player)
			return RewardsHandler.claimDailyReward(player)
		end
	end

	-- ClaimPlaytimeReward
	if ClaimPlaytimeReward then
		ClaimPlaytimeReward.OnServerInvoke = function(player, rewardIndex)
			if type(rewardIndex) ~= "number" then
				return false, "Invalid index"
			end
			return RewardsHandler.claimPlaytimeReward(player, rewardIndex)
		end
	end

	-- SpinWheel
	if SpinWheel then
		SpinWheel.OnServerInvoke = function(player, useFree)
			return RewardsHandler.spinWheel(player, useFree == true)
		end
	end

	-- BuyCurrencyItem
	if BuyCurrencyItem then
		BuyCurrencyItem.OnServerInvoke = function(player, itemId)
			if type(itemId) ~= "string" then
				return false, "Invalid item ID"
			end
			return RewardsHandler.buyCurrencyItem(player, itemId)
		end
	end

	-- Player join/leave for playtime tracking
	Players.PlayerAdded:Connect(function(player)
		RewardsHandler.startPlaytimeTracking(player)
	end)

	Players.PlayerRemoving:Connect(function(player)
		RewardsHandler.stopPlaytimeTracking(player)
	end)

	-- Track already-connected players
	for _, player in ipairs(Players:GetPlayers()) do
		RewardsHandler.startPlaytimeTracking(player)
	end

	print("[RewardsHandler] Initialized!")
end

return RewardsHandler
