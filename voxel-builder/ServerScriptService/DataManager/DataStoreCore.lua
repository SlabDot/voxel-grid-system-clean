--[[
	DataStoreCore - Core DataStore Operations
	Handles low-level DataStore access with retry logic and caching
]]

local DataStoreService = game:GetService("DataStoreService")
local ServerStorage = game:GetService("ServerStorage")

-- Load DataStoreMonitor for tracking
local DataStoreMonitor = nil
local function getMonitor()
	if DataStoreMonitor then return DataStoreMonitor end
	local DebugFolder = ServerStorage:FindFirstChild("Debug")
	if DebugFolder then
		local monitorModule = DebugFolder:FindFirstChild("DataStoreMonitor")
		if monitorModule then
			local success, result = pcall(require, monitorModule)
			if success then
				DataStoreMonitor = result
			end
		end
	end
	return DataStoreMonitor
end

local CONFIG = {
	DATA_STORE_NAME = "VoxelBuilderData_v1",
	RETRY_ATTEMPTS = 3,
	RETRY_DELAY = 2,
	CACHE_DURATION = 30, -- Cache player data for 30 seconds
}

-- Get DataStore (will fail in Studio without API access enabled)
local BuildDataStore
local dataStoreEnabled = false

local success, err = pcall(function()
	BuildDataStore = DataStoreService:GetDataStore(CONFIG.DATA_STORE_NAME)
	dataStoreEnabled = true
end)

if not success then
	warn("[DataStoreCore] ==========================================")
	warn("[DataStoreCore] DataStore not available:", err)
	warn("[DataStoreCore] Data will NOT be saved!")
	warn("[DataStoreCore] Enable API Services in Game Settings.")
	warn("[DataStoreCore] ==========================================")
else
	print("[DataStoreCore] DataStore enabled successfully!")
end

-- In-memory cache to reduce DataStore calls
local dataCache = {} -- {userId = {data = ..., timestamp = ...}}

-- Track dirty (unsaved) data for batched saving
local dirtyPlayers = {} -- {userId = true}

local DataStoreCore = {}

--[[
	Generates the DataStore key for a player
]]
function DataStoreCore.getPlayerKey(userId)
	return "player_" .. tostring(userId)
end

--[[
	Checks if DataStore is available
]]
function DataStoreCore.isEnabled()
	return dataStoreEnabled
end

--[[
	Gets the DataStore reference
]]
function DataStoreCore.getDataStore()
	return BuildDataStore
end

--[[
	Loads player data from DataStore with caching
	@param player - Player to load
	@param forceRefresh - Skip cache if true
	@return success, data or errorMessage
]]
function DataStoreCore.loadPlayerData(player, forceRefresh)
	if not dataStoreEnabled then
		return false, "DataStore not available"
	end

	local userId = player.UserId
	local key = DataStoreCore.getPlayerKey(userId)

	-- Check cache first
	if not forceRefresh and dataCache[userId] then
		local cached = dataCache[userId]
		if os.time() - cached.timestamp < CONFIG.CACHE_DURATION then
			local monitor = getMonitor()
			if monitor then
				monitor.recordEvent("cache_hit", player.Name, { source = "loadPlayerData" })
			end
			return true, cached.data
		end
	end

	-- Record cache miss
	local monitor = getMonitor()
	if monitor then
		monitor.recordEvent("cache_miss", player.Name, { source = "loadPlayerData" })
	end

	-- Attempt to load with retries
	for attempt = 1, CONFIG.RETRY_ATTEMPTS do
		local loadSuccess, result = pcall(function()
			return BuildDataStore:GetAsync(key)
		end)

		if loadSuccess then
			-- Update cache
			dataCache[userId] = {
				data = result,
				timestamp = os.time(),
			}

			-- Record successful load
			local loadMonitor = getMonitor()
			if loadMonitor then
				local dataSize = result and loadMonitor.calculateDataSize(result) or 0
				loadMonitor.recordEvent("load", player.Name, {
					bytes = dataSize,
					hasData = result ~= nil,
					attempt = attempt,
				})
			end

			if result then
				print("[DataStoreCore] Loaded data for", player.Name)
				return true, result
			else
				print("[DataStoreCore] No saved data found for", player.Name)
				return true, nil -- No saved data
			end
		else
			warn("[DataStoreCore] Load attempt", attempt, "failed:", result)

			-- Record error on final attempt
			if attempt >= CONFIG.RETRY_ATTEMPTS then
				local errMonitor = getMonitor()
				if errMonitor then
					errMonitor.recordEvent("error", player.Name, {
						operation = "load",
						message = tostring(result),
					})
				end
			end

			if attempt < CONFIG.RETRY_ATTEMPTS then
				task.wait(CONFIG.RETRY_DELAY)
			end
		end
	end

	return false, "Failed to load after " .. CONFIG.RETRY_ATTEMPTS .. " attempts"
end

