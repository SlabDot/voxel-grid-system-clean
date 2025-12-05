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
			return PlayerSettingsManager.updateSetting(player, settingKey, value)
		end
	end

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

return PlayerSettingsManager
