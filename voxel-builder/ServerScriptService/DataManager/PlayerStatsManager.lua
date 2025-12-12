--[[
	PlayerStatsManager - Manages Player Statistics
	Handles Coins, Diamonds, Likes, Wins for players
]]

local DataManagerFolder = script.Parent
local DataStoreCore = require(DataManagerFolder.DataStoreCore)

local DEFAULT_STATS = {
	coins = 0,
	diamonds = 0,
	likes = 0,
	wins = 0,
}

local PlayerStatsManager = {}

--[[
	Gets the default stats table
]]
function PlayerStatsManager.getDefaultStats()
	return {
		coins = DEFAULT_STATS.coins,
		diamonds = DEFAULT_STATS.diamonds,
		likes = DEFAULT_STATS.likes,
		wins = DEFAULT_STATS.wins,
	}
end

--[[
	Ensures player data has stats field (v2 -> v4 migration)
	@param data - Player data table
	@return data with stats field
]]
function PlayerStatsManager.ensureStats(data)
	if not data then
		data = { version = 4, plotPermissions = {} }
	end

	if not data.stats then
		data.stats = PlayerStatsManager.getDefaultStats()
	end

	-- Ensure all stat fields exist
	data.stats.coins = data.stats.coins or 0
	data.stats.diamonds = data.stats.diamonds or 0
	data.stats.likes = data.stats.likes or 0
	data.stats.wins = data.stats.wins or 0

	-- Ensure plotPermissions exists (v4)
	if not data.plotPermissions then
		data.plotPermissions = {}
	end

	-- Update version to v4
	if data.version ~= 4 then
		data.version = 4
	end

	return data
end

--[[
	Gets a player's stats (uses cache for speed)
	@param player - Player to get stats for
	@return stats table or nil
]]
function PlayerStatsManager.getStats(player)
	-- Try cache first for speed
	local data = DataStoreCore.getCachedData(player)
	if not data then
		local success
		success, data = DataStoreCore.loadPlayerData(player)
		if not success then
			return PlayerStatsManager.getDefaultStats()
		end
	end

	data = PlayerStatsManager.ensureStats(data)
	return data.stats
end

--[[
	Sets a player's full stats
	@param player - Player to update
	@param stats - Stats table
	@return success, errorMessage
]]
function PlayerStatsManager.setStats(player, stats)
	local success, data = DataStoreCore.loadPlayerData(player)
	if not success then
		data = { version = 4, plotPermissions = {} }
	end

	data = PlayerStatsManager.ensureStats(data)
	data.stats = stats

	return DataStoreCore.savePlayerData(player, data)
end

--[[
	Adds coins to a player (cache-only, saved on manual save or leave)
	@param player - Player to update
	@param amount - Amount to add (can be negative)
	@return success, newAmount
]]
function PlayerStatsManager.addCoins(player, amount)
	-- Try to use cached data first for speed
	local data = DataStoreCore.getCachedData(player)
	if not data then
		local success
		success, data = DataStoreCore.loadPlayerData(player)
		if not success then
			data = { version = 4, plotPermissions = {} }
		end
	end

	data = PlayerStatsManager.ensureStats(data)
	data.stats.coins = math.max(0, (data.stats.coins or 0) + amount)

	-- Update cache only (no immediate DataStore save)
	DataStoreCore.updateCache(player, data)

	print("[PlayerStatsManager] Added", amount, "coins to", player.Name, "- Total:", data.stats.coins)

	-- Update leaderboard
	if _G.LeaderboardManager then
		_G.LeaderboardManager.setCoins(player, data.stats.coins)
	end

	return true, data.stats.coins
end

--[[
	Adds diamonds to a player (cache-only, saved on manual save or leave)
	@param player - Player to update
	@param amount - Amount to add (can be negative)
	@return success, newAmount
]]
function PlayerStatsManager.addDiamonds(player, amount)
	-- Try to use cached data first for speed
	local data = DataStoreCore.getCachedData(player)
	if not data then
		local success
		success, data = DataStoreCore.loadPlayerData(player)
		if not success then
			data = { version = 4, plotPermissions = {} }
		end
	end

	data = PlayerStatsManager.ensureStats(data)
	data.stats.diamonds = math.max(0, (data.stats.diamonds or 0) + amount)

	-- Update cache only (no immediate DataStore save)
	DataStoreCore.updateCache(player, data)

	print("[PlayerStatsManager] Added", amount, "diamonds to", player.Name, "- Total:", data.stats.diamonds)
	return true, data.stats.diamonds
