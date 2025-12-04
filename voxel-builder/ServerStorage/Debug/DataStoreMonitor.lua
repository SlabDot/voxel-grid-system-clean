--[[
	DataStoreMonitor - Centralized monitoring for all DataStore operations
	Provides event hooks, statistics tracking, and client broadcasting
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataStoreMonitor = {}

-- Configuration
local CONFIG = {
	MAX_EVENTS = 100,          -- Circular buffer size
	BROADCAST_ENABLED = true,  -- Send events to clients
	THROTTLE_THRESHOLD = 60,   -- Requests per minute before warning
}

-- Statistics
local stats = {
	saveCount = 0,
	loadCount = 0,
	cacheHits = 0,
	cacheMisses = 0,
	throttleWarnings = 0,
	totalBytesSaved = 0,
	lastSaveTime = 0,
	lastLoadTime = 0,
	requestsThisMinute = 0,
	minuteStartTime = os.time(),
}

-- Memory tracking - references to tables we want to monitor
local memoryTrackers = {}
-- Format: { name = "dataCache", getSize = function() return tableSize end }

-- Player count tracking
local playerCount = 0

-- Circular event buffer
local events = {}
local eventIndex = 0

-- Client listeners (admin only)
local listeners = {} -- { [player] = true }

-- Remote references (set during initialization)
local DebugDataStoreEvent = nil
local DebugGetDataStoreStats = nil

--[[
	Initialize the monitor with remote references
]]
function DataStoreMonitor.initialize()
	local remotesFolder = ReplicatedStorage:WaitForChild("Remotes", 10)
	if remotesFolder then
		DebugDataStoreEvent = remotesFolder:FindFirstChild("DebugDataStoreEvent")
		DebugGetDataStoreStats = remotesFolder:FindFirstChild("DebugGetDataStoreStats")

		-- Set up the stats request handler
		if DebugGetDataStoreStats then
			DebugGetDataStoreStats.OnServerInvoke = function(player)
				return DataStoreMonitor.getStats(), DataStoreMonitor.getRecentEvents(50)
			end
		end
	end

	-- Reset requests counter every minute
	task.spawn(function()
		while true do
			task.wait(60)
			stats.requestsThisMinute = 0
			stats.minuteStartTime = os.time()
		end
	end)

	print("[DataStoreMonitor] Initialized!")
end

--[[
	Add a listener (admin player who wants real-time updates)
]]
function DataStoreMonitor.addListener(player)
	listeners[player] = true
end

--[[
	Remove a listener
]]
function DataStoreMonitor.removeListener(player)
	listeners[player] = nil
end

--[[
	Check if player is a listener
]]
function DataStoreMonitor.isListener(player)
	return listeners[player] == true
end

--[[
	Record an event and broadcast to listeners
	@param eventType - "save", "load", "cache_hit", "cache_miss", "throttle", "error"
	@param playerName - Name of the player involved
	@param details - Additional details (data size, error message, etc.)
]]
function DataStoreMonitor.recordEvent(eventType, playerName, details)
	local event = {
		type = eventType,
		player = playerName,
		details = details or {},
		timestamp = os.time(),
		formattedTime = os.date("%H:%M:%S"),
	}

	-- Update circular buffer
	eventIndex = (eventIndex % CONFIG.MAX_EVENTS) + 1
	events[eventIndex] = event

	-- Update statistics
	stats.requestsThisMinute = stats.requestsThisMinute + 1

	if eventType == "save" then
		stats.saveCount = stats.saveCount + 1
		stats.lastSaveTime = os.time()
		if details.bytes then
			stats.totalBytesSaved = stats.totalBytesSaved + details.bytes
		end
	elseif eventType == "load" then
		stats.loadCount = stats.loadCount + 1
		stats.lastLoadTime = os.time()
	elseif eventType == "cache_hit" then
		stats.cacheHits = stats.cacheHits + 1
	elseif eventType == "cache_miss" then
		stats.cacheMisses = stats.cacheMisses + 1
	elseif eventType == "throttle" then
		stats.throttleWarnings = stats.throttleWarnings + 1
	end

	-- Check throttle threshold
	if stats.requestsThisMinute >= CONFIG.THROTTLE_THRESHOLD then
		if eventType ~= "throttle" then
			DataStoreMonitor.recordEvent("throttle", "SYSTEM", {
				message = "High request rate: " .. stats.requestsThisMinute .. "/min"
			})
		end
	end

	-- Broadcast to listeners
	if CONFIG.BROADCAST_ENABLED and DebugDataStoreEvent then
		for player, _ in pairs(listeners) do
			if player and player.Parent then
				pcall(function()
					DebugDataStoreEvent:FireClient(player, event)
				end)
			else
				listeners[player] = nil
			end
		end
	end

	-- Console log (for debugging)
	local logMessage = string.format("[DataStoreMonitor] [%s] %s - %s",
		event.formattedTime,
		eventType:upper(),
		playerName
	)
	if details.bytes then
		logMessage = logMessage .. " (" .. details.bytes .. " bytes)"
	end
	if details.message then
		logMessage = logMessage .. " - " .. details.message
	end

	if eventType == "error" or eventType == "throttle" then
		warn(logMessage)
	else
		print(logMessage)
	end
end

--[[
	Get current statistics
]]
function DataStoreMonitor.getStats()
	local totalCacheRequests = stats.cacheHits + stats.cacheMisses
	local cacheHitRate = totalCacheRequests > 0
		and math.floor((stats.cacheHits / totalCacheRequests) * 100)
		or 0

	return {
		saveCount = stats.saveCount,
		loadCount = stats.loadCount,
		cacheHits = stats.cacheHits,
		cacheMisses = stats.cacheMisses,
		cacheHitRate = cacheHitRate,
		throttleWarnings = stats.throttleWarnings,
		totalBytesSaved = stats.totalBytesSaved,
		lastSaveTime = stats.lastSaveTime,
		lastLoadTime = stats.lastLoadTime,
		requestsThisMinute = stats.requestsThisMinute,
		playerCount = playerCount,
		memoryStats = DataStoreMonitor.getMemoryStats(),
	}
end

--[[
	Get recent events (most recent first)
	@param count - Number of events to return (default 50)
]]
function DataStoreMonitor.getRecentEvents(count)
	count = count or 50
	local result = {}

	-- Read from circular buffer in reverse order
	local currentIndex = eventIndex
	for i = 1, math.min(count, #events) do
		local event = events[currentIndex]
		if event then
			table.insert(result, event)
		end
		currentIndex = currentIndex - 1
		if currentIndex < 1 then
			currentIndex = CONFIG.MAX_EVENTS
		end
	end

	return result
end

--[[
	Calculate data size in bytes
	@param data - Table to measure
	@return number - Size in bytes
]]
function DataStoreMonitor.calculateDataSize(data)
	if not data then return 0 end

	local success, encoded = pcall(function()
		return HttpService:JSONEncode(data)
	end)

	if success and encoded then
		return #encoded
	end
	return 0
end

--[[
	Reset all statistics (for testing)
]]
function DataStoreMonitor.resetStats()
	stats.saveCount = 0
	stats.loadCount = 0
	stats.cacheHits = 0
	stats.cacheMisses = 0
	stats.throttleWarnings = 0
	stats.totalBytesSaved = 0
	stats.requestsThisMinute = 0
	events = {}
	eventIndex = 0

	DataStoreMonitor.recordEvent("info", "SYSTEM", { message = "Stats reset" })
end

-- ============================================================================
-- MEMORY TRACKING
-- ============================================================================

--[[
	Register a table to be tracked for memory monitoring
	@param name - Display name for this tracker
	@param getSizeFunc - Function that returns the current size/count
]]
function DataStoreMonitor.registerMemoryTracker(name, getSizeFunc)
	memoryTrackers[name] = getSizeFunc
	print("[DataStoreMonitor] Registered memory tracker:", name)
end

--[[
	Remove a memory tracker
]]
function DataStoreMonitor.unregisterMemoryTracker(name)
	memoryTrackers[name] = nil
end

--[[
	Get all memory stats
	@return table of { name = size }
]]
function DataStoreMonitor.getMemoryStats()
	local memStats = {}

	for name, getSizeFunc in pairs(memoryTrackers) do
		local success, size = pcall(getSizeFunc)
		if success then
			memStats[name] = size
		else
			memStats[name] = -1 -- Error indicator
		end
	end

	-- Add player count
	memStats["Players"] = playerCount

	return memStats
end

--[[
	Update player count
]]
function DataStoreMonitor.setPlayerCount(count)
	playerCount = count
end

-- ============================================================================
-- PLAYER TRACKING
-- ============================================================================

-- Track player count changes
Players.PlayerAdded:Connect(function(player)
	playerCount = #Players:GetPlayers()
	DataStoreMonitor.recordEvent("info", player.Name, { message = "Player joined", playerCount = playerCount })
end)

-- Clean up listeners when players leave
Players.PlayerRemoving:Connect(function(player)
	listeners[player] = nil
	-- Delay slightly to get accurate count after removal
	task.defer(function()
		playerCount = #Players:GetPlayers()
		DataStoreMonitor.recordEvent("info", player.Name, { message = "Player left", playerCount = playerCount })
	end)
end)

-- Initialize player count
playerCount = #Players:GetPlayers()

return DataStoreMonitor
