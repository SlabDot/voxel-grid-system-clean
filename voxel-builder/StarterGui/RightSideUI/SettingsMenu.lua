--[[
	SettingsMenu - Player settings popup

	Based on UI design:
	- Purple header with gear icon + "Settings" title + X close button
	- Dark background with border
	- Settings rows:
	  1. Music - Slider (0-100%)
	  2. Sound Effects - Slider (0-100%)
	  3. VFX - Toggle ON/OFF
	  4. Low Quality Mode - Toggle ON/OFF

	Each row has:
	- Title (bold, cyan/green)
	- Description (gray)
	- Control (slider or toggle)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Lighting = game:GetService("Lighting")

local UIFramework = require(ReplicatedStorage.UIFramework.UIFramework)
local MenuManager = UIFramework.MenuManager
local UI = UIFramework.UIComponents
local Slider = UIFramework.Slider
local Toggle = UIFramework.Toggle
local Toast = UIFramework.Toast

local SettingsMenu = {}

-- UIState is passed during create()
local UIState = nil

-- Remotes
local Remotes = nil
local GetPlayerSettings = nil
local UpdatePlayerSetting = nil

-- ============================================================================
-- CONFIGURATION
-- ============================================================================
local CONFIG = {
	-- Menu dimensions
	MENU_WIDTH = 380,
	MENU_HEIGHT = 420,
	ROW_HEIGHT = 80,

	-- Colors (matching screenshot design)
	HEADER_COLOR = Color3.fromRGB(138, 43, 226),  -- Purple
	TITLE_COLOR = Color3.fromRGB(0, 220, 180),    -- Cyan/Teal
	DESC_COLOR = Color3.fromRGB(120, 120, 135),   -- Gray
	SLIDER_KNOB = Color3.fromRGB(0, 200, 100),    -- Green knob
	SLIDER_FILL = Color3.fromRGB(0, 180, 80),     -- Green fill
	TOGGLE_ON = Color3.fromRGB(0, 200, 100),      -- Green ON
	TOGGLE_OFF = Color3.fromRGB(200, 80, 120),    -- Pink OFF

	-- Custom background image (replace with your asset)
	BACKGROUND_IMAGE = "",  -- Set to "rbxassetid://xxx" for custom background
}

-- Setting definitions
local SETTINGS = {
	{
		id = "musicVolume",
		title = "Music",
		description = "Background music volume",
		type = "slider",
		min = 0,
		max = 100,
		default = 100,
	},
	{
		id = "sfxVolume",
		title = "Sound Effects",
		description = "Game sound effects volume",
		type = "slider",
		min = 0,
		max = 100,
		default = 100,
	},
	{
		id = "vfxEnabled",
		title = "VFX",
		description = "Visual effects and particles",
		type = "toggle",
		default = true,
	},
	{
		id = "lowQualityMode",
		title = "Low Quality Mode",
		description = "Reduce graphics for better performance",
		type = "toggle",
		default = false,
	},
}

-- Store control references for updating
local controls = {}

-- ============================================================================
-- HELPERS
-- ============================================================================

-- Apply setting locally (immediate effect)
local function applySettingLocally(settingId, value)
	if settingId == "musicVolume" then
		-- Find and adjust music sounds
		local musicGroup = SoundService:FindFirstChild("Music")
		if musicGroup then
			musicGroup.Volume = value / 100
		end
		-- Also check for individual music sounds
		for _, sound in ipairs(SoundService:GetDescendants()) do
			if sound:IsA("Sound") and sound:GetAttribute("IsMusic") then
				sound.Volume = value / 100
			end
		end

	elseif settingId == "sfxVolume" then
		-- Find and adjust SFX sounds
		local sfxGroup = SoundService:FindFirstChild("SFX")
		if sfxGroup then
			sfxGroup.Volume = value / 100
		end

	elseif settingId == "vfxEnabled" then
		-- Toggle particle effects
		-- This would typically disable/enable ParticleEmitters, Beams, etc.
		local effectsEnabled = value == true

		-- Bloom and other lighting effects
		for _, effect in ipairs(Lighting:GetChildren()) do
			if effect:IsA("BloomEffect") or effect:IsA("BlurEffect") then
				effect.Enabled = effectsEnabled
			end
		end

	elseif settingId == "lowQualityMode" then
		-- Adjust graphics quality
		-- Note: Some settings can only be changed via UserSettings
		local isLowQuality = value == true

		-- Disable shadows in low quality
		for _, effect in ipairs(Lighting:GetChildren()) do
			if effect:IsA("ShadowMap") then
				effect.Enabled = not isLowQuality
			end
		end

		-- Reduce draw distance (this is just an example)
		-- Real implementation would depend on your game's rendering setup
	end
end

-- Save setting to server
local function saveSetting(settingId, value)
	if UpdatePlayerSetting then
		task.spawn(function()
			local success, err = UpdatePlayerSetting:InvokeServer(settingId, value)
			if not success then
				warn("[SettingsMenu] Failed to save setting:", settingId, err)
				Toast.error("Failed to save setting", 2)
			end
		end)
	end
end

-- ============================================================================
-- CREATE
-- ============================================================================
function SettingsMenu.create(uiState)
	UIState = uiState
	local Colors = UIState.Colors
	local ui = UIState.ui

	-- Wait for remotes
	Remotes = ReplicatedStorage:WaitForChild("Remotes", 10)
	if Remotes then
		GetPlayerSettings = Remotes:FindFirstChild("GetPlayerSettings")
		UpdatePlayerSetting = Remotes:FindFirstChild("UpdatePlayerSetting")
	end

	-- Main popup frame
	local menu = Instance.new("Frame")
	menu.Name = "SettingsMenu"
	menu.Size = UDim2.new(0, CONFIG.MENU_WIDTH, 0, CONFIG.MENU_HEIGHT)
	menu.Position = UDim2.new(0.5, 0, 0.5, 0)
	menu.AnchorPoint = Vector2.new(0.5, 0.5)
	menu.BackgroundColor3 = Colors.Background
	menu.BackgroundTransparency = 0.05
	menu.Visible = false
	menu.Parent = ui.screenGui

	UIFramework.addCorner(menu, 12)
	UIFramework.addStroke(menu, Colors.SlotBorder, 2)

	ui.settingsMenu = menu
	UIFramework.registerComponent("SettingsMenu", menu)

	-- Optional background image
	if CONFIG.BACKGROUND_IMAGE ~= "" then
		UIFramework.createBackgroundImage(menu, CONFIG.BACKGROUND_IMAGE, 0.3)
	end

	-- Header (using UIFramework helper - replaces ~60 lines)
	UIFramework.createPopupHeader({
		title = "Settings",
		icon = "⚙",
		headerColor = CONFIG.HEADER_COLOR,
		onClose = function() SettingsMenu.close() end,
		parent = menu,
	})

	-- Content area (using UIFramework helper - replaces ~20 lines)
	local content = UIFramework.createScrollContainer({
		name = "Content",
		size = UDim2.new(1, -24, 1, -70),
		position = UDim2.new(0, 12, 0, 58),
		bgTransparency = 1,
		scrollBarColor = Colors.SlotBorder,
		itemPadding = 12,
		paddingTop = 8,
		paddingBottom = 8,
		paddingLeft = 0,
		paddingRight = 0,
		parent = menu,
	})

	-- Create setting rows
	for i, setting in ipairs(SETTINGS) do
		local row = Instance.new("Frame")
		row.Name = setting.id .. "Row"
		row.Size = UDim2.new(1, 0, 0, CONFIG.ROW_HEIGHT)
		row.BackgroundColor3 = Colors.Panel
		row.BackgroundTransparency = 0.3
		row.LayoutOrder = i
		row.Parent = content

		UIFramework.addCorner(row, 8)

		-- Setting title
		UI.createLabel({
			name = "Title",
			text = setting.title,
			size = UDim2.new(0.5, 0, 0, 22),
			position = UDim2.new(0, 12, 0, 10),
			color = CONFIG.TITLE_COLOR,
			font = Enum.Font.GothamBold,
			minSize = 12, maxSize = 16,
			parent = row,
		})

		-- Setting description
		UI.createLabel({
			name = "Description",
			text = setting.description,
			size = UDim2.new(0.6, 0, 0, 16),
			position = UDim2.new(0, 12, 0, 34),
			color = CONFIG.DESC_COLOR,
			font = Enum.Font.Gotham,
			minSize = 9, maxSize = 11,
			parent = row,
		})

		-- Create control based on type
		if setting.type == "slider" then
			local slider = Slider.create({
				name = setting.id .. "Slider",
				min = setting.min,
				max = setting.max,
				default = setting.default,
				step = 1,
				width = 140,
				height = 14,
				knobSize = 20,
				knobColor = CONFIG.SLIDER_KNOB,
				fillColor = CONFIG.SLIDER_FILL,
				trackColor = Colors.SlotBg,
				position = UDim2.new(1, -12, 0.5, 5),
				anchorPoint = Vector2.new(1, 0.5),
				onChange = function(value)
					applySettingLocally(setting.id, value)
					saveSetting(setting.id, value)
				end,
				parent = row,
			})

			controls[setting.id] = slider

		elseif setting.type == "toggle" then
			local toggle = Toggle.create({
				name = setting.id .. "Toggle",
				default = setting.default,
				width = 70,
				height = 28,
				onColor = CONFIG.TOGGLE_ON,
				offColor = CONFIG.TOGGLE_OFF,
				showLabel = true,
				position = UDim2.new(1, -12, 0.5, 5),
				anchorPoint = Vector2.new(1, 0.5),
				onChange = function(isOn)
					applySettingLocally(setting.id, isOn)
					saveSetting(setting.id, isOn)
				end,
				parent = row,
			})

			controls[setting.id] = toggle
		end
	end

	-- Prepare popup animations
	UIFramework.preparePopup(menu)

	-- Register with MenuManager
	MenuManager.registerMenu({
		id = "settingsMenu",
		frame = menu,
		layer = MenuManager.Layer.FLOATING_POPUP,
		onOpen = function()
			UIState.state.settingsMenuOpen = true
			SettingsMenu.loadSettings()
		end,
		onClose = function()
			UIState.state.settingsMenuOpen = false
		end,
	})

	-- Use MenuManager API
	local api = MenuManager.createAPI("settingsMenu")
	SettingsMenu.open = api.open
	SettingsMenu.close = api.close
	SettingsMenu.toggle = api.toggle
	SettingsMenu.isOpen = api.isOpen
end

-- ============================================================================
-- LOAD SETTINGS
-- ============================================================================
function SettingsMenu.loadSettings()
	if not GetPlayerSettings then
		warn("[SettingsMenu] GetPlayerSettings remote not found")
		Toast.error("Settings unavailable", 2)
		return
	end

	local settings = GetPlayerSettings:InvokeServer()
	if not settings then
		warn("[SettingsMenu] Failed to load settings")
		Toast.error("Failed to load settings", 2)
		return
	end

	-- Update controls with loaded values
	for id, control in pairs(controls) do
		if settings[id] ~= nil then
			control.setValue(settings[id], false)
			-- Also apply locally
			applySettingLocally(id, settings[id])
		end
	end

	print("[SettingsMenu] Settings loaded:", settings)
end

-- ============================================================================
-- APPLY ALL SETTINGS
-- ============================================================================
function SettingsMenu.applyAllSettings()
	for id, control in pairs(controls) do
		local value = control.getValue()
		applySettingLocally(id, value)
	end
end

return SettingsMenu
