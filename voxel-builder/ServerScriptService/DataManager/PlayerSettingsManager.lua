--[[
	PlayerSettingsManager - Manages player settings persistence

	Settings are stored in the player's data alongside other data.
	Settings include:
	- musicVolume (0-100)
	- sfxVolume (0-100)
	- vfxEnabled (boolean)
	- lowQualityMode (boolean)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerSettingsManager = {}

-- Default settings for new players
PlayerSettingsManager.DEFAULTS = {
	musicVolume = 100,
	sfxVolume = 100,
	vfxEnabled = true,
	lowQualityMode = false,
}

-- Valid setting keys and their types
local SETTING_TYPES = {
	musicVolume = "number",
	sfxVolume = "number",
	vfxEnabled = "boolean",
	lowQualityMode = "boolean",
}

-- Reference to DataStoreCore (set during init)
local DataStoreCore = nil
local Remotes = nil

-- In-memory cache of player settings (saved to DataStore on leave)
local settingsCache = {}

-- ============================================================================
-- INITIALIZATION
-- ============================================================================

function PlayerSettingsManager.init(dataStoreCore)
	DataStoreCore = dataStoreCore

	-- Wait for remotes
	Remotes = ReplicatedStorage:WaitForChild("Remotes", 10)
	if not Remotes then
		warn("[PlayerSettingsManager] Remotes folder not found!")
		return
	end

	-- Set up remote handlers
	local GetPlayerSettings = Remotes:FindFirstChild("GetPlayerSettings")
	local UpdatePlayerSetting = Remotes:FindFirstChild("UpdatePlayerSetting")

	if GetPlayerSettings then
		GetPlayerSettings.OnServerInvoke = function(player)
			return PlayerSettingsManager.getSettings(player)
		end
	end

	if UpdatePlayerSetting then
		UpdatePlayerSetting.OnServerInvoke = function(player, settingKey, value)
			-- Handle bulk update when settingKey is "all"
			if settingKey == "all" and type(value) == "table" then
				return PlayerSettingsManager.updateSettings(player, value)
			end
			return PlayerSettingsManager.updateSetting(player, settingKey, value)
		end
	end

	-- Create SendPlayerSettings remote if it doesn't exist (for client to send on leave)
	local SendPlayerSettings = Remotes:FindFirstChild("SendPlayerSettings")
	if not SendPlayerSettings then
		SendPlayerSettings = Instance.new("RemoteEvent")
		SendPlayerSettings.Name = "SendPlayerSettings"
		SendPlayerSettings.Parent = Remotes
	end

	SendPlayerSettings.OnServerEvent:Connect(function(player, settingsTable)
		if type(settingsTable) ~= "table" then return end
		-- Cache settings in memory (will be saved on player leave)
		PlayerSettingsManager.cacheSettings(player, settingsTable)
	end)

	-- Save cached settings when player leaves
	game:GetService("Players").PlayerRemoving:Connect(function(player)
		PlayerSettingsManager.saveOnLeave(player)
	end)

	print("[PlayerSettingsManager] Initialized!")
end

-- ============================================================================
-- GET SETTINGS
-- ============================================================================

--[[
	Gets all settings for a player
	@param player - The player
	@return table - Settings table with all values
]]
function PlayerSettingsManager.getSettings(player)
	if not DataStoreCore then
		warn("[PlayerSettingsManager] DataStoreCore not initialized")
		return PlayerSettingsManager.DEFAULTS
	end

	local success, data = DataStoreCore.loadPlayerData(player)
	if not success or not data then
		return PlayerSettingsManager.DEFAULTS
	end

	-- Get settings from data, falling back to defaults
	local settings = data.settings or {}
	local result = {}

	for key, defaultValue in pairs(PlayerSettingsManager.DEFAULTS) do
		if settings[key] ~= nil then
			result[key] = settings[key]
		else
			result[key] = defaultValue
		end
	end

	return result
end

-- ============================================================================
-- UPDATE SETTING
-- ============================================================================

--[[
	Updates a single setting for a player
	@param player - The player
	@param settingKey - The setting key to update
	@param value - The new value
	@return boolean, string - Success and optional error message
]]
function PlayerSettingsManager.updateSetting(player, settingKey, value)
	-- Validate setting key
	if not SETTING_TYPES[settingKey] then
		return false, "Invalid setting key: " .. tostring(settingKey)
	end

	-- Validate value type
	local expectedType = SETTING_TYPES[settingKey]
	if type(value) ~= expectedType then
		return false, "Invalid value type. Expected " .. expectedType .. ", got " .. type(value)
	end

	-- Validate numeric ranges
	if settingKey == "musicVolume" or settingKey == "sfxVolume" then
		value = math.clamp(value, 0, 100)
	end

	if not DataStoreCore then
		warn("[PlayerSettingsManager] DataStoreCore not initialized")
		return false, "DataStore not available"
	end

	-- Load current data
	local success, data = DataStoreCore.loadPlayerData(player)
	if not success then
		return false, "Failed to load player data"
	end

	-- Initialize settings table if needed
	data = data or {}
	data.settings = data.settings or {}

	-- Update the setting
	data.settings[settingKey] = value

	-- Save back to DataStore
	local saveSuccess = DataStoreCore.savePlayerData(player, data)
	if not saveSuccess then
		return false, "Failed to save setting"
	end

	-- Fire event to notify client
	local SettingsChanged = Remotes and Remotes:FindFirstChild("SettingsChanged")
	if SettingsChanged then
		SettingsChanged:FireClient(player, settingKey, value)
	end

	return true
end

-- ============================================================================
-- BULK UPDATE
-- ============================================================================

--[[
	Updates multiple settings at once
	@param player - The player
	@param settingsTable - Table of { key = value } pairs
	@return boolean, string - Success and optional error message
]]
function PlayerSettingsManager.updateSettings(player, settingsTable)
	if not DataStoreCore then
		warn("[PlayerSettingsManager] DataStoreCore not initialized")
		return false, "DataStore not available"
	end

	-- Validate all settings first
	for key, value in pairs(settingsTable) do
		if not SETTING_TYPES[key] then
			return false, "Invalid setting key: " .. tostring(key)
		end
		if type(value) ~= SETTING_TYPES[key] then
			return false, "Invalid value type for " .. key
		end
	end

	-- Load current data
	local success, data = DataStoreCore.loadPlayerData(player)
	if not success then
		return false, "Failed to load player data"
	end

	-- Initialize settings table if needed
	data = data or {}
	data.settings = data.settings or {}

	-- Update all settings
	for key, value in pairs(settingsTable) do
		-- Clamp numeric values
		if key == "musicVolume" or key == "sfxVolume" then
			value = math.clamp(value, 0, 100)
		end
		data.settings[key] = value
	end

	-- Save back to DataStore
	local saveSuccess = DataStoreCore.savePlayerData(player, data)
	if not saveSuccess then
		return false, "Failed to save settings"
	end

	return true
end

-- ============================================================================
-- CACHE SETTINGS (in-memory, no DataStore hit)
-- ============================================================================

--[[
	Caches settings in memory for a player
	Called when client sends settings on menu close
	@param player - The player
	@param settingsTable - Table of settings to cache
]]
function PlayerSettingsManager.cacheSettings(player, settingsTable)
	local userId = tostring(player.UserId)

	-- Validate settings
	local validSettings = {}
	for key, value in pairs(settingsTable) do
		if SETTING_TYPES[key] and type(value) == SETTING_TYPES[key] then
			-- Clamp numeric values
			if key == "musicVolume" or key == "sfxVolume" then
				value = math.clamp(value, 0, 100)
			end
			validSettings[key] = value
		end
	end

	settingsCache[userId] = validSettings
	print("[PlayerSettingsManager] Cached settings for", player.Name)
end

-- ============================================================================
-- SAVE ON LEAVE (writes cache to DataStore)
-- ============================================================================

--[[
	Saves cached settings to DataStore when player leaves
	@param player - The player leaving
]]
function PlayerSettingsManager.saveOnLeave(player)
	local userId = tostring(player.UserId)
	local cachedSettings = settingsCache[userId]

	if not cachedSettings then
		-- No cached settings, nothing to save
		return
	end

	if not DataStoreCore then
		warn("[PlayerSettingsManager] DataStoreCore not initialized, cannot save settings")
		settingsCache[userId] = nil
		return
	end

	-- Load current data
	local success, data = DataStoreCore.loadPlayerData(player)
	if not success then
		warn("[PlayerSettingsManager] Failed to load data for settings save")
		settingsCache[userId] = nil
		return
	end

	-- Merge cached settings into data
	data = data or {}
	data.settings = data.settings or {}

	for key, value in pairs(cachedSettings) do
		data.settings[key] = value
	end

	-- Save to DataStore
	local saveSuccess = DataStoreCore.savePlayerData(player, data)
	if saveSuccess then
		print("[PlayerSettingsManager] Saved settings for", player.Name, "on leave")
	else
		warn("[PlayerSettingsManager] Failed to save settings for", player.Name)
	end

	-- Clear cache
	settingsCache[userId] = nil
end

return PlayerSettingsManager
