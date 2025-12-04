--[[
	SoundManager - Centralized UI sound system

	Features:
	- Sound categories for different UI interactions
	- Volume controls (master, ui, notification)
	- Enable/disable toggle
	- Pooled Sound instances for performance
	- Easy sound replacement via asset IDs

	Usage:
		local SoundManager = require(ReplicatedStorage.UIFramework.Managers.SoundManager)
		SoundManager.initialize()
		SoundManager.playButtonClick()
		SoundManager.playMenuOpen()
		SoundManager.playToast("success")
]]

local SoundService = game:GetService("SoundService")

local SoundManager = {}

-- ============================================================================
-- CONFIGURATION
-- ============================================================================

SoundManager.enabled = true

SoundManager.volume = {
	master = 1.0,
	ui = 0.8,
	notification = 0.6,
}

-- ============================================================================
-- SOUND TYPE ENUM
-- ============================================================================

SoundManager.SoundType = {
	-- Button sounds
	BUTTON_CLICK = "buttonClick",
	BUTTON_HOVER = "buttonHover",

	-- Menu sounds
	MENU_OPEN = "menuOpen",
	MENU_CLOSE = "menuClose",
	SUBMENU_OPEN = "submenuOpen",

	-- Popup sounds
	POPUP_OPEN = "popupOpen",
	POPUP_CLOSE = "popupClose",

	-- Toast sounds
	TOAST_INFO = "toastInfo",
	TOAST_SUCCESS = "toastSuccess",
	TOAST_WARNING = "toastWarning",
	TOAST_ERROR = "toastError",
	TOAST_ACHIEVEMENT = "toastAchievement",
	TOAST_CURRENCY = "toastCurrency",

	-- Feedback sounds
	TOGGLE_ON = "toggleOn",
	TOGGLE_OFF = "toggleOff",
	SELECT = "select",
	DESELECT = "deselect",
}

-- ============================================================================
-- SOUND ASSET MAPPING
-- ============================================================================
-- Replace these placeholder IDs with real Roblox sound asset IDs
-- Format: rbxassetid://NUMERIC_ID

SoundManager.sounds = {
	-- Button sounds
	buttonClick = "rbxassetid://6895079853",     -- PLACEHOLDER: Soft click
	buttonHover = "rbxassetid://6895079854",     -- PLACEHOLDER: Subtle hover

	-- Menu sounds
	menuOpen = "rbxassetid://6895079855",        -- PLACEHOLDER: Whoosh open
	menuClose = "rbxassetid://6895079856",       -- PLACEHOLDER: Whoosh close
	submenuOpen = "rbxassetid://6895079857",     -- PLACEHOLDER: Soft transition

	-- Popup sounds
	popupOpen = "rbxassetid://6895079858",       -- PLACEHOLDER: Pop in
	popupClose = "rbxassetid://6895079859",      -- PLACEHOLDER: Pop out

	-- Toast sounds
	toastInfo = "rbxassetid://6895079860",       -- PLACEHOLDER: Info ding
	toastSuccess = "rbxassetid://6895079861",    -- PLACEHOLDER: Success chime
	toastWarning = "rbxassetid://6895079862",    -- PLACEHOLDER: Warning alert
	toastError = "rbxassetid://6895079863",      -- PLACEHOLDER: Error buzz
	toastAchievement = "rbxassetid://6895079864",-- PLACEHOLDER: Achievement fanfare
	toastCurrency = "rbxassetid://6895079865",   -- PLACEHOLDER: Coin sound

	-- Feedback sounds
	toggleOn = "rbxassetid://6895079866",        -- PLACEHOLDER: Toggle on
	toggleOff = "rbxassetid://6895079867",       -- PLACEHOLDER: Toggle off
	select = "rbxassetid://6895079868",          -- PLACEHOLDER: Select
	deselect = "rbxassetid://6895079869",        -- PLACEHOLDER: Deselect
}

-- ============================================================================
-- INTERNAL STATE
-- ============================================================================

local soundPool = {}
local isInitialized = false
local soundFolder = nil

-- ============================================================================
-- INITIALIZATION
-- ============================================================================

-- Initialize the sound system (call once at startup)
function SoundManager.initialize()
	if isInitialized then return end

	-- Create a folder in SoundService to hold our sounds
	soundFolder = Instance.new("Folder")
	soundFolder.Name = "UIFrameworkSounds"
	soundFolder.Parent = SoundService

	-- Pre-create Sound instances for each sound type
	for soundType, assetId in pairs(SoundManager.sounds) do
		local sound = Instance.new("Sound")
		sound.SoundId = assetId
		sound.Name = soundType
		sound.Volume = 0.5  -- Default volume, will be modified at play time
		sound.Parent = soundFolder
		soundPool[soundType] = sound
	end

	isInitialized = true
end

-- ============================================================================
-- SOUND PLAYBACK
-- ============================================================================