end

--[[
	Adds a like to a player
	@param player - Player to update
	@return success, newAmount
]]
function PlayerStatsManager.addLike(player)
	local success, data = DataStoreCore.loadPlayerData(player)
	if not success then
		data = { version = 4, plotPermissions = {} }
	end

	data = PlayerStatsManager.ensureStats(data)
	data.stats.likes = (data.stats.likes or 0) + 1

	local saveSuccess, saveErr = DataStoreCore.savePlayerData(player, data)
	if saveSuccess then
		print("[PlayerStatsManager] Added like to", player.Name, "- Total:", data.stats.likes)
		return true, data.stats.likes
	else
		return false, saveErr
	end
end

--[[
	Adds a win to a player
	@param player - Player to update
	@return success, newAmount
]]
function PlayerStatsManager.addWin(player)
	local success, data = DataStoreCore.loadPlayerData(player)
	if not success then
		data = { version = 4, plotPermissions = {} }
	end

	data = PlayerStatsManager.ensureStats(data)
	data.stats.wins = (data.stats.wins or 0) + 1

	local saveSuccess, saveErr = DataStoreCore.savePlayerData(player, data)
	if saveSuccess then
		print("[PlayerStatsManager] Added win to", player.Name, "- Total:", data.stats.wins)

		-- Update leaderboard
		if _G.LeaderboardManager then
			_G.LeaderboardManager.setWins(player, data.stats.wins)
		end

		return true, data.stats.wins
	else
		return false, saveErr
	end
end

--[[
	Gets a specific stat value
	@param player - Player to check
	@param statName - Name of stat (coins, diamonds, likes, wins)
	@return value
]]
function PlayerStatsManager.getStat(player, statName)
	local stats = PlayerStatsManager.getStats(player)
	return stats[statName] or 0
end

-- ============================================================================
-- LIKES GIVEN TRACKING (Persistent)
-- ============================================================================

--[[
	Checks if a player has already liked a target player
	@param player - Player who might have given a like
	@param targetUserId - UserId of the player who received the like
	@return boolean
]]
function PlayerStatsManager.hasLiked(player, targetUserId)
	-- Force refresh from DataStore to get latest data (skip cache)
	local success, data = DataStoreCore.loadPlayerData(player, true)

	print("[PlayerStatsManager] hasLiked check for", player.Name, "-> target:", targetUserId)
	print("[PlayerStatsManager] Load success:", success, "Data exists:", data ~= nil)

	if not success then
		warn("[PlayerStatsManager] Failed to load data for hasLiked check")
		return false
	end

	if not data then
		print("[PlayerStatsManager] No data found, player hasn't liked anyone")
		return false
	end

	if not data.likesGiven then
		print("[PlayerStatsManager] No likesGiven field in data")
		return false
	end

	local hasLiked = data.likesGiven[tostring(targetUserId)] == true
	print("[PlayerStatsManager] Has liked result:", hasLiked, "likesGiven:", data.likesGiven)
	return hasLiked
end

--[[
	Records that a player has liked a target player (persistent)
	@param player - Player giving the like
	@param targetUserId - UserId of the player receiving the like
	@return success
]]
function PlayerStatsManager.recordLikeGiven(player, targetUserId)
	print("[PlayerStatsManager] Recording like from", player.Name, "to user:", targetUserId)

	-- Force refresh to get latest data
	local success, data = DataStoreCore.loadPlayerData(player, true)

	if not success then
		warn("[PlayerStatsManager] Failed to load data for recordLikeGiven, creating new")
		data = { version = 4, plotPermissions = {} }
	elseif not data then
		print("[PlayerStatsManager] No existing data, creating new")
		data = { version = 4, plotPermissions = {} }
	end

	data = PlayerStatsManager.ensureStats(data)
	data.likesGiven = data.likesGiven or {}
	data.likesGiven[tostring(targetUserId)] = true

	print("[PlayerStatsManager] Saving likesGiven:", data.likesGiven)

	local saveSuccess, saveErr = DataStoreCore.savePlayerData(player, data)
	if saveSuccess then
		print("[PlayerStatsManager] Successfully saved like record for", player.Name)
	else
		warn("[PlayerStatsManager] FAILED to save like record:", saveErr)
	end

	return saveSuccess
end

print("[PlayerStatsManager] Loaded!")

return PlayerStatsManager