--[[
	Saves player data to DataStore
	@param player - Player to save
	@param data - Full data table to save
	@return success, errorMessage
]]
function DataStoreCore.savePlayerData(player, data)
	if not dataStoreEnabled then
		warn("[DataStoreCore] savePlayerData FAILED - DataStore not available!")
		return false, "DataStore not available"
	end

	local userId = player.UserId
	local key = DataStoreCore.getPlayerKey(userId)

	-- Calculate data size for monitoring
	local monitor = getMonitor()
	local dataSize = monitor and monitor.calculateDataSize(data) or 0

	print("[DataStoreCore] Saving data for", player.Name, "key:", key, "size:", dataSize, "bytes")

	-- Attempt to save with retries
	for attempt = 1, CONFIG.RETRY_ATTEMPTS do
		local saveSuccess, saveErr = pcall(function()
			BuildDataStore:SetAsync(key, data)
		end)

		if saveSuccess then
			-- Update cache
			dataCache[userId] = {
				data = data,
				timestamp = os.time(),
			}

			-- Record successful save
			if monitor then
				monitor.recordEvent("save", player.Name, {
					bytes = dataSize,
					attempt = attempt,
				})
			end

			print("[DataStoreCore] Save successful for", player.Name)
			return true, nil
		else
			warn("[DataStoreCore] Save attempt", attempt, "failed:", saveErr)

			-- Check for throttle errors
			local errString = tostring(saveErr)
			if string.find(errString, "429") or string.find(errString:lower(), "throttle") then
				if monitor then
					monitor.recordEvent("throttle", player.Name, {
						operation = "save",
						message = errString,
					})
				end
			end

			-- Record error on final attempt
			if attempt >= CONFIG.RETRY_ATTEMPTS then
				if monitor then
					monitor.recordEvent("error", player.Name, {
						operation = "save",
						message = errString,
					})
				end
			end

			if attempt < CONFIG.RETRY_ATTEMPTS then
				task.wait(CONFIG.RETRY_DELAY)
			end
		end
	end

	return false, "Failed to save after " .. CONFIG.RETRY_ATTEMPTS .. " attempts"
end

--[[
	Clears a player's data from DataStore
	@param player - Player whose data to clear
	@return success, errorMessage
]]
function DataStoreCore.clearPlayerData(player)
	if not dataStoreEnabled then
		return false, "DataStore not available"
	end

	local userId = player.UserId
	local key = DataStoreCore.getPlayerKey(userId)

	local clearSuccess, clearErr = pcall(function()
		BuildDataStore:RemoveAsync(key)
	end)

	if clearSuccess then
		-- Clear cache
		dataCache[userId] = nil
		print("[DataStoreCore] Cleared data for", player.Name)
		return true
	else
		warn("[DataStoreCore] Failed to clear data:", clearErr)
		return false, clearErr
	end
end

--[[
	Invalidates the cache for a player
	@param player - Player whose cache to invalidate
]]
function DataStoreCore.invalidateCache(player)
	dataCache[player.UserId] = nil
end

--[[
	Updates cached data without saving to DataStore
	@param player - Player whose cache to update
	@param data - New data to cache
	@param markDirty - If true, mark player as needing save (default: true)
]]
function DataStoreCore.updateCache(player, data, markDirty)
	dataCache[player.UserId] = {
		data = data,
		timestamp = os.time(),
	}

	-- Mark as dirty for batch saving (default true)
	if markDirty ~= false then
		dirtyPlayers[player.UserId] = true
	end
end

--[[
	Marks a player as having unsaved changes
	@param player - Player to mark
]]
function DataStoreCore.markDirty(player)
	dirtyPlayers[player.UserId] = true
end

--[[
	Checks if player has unsaved changes
	@param player - Player to check
	@return boolean
]]
function DataStoreCore.isDirty(player)
	return dirtyPlayers[player.UserId] == true
end

--[[
	Clears dirty flag for a player (call after successful save)
	@param player - Player to clear
]]
function DataStoreCore.clearDirty(player)
	dirtyPlayers[player.UserId] = nil
end

--[[
	Gets cached data for a player (without hitting DataStore)
	@param player - Player to get cache for
	@return data or nil
]]
function DataStoreCore.getCachedData(player)
	local cached = dataCache[player.UserId]
	return cached and cached.data or nil
end

--[[
	Internal: Get cache reference for debugging/monitoring
	@return dataCache table reference
]]
function DataStoreCore._getCache()
	return dataCache
end

-- ============================================================================
-- CLEANUP ON PLAYER LEAVE
-- ============================================================================

local Players = game:GetService("Players")

Players.PlayerRemoving:Connect(function(player)
	local userId = player.UserId

	-- Save dirty data before clearing cache
	if dirtyPlayers[userId] and dataCache[userId] then
		print("[DataStoreCore] Saving dirty data for leaving player:", player.Name)
		DataStoreCore.savePlayerData(player, dataCache[userId].data)
		dirtyPlayers[userId] = nil
	end

	-- Clear cache for leaving player to prevent memory leak
	if dataCache[userId] then
		dataCache[userId] = nil
	end
end)

print("[DataStoreCore] Loaded!")

return DataStoreCore