-- Play a sound by type
-- @param soundType: The sound type to play (from SoundManager.sounds keys)
-- @param volumeOverride: Optional volume override (0-1)
function SoundManager.play(soundType, volumeOverride)
	if not SoundManager.enabled then return end

	-- Auto-initialize if needed
	if not isInitialized then
		SoundManager.initialize()
	end

	local sound = soundPool[soundType]
	if not sound then
		warn("[SoundManager] Unknown sound type: " .. tostring(soundType))
		return
	end

	-- Calculate final volume
	local categoryVolume = SoundManager.volume.ui
	if string.find(soundType, "toast") then
		categoryVolume = SoundManager.volume.notification
	end

	local finalVolume = (volumeOverride or categoryVolume) * SoundManager.volume.master
	sound.Volume = math.clamp(finalVolume, 0, 1)

	-- Play the sound
	sound:Play()
end

-- ============================================================================
-- CONVENIENCE METHODS - BUTTONS
-- ============================================================================

function SoundManager.playButtonClick()
	SoundManager.play(SoundManager.SoundType.BUTTON_CLICK)
end

function SoundManager.playButtonHover()
	SoundManager.play(SoundManager.SoundType.BUTTON_HOVER, 0.3)  -- Quieter hover
end

-- ============================================================================
-- CONVENIENCE METHODS - MENUS
-- ============================================================================

function SoundManager.playMenuOpen()
	SoundManager.play(SoundManager.SoundType.MENU_OPEN)
end

function SoundManager.playMenuClose()
	SoundManager.play(SoundManager.SoundType.MENU_CLOSE)
end

function SoundManager.playSubmenuOpen()
	SoundManager.play(SoundManager.SoundType.SUBMENU_OPEN)
end

-- ============================================================================
-- CONVENIENCE METHODS - POPUPS
-- ============================================================================

function SoundManager.playPopupOpen()
	SoundManager.play(SoundManager.SoundType.POPUP_OPEN)
end

function SoundManager.playPopupClose()
	SoundManager.play(SoundManager.SoundType.POPUP_CLOSE)
end

-- ============================================================================
-- CONVENIENCE METHODS - TOASTS
-- ============================================================================

-- Play toast sound based on toast type
-- @param toastType: "info", "success", "warning", "error", "achievement", "currency"
function SoundManager.playToast(toastType)
	local soundMap = {
		info = SoundManager.SoundType.TOAST_INFO,
		success = SoundManager.SoundType.TOAST_SUCCESS,
		warning = SoundManager.SoundType.TOAST_WARNING,
		error = SoundManager.SoundType.TOAST_ERROR,
		achievement = SoundManager.SoundType.TOAST_ACHIEVEMENT,
		currency = SoundManager.SoundType.TOAST_CURRENCY,
		loading = SoundManager.SoundType.TOAST_INFO,  -- Loading uses info sound
		cooldown = SoundManager.SoundType.TOAST_WARNING,  -- Cooldown uses warning sound
	}

	local soundType = soundMap[toastType] or SoundManager.SoundType.TOAST_INFO
	SoundManager.play(soundType)
end

-- ============================================================================
-- CONVENIENCE METHODS - FEEDBACK
-- ============================================================================

function SoundManager.playToggleOn()
	SoundManager.play(SoundManager.SoundType.TOGGLE_ON)
end

function SoundManager.playToggleOff()
	SoundManager.play(SoundManager.SoundType.TOGGLE_OFF)
end

function SoundManager.playSelect()
	SoundManager.play(SoundManager.SoundType.SELECT)
end

function SoundManager.playDeselect()
	SoundManager.play(SoundManager.SoundType.DESELECT)
end

-- ============================================================================
-- SETTINGS
-- ============================================================================

-- Enable or disable all UI sounds
-- @param enabled: boolean
function SoundManager.setEnabled(enabled)
	SoundManager.enabled = enabled
end

-- Set volume for a category
-- @param category: "master", "ui", or "notification"
-- @param volume: Volume level (0-1)
function SoundManager.setVolume(category, volume)
	if SoundManager.volume[category] ~= nil then
		SoundManager.volume[category] = math.clamp(volume, 0, 1)
	end
end

-- Set master volume
-- @param volume: Volume level (0-1)
function SoundManager.setMasterVolume(volume)
	SoundManager.setVolume("master", volume)
end

-- ============================================================================
-- SOUND REPLACEMENT
-- ============================================================================

-- Replace a sound's asset ID at runtime
-- @param soundType: The sound type to replace
-- @param assetId: New Roblox asset ID (e.g., "rbxassetid://123456789")
function SoundManager.setSound(soundType, assetId)
	SoundManager.sounds[soundType] = assetId

	-- Update the pooled sound if initialized
	if soundPool[soundType] then
		soundPool[soundType].SoundId = assetId
	end
end

-- Replace multiple sounds at once
-- @param soundMap: Table of { soundType = assetId }
function SoundManager.setSounds(soundMap)
	for soundType, assetId in pairs(soundMap) do
		SoundManager.setSound(soundType, assetId)
	end
end

return SoundManager
