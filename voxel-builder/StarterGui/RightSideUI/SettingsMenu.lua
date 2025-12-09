--[[
	SettingsMenu - Player settings popup with scene-based UI

	Uses SceneUI to load the Settings from DoneScreens folder.
	Features sliders for volume and toggles for VFX/quality.

	Framework Integration:
	- Uses Grid system for positioning (centered popup)
	- Uses UIFramework animations and sound effects
	- Uses Focus Mode for immersive overlay + zoom

	Scene UI Structure (in StarterGui/DoneScreens/Settings):
	- Settings [Frame]
	  - Header [Frame]
	    - CloseButton [ImageButton]
	    - SettingsIcon [ImageLabel]
	    - HeaderTxT.TxT [TextLabel] - "Settings"
	  - Content [Frame]
	    - Element02 (Music) - Slider inside
	    - Container01 (Sound Effects) - Slider inside
	    - Container03 (VFX) - OnButton toggle
	    - Container04 (Low Quality Mode) - OffButton toggle
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Lighting = game:GetService("Lighting")
local UserInputService = game:GetService("UserInputService")

local UIFramework = require(ReplicatedStorage.UIFramework.UIFramework)
local SceneUI = UIFramework.SceneUI
local MenuManager = UIFramework.MenuManager
local Toast = UIFramework.Toast
local Grid = UIFramework.Grid

local SettingsMenu = {}

-- UIState is passed during create()
local UIState = nil

-- Internal state
local state = {
	frame = nil,         -- Cloned Settings frame
	focusMode = nil,     -- Focus mode (background + zoom) from UIFramework
	settings = {         -- Current setting values
		musicVolume = 100,
		sfxVolume = 100,
		vfxEnabled = true,
		lowQualityMode = false,
	},
}

-- Connections for cleanup
local connections = {}

-- Slider drag state
local sliderDragState = {}

-- Remotes
local Remotes = nil
local GetPlayerSettings = nil
local SendPlayerSettings = nil  -- For sending settings on leave

-- Track if settings were ever modified this session
local settingsModified = false

-- ============================================================================
-- LOCALIZATION
-- ============================================================================
local LANGUAGES = {
	en = {
		-- Headers
		music = "Music",
		soundEffects = "Sound Effects",
		vfx = "VFX",
		lowQualityMode = "Low Quality Mode",
		-- Descriptions
		musicDesc = "Background music volume",
		soundEffectsDesc = "Game sound effects volume",
		vfxDesc = "Visual effects and particles",
		lowQualityModeDesc = "Reduce graphics for performance",
		-- Toggle
		on = "ON",
		off = "OFF",
	},
	es = {
		music = "Música",
		soundEffects = "Efectos de Sonido",
		vfx = "VFX",
		lowQualityMode = "Modo Baja Calidad",
		musicDesc = "Volumen de música de fondo",
		soundEffectsDesc = "Volumen de efectos de sonido",
		vfxDesc = "Efectos visuales y partículas",
		lowQualityModeDesc = "Reducir gráficos para rendimiento",
		on = "ON",
		off = "OFF",
	},
	pt = {
		music = "Música",
		soundEffects = "Efeitos Sonoros",
		vfx = "VFX",
		lowQualityMode = "Modo Baixa Qualidade",
		musicDesc = "Volume da música de fundo",
		soundEffectsDesc = "Volume dos efeitos sonoros",
		vfxDesc = "Efeitos visuais e partículas",
		lowQualityModeDesc = "Reduzir gráficos para desempenho",
		on = "ON",
		off = "OFF",
	},
}

-- Get player's language (defaults to English)
local function getLanguage()
	local LocalizationService = game:GetService("LocalizationService")
	local success, locale = pcall(function()
		return LocalizationService.RobloxLocaleId
	end)
	if success and locale then
		local lang = string.sub(locale, 1, 2):lower()
		if LANGUAGES[lang] then
			return lang
		end
	end
	return "en"
end

local currentLanguage = getLanguage()

local function getText(key)
	local langTable = LANGUAGES[currentLanguage] or LANGUAGES.en
	return langTable[key] or LANGUAGES.en[key] or key
end

-- ============================================================================
-- CONFIGURATION
-- ============================================================================
local CONFIG = {
	-- Scene UI name (in DoneScreens folder)
	SCENE_NAME = "Settings",

	-- Grid positioning (24 columns x 48 rows)
	GRID = {
		colSpan = 12,       -- Width in grid columns
		rowSpan = 28,       -- Height in grid rows
		topOffset = 8,      -- Offset from top in rows
	},

	-- Setting mappings to UI elements
	SETTINGS_MAP = {
		musicVolume = {
			container = "Element02",
			type = "slider",
			default = 100,
			headerKey = "music",
			descKey = "musicDesc",
		},
		sfxVolume = {
			container = "Container01",
			type = "slider",
			default = 100,
			headerKey = "soundEffects",
			descKey = "soundEffectsDesc",
		},
		vfxEnabled = {
			container = "Container03",
			type = "toggle",
			default = true,
			headerKey = "vfx",
			descKey = "vfxDesc",
		},
		lowQualityMode = {
			container = "Container04",
			type = "toggle",
			default = false,
			headerKey = "lowQualityMode",
			descKey = "lowQualityModeDesc",
		},
	},
}

-- ============================================================================
-- APPLY SETTINGS LOCALLY
-- ============================================================================
local function applySettingLocally(settingId, value)
	if settingId == "musicVolume" then
		local musicGroup = SoundService:FindFirstChild("Music")
		if musicGroup then
			musicGroup.Volume = value / 100
		end
		for _, sound in ipairs(SoundService:GetDescendants()) do
			if sound:IsA("Sound") and sound:GetAttribute("IsMusic") then
				sound.Volume = value / 100
			end
		end

	elseif settingId == "sfxVolume" then
		local sfxGroup = SoundService:FindFirstChild("SFX")
		if sfxGroup then
			sfxGroup.Volume = value / 100
		end

	elseif settingId == "vfxEnabled" then
		local effectsEnabled = value == true
		for _, effect in ipairs(Lighting:GetChildren()) do
			if effect:IsA("BloomEffect") or effect:IsA("BlurEffect") then
				effect.Enabled = effectsEnabled
			end
		end

	elseif settingId == "lowQualityMode" then
		local isLowQuality = value == true
		for _, effect in ipairs(Lighting:GetChildren()) do
			if effect:IsA("ShadowMap") then
				effect.Enabled = not isLowQuality
			end
		end
	end
end

-- Settings are saved automatically when player leaves (via DataManager)
-- No need to save on every change - just update local state

-- ============================================================================
-- SLIDER LOGIC
-- ============================================================================
local function setupSlider(settingId, container)
	local sliderFrame = container:FindFirstChild("Slider", true)
	if not sliderFrame then return end

	local sliderBG = sliderFrame:FindFirstChild("SliderBG")
	local sliderKnob = sliderFrame:FindFirstChild("Slider")
	if not sliderBG or not sliderKnob then return end

	-- Get initial value (use default from config)
	local currentValue = CONFIG.SETTINGS_MAP[settingId].default
	state.settings[settingId] = currentValue

	-- Update slider visual position based on value (0-100)
	local function updateSliderVisual(value)
		value = math.clamp(tonumber(value) or 100, 0, 100)
		local percent = value / 100
		-- The knob position is relative to the slider track
		-- Knob width is ~25% of track, so max position is ~75%
		local maxPos = 0.75
		sliderKnob.Position = UDim2.new(percent * maxPos, 0, 0, 0)
		print("[SettingsMenu] Slider", settingId, "visual update:", value)
	end

	-- Set initial position
	updateSliderVisual(currentValue)

	-- Handle drag
	local dragging = false

	local function onInputBegan(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or
		   input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			sliderDragState[settingId] = true
		end
	end

	local function onInputEnded(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or
		   input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
			sliderDragState[settingId] = false
		end
	end

	local function onInputChanged(input)
		if not dragging then return end
		if input.UserInputType ~= Enum.UserInputType.MouseMovement and
		   input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end

		-- Calculate value based on mouse position
		local sliderPos = sliderBG.AbsolutePosition.X
		local sliderWidth = sliderBG.AbsoluteSize.X
		local mouseX = input.Position.X

		local percent = math.clamp((mouseX - sliderPos) / sliderWidth, 0, 1)
		local value = math.floor(percent * 100)

		-- Update visual
		updateSliderVisual(value)

		-- Apply locally (saved on player leave)
		state.settings[settingId] = value
		applySettingLocally(settingId, value)
		settingsModified = true
	end

	-- Connect to slider background for click-to-set
	connections[settingId .. "_bgInput"] = sliderBG.InputBegan:Connect(onInputBegan)
	connections[settingId .. "_bgInputEnd"] = sliderBG.InputEnded:Connect(onInputEnded)

	-- Connect to knob for drag
	connections[settingId .. "_knobInput"] = sliderKnob.InputBegan:Connect(onInputBegan)
	connections[settingId .. "_knobInputEnd"] = sliderKnob.InputEnded:Connect(onInputEnded)

	-- Global input for drag tracking
	connections[settingId .. "_globalInput"] = UserInputService.InputChanged:Connect(onInputChanged)
	connections[settingId .. "_globalInputEnd"] = UserInputService.InputEnded:Connect(onInputEnded)

	-- Store update function for loading settings
	return {
		setValue = function(value, skipCallback)
			state.settings[settingId] = value
			updateSliderVisual(value)
			if not skipCallback then
				applySettingLocally(settingId, value)
			end
		end,
		getValue = function()
			return state.settings[settingId]
		end,
	}
end

-- ============================================================================
-- TOGGLE LOGIC
-- ============================================================================

-- Toggle button assets
local TOGGLE_ASSETS = {
	onImage = "rbxassetid://119601912436648",   -- Green button (SmallButton)
	offImage = "rbxassetid://72687599363780",   -- Red button (NegButton)
}

local function setupToggle(settingId, container)
	-- Find the toggle button (could be named OnButton or OffButton)
	local toggleButton = container:FindFirstChild("OnButton", true) or container:FindFirstChild("OffButton", true)
	if not toggleButton then
		warn("[SettingsMenu] No toggle button found in", container.Name)
		return nil
	end

	-- Find the text label and image inside the button
	local textLabel = toggleButton:FindFirstChild("TxT", true)
	local buttonImage = toggleButton:FindFirstChild("SmallButton", true) or toggleButton:FindFirstChild("NegButton", true)

	-- Get initial value (use default from config)
	local currentValue = CONFIG.SETTINGS_MAP[settingId].default
	state.settings[settingId] = currentValue

	-- Update toggle visual (change text and image)
	local function updateToggleVisual(isOn)
		-- Ensure boolean
		isOn = (isOn == true)

		print("[SettingsMenu] Toggle", settingId, "visual update:", isOn)

		if textLabel then
			textLabel.Text = isOn and getText("on") or getText("off")
		end
		if buttonImage then
			buttonImage.Image = isOn and TOGGLE_ASSETS.onImage or TOGGLE_ASSETS.offImage
		end
		-- Also update the button's own image if it's an ImageButton
		if toggleButton:IsA("ImageButton") then
			toggleButton.Image = isOn and TOGGLE_ASSETS.onImage or TOGGLE_ASSETS.offImage
		end
	end

	-- Set initial state
	updateToggleVisual(currentValue)

	-- Handle clicks
	local function onToggle()
		local newValue = not state.settings[settingId]
		state.settings[settingId] = newValue
		updateToggleVisual(newValue)

		-- Play sound
		if UIFramework.SoundManager then
			UIFramework.SoundManager.playButtonClick()
		end

		-- Apply locally (saved on player leave)
		applySettingLocally(settingId, newValue)
		settingsModified = true
	end

	connections[settingId .. "_toggle"] = toggleButton.MouseButton1Click:Connect(onToggle)

	-- Store update function for loading settings
	return {
		setValue = function(value, skipCallback)
			state.settings[settingId] = value
			updateToggleVisual(value)
			if not skipCallback then
				applySettingLocally(settingId, value)
			end
		end,
		getValue = function()
			return state.settings[settingId]
		end,
	}
end

-- Store control references
local controls = {}

-- ============================================================================
-- WIRE UP ALL SETTINGS
-- ============================================================================
local function wireSettings()
	if not state.frame then return end

	local content = state.frame:FindFirstChild("Content", true)
	if not content then
		warn("[SettingsMenu] Content frame not found")
		return
	end

	for settingId, config in pairs(CONFIG.SETTINGS_MAP) do
		local container = content:FindFirstChild(config.container)
		if not container then
			warn("[SettingsMenu] Container not found:", config.container)
			continue
		end

		-- Update localized texts
		if config.headerKey then
			local headerTxT = container:FindFirstChild("HeaderTxT", true)
			if headerTxT then
				if headerTxT:IsA("TextLabel") then
					headerTxT.Text = getText(config.headerKey)
				elseif headerTxT:FindFirstChild("TxT") then
					-- Nested structure
					headerTxT.TxT.Text = getText(config.headerKey)
				end
			end
		end

		if config.descKey then
			local descTxT = container:FindFirstChild("TxT", true)
			if descTxT and descTxT:IsA("TextLabel") and descTxT.Name == "TxT" then
				descTxT.Text = getText(config.descKey)
			end
		end

		-- Setup control
		if config.type == "slider" then
			controls[settingId] = setupSlider(settingId, container)
		elseif config.type == "toggle" then
			controls[settingId] = setupToggle(settingId, container)
		end
	end
end

-- ============================================================================
-- APPLY FRAMEWORK STYLING
-- ============================================================================
local function applyFrameworkStyling()
	if not state.frame then return end

	local Colors = UIState.Colors

	-- Position and size using grid system
	local position, size = Grid.gridTopCentered(CONFIG.GRID.colSpan, CONFIG.GRID.rowSpan, CONFIG.GRID.topOffset)
	state.frame.Position = position
	state.frame.Size = size
	state.frame.AnchorPoint = Vector2.new(0.5, 0)

	-- Wire close button
	local closeButton = SceneUI.findByPath(state.frame, "Header.CloseButton")
	if closeButton then
		connections.closeClick = closeButton.MouseButton1Click:Connect(function()
			if UIFramework.SoundManager then
				UIFramework.SoundManager.playButtonClick()
			end
			SettingsMenu.close()
		end)

		-- Add hover effect
		connections.closeEnter = closeButton.MouseEnter:Connect(function()
			UIFramework.smoothTween(closeButton, { ImageTransparency = 0.3 }, 0.15):Play()
		end)
		connections.closeLeave = closeButton.MouseLeave:Connect(function()
			UIFramework.smoothTween(closeButton, { ImageTransparency = 0 }, 0.15):Play()
		end)
	end
end

-- ============================================================================
-- UPDATE LAYOUT (Responsive)
-- ============================================================================
local function updateLayout()
	if not state.frame then return end

	local position, size = Grid.gridTopCentered(CONFIG.GRID.colSpan, CONFIG.GRID.rowSpan, CONFIG.GRID.topOffset)
	state.frame.Position = position
	state.frame.Size = size
end

-- ============================================================================
-- LOAD SETTINGS FROM SERVER
-- ============================================================================
function SettingsMenu.loadSettings()
	-- First, initialize with defaults
	for settingId, config in pairs(CONFIG.SETTINGS_MAP) do
		if state.settings[settingId] == nil then
			state.settings[settingId] = config.default
		end
	end

	-- Try to load from server
	if GetPlayerSettings then
		local success, settings = pcall(function()
			return GetPlayerSettings:InvokeServer()
		end)

		if success and settings and type(settings) == "table" then
			-- Update state and controls with server values
			for settingId, config in pairs(CONFIG.SETTINGS_MAP) do
				local value = settings[settingId]
				if value ~= nil then
					state.settings[settingId] = value
				else
					-- Use default if not in server data
					state.settings[settingId] = config.default
				end

				-- Update the control visual
				if controls[settingId] then
					controls[settingId].setValue(state.settings[settingId], true) -- skip callback, just visual
				end

				-- Also apply locally
				applySettingLocally(settingId, state.settings[settingId])
			end
			print("[SettingsMenu] Settings loaded from server:", settings)
		else
			-- Server failed, apply defaults
			for settingId, config in pairs(CONFIG.SETTINGS_MAP) do
				state.settings[settingId] = config.default
				if controls[settingId] then
					controls[settingId].setValue(config.default, true)
				end
				applySettingLocally(settingId, config.default)
			end
			warn("[SettingsMenu] Using default settings (server unavailable)")
		end
	else
		-- No remote, use defaults
		for settingId, config in pairs(CONFIG.SETTINGS_MAP) do
			state.settings[settingId] = config.default
			if controls[settingId] then
				controls[settingId].setValue(config.default, true)
			end
			applySettingLocally(settingId, config.default)
		end
		warn("[SettingsMenu] Using default settings (no remote)")
	end
end

-- ============================================================================
-- CREATE
-- ============================================================================
function SettingsMenu.create(uiState)
	UIState = uiState
	local ui = UIState.ui

	-- Wait for remotes
	Remotes = ReplicatedStorage:WaitForChild("Remotes", 5)
	if Remotes then
		GetPlayerSettings = Remotes:FindFirstChild("GetPlayerSettings")
		SendPlayerSettings = Remotes:WaitForChild("SendPlayerSettings", 5)
	end


	-- Check if scene UI exists
	if not SceneUI.exists(CONFIG.SCENE_NAME) then
		warn("[SettingsMenu] Scene UI '" .. CONFIG.SCENE_NAME .. "' not found in DoneScreens folder")
		warn("[SettingsMenu] Falling back to placeholder mode")
		SettingsMenu._createPlaceholder(uiState)
		return
	end

	-- Clone the scene UI
	state.frame = SceneUI.cloneAndHideOriginal(CONFIG.SCENE_NAME, ui.screenGui)
	if not state.frame then
		warn("[SettingsMenu] Failed to clone Settings")
		return
	end

	-- Create focus mode (background overlay + zoom animation)
	state.focusMode = UIFramework.createFocusMode(state.frame, ui.screenGui)

	-- Store reference
	ui.settingsMenu = state.frame
	UIFramework.registerComponent("SettingsMenu", state.frame)

	-- Apply framework styling (position, size, button effects)
	applyFrameworkStyling()

	-- Wire up all settings controls
	wireSettings()

	-- Prepare popup animations
	UIFramework.preparePopup(state.frame)

	-- Listen for viewport changes
	UIFramework.onViewportChanged("SettingsMenu", function()
		updateLayout()
	end)

	-- Register with MenuManager
	MenuManager.registerMenu({
		id = "settingsMenu",
		frame = state.frame,
		layer = MenuManager.Layer.FLOATING_POPUP,
		onOpen = function()
			UIState.state.settingsMenuOpen = true

			if UIFramework.SoundManager then
				UIFramework.SoundManager.playPopupOpen()
			end

			-- Show focus mode (background overlay + zoom in)
			if state.focusMode then
				state.focusMode.show()
			end

			-- Load settings from server
			SettingsMenu.loadSettings()
		end,
		onClose = function()
			UIState.state.settingsMenuOpen = false

			if UIFramework.SoundManager then
				UIFramework.SoundManager.playPopupClose()
			end

			-- Hide focus mode
			if state.focusMode then
				state.focusMode.hide()
			end

			-- Send settings to server cache if modified (server saves on player leave)
			if settingsModified and SendPlayerSettings then
				SendPlayerSettings:FireServer(state.settings)
				settingsModified = false
				print("[SettingsMenu] Settings sent to server cache")
			end
		end,
	})

	-- Use MenuManager API
	local api = MenuManager.createAPI("settingsMenu")
	SettingsMenu.open = api.open
	SettingsMenu.close = api.close
	SettingsMenu.toggle = api.toggle
	SettingsMenu.isOpen = api.isOpen

	-- Load settings immediately on game start (applies VFX, volume, etc.)
	task.spawn(function()
		task.wait(0.5) -- Wait for remotes to be ready
		SettingsMenu.loadSettings()
	end)

	print("[SettingsMenu] Initialized with scene UI and framework integration")
end

-- ============================================================================
-- CLEANUP
-- ============================================================================
function SettingsMenu.cleanup()
	-- Disconnect all connections
	for name, conn in pairs(connections) do
		if conn and typeof(conn) == "RBXScriptConnection" then
			conn:Disconnect()
		end
	end
	connections = {}

	-- Unregister viewport callback
	UIFramework.offViewportChanged("SettingsMenu")

	-- Destroy focus mode
	if state.focusMode then
		state.focusMode.destroy()
		state.focusMode = nil
	end
end

-- ============================================================================
-- PLACEHOLDER (Fallback if no scene UI)
-- ============================================================================
function SettingsMenu._createPlaceholder(uiState)
	local Colors = uiState.Colors
	local ui = uiState.ui

	local position, size = Grid.gridTopCentered(CONFIG.GRID.colSpan, CONFIG.GRID.rowSpan, CONFIG.GRID.topOffset)

	local menu = Instance.new("Frame")
	menu.Name = "SettingsMenu"
	menu.Size = size
	menu.Position = position
	menu.AnchorPoint = Vector2.new(0.5, 0)
	menu.BackgroundColor3 = Colors.Background
	menu.BackgroundTransparency = 0.05
	menu.Visible = false
	menu.Parent = ui.screenGui

	UIFramework.addCorner(menu, 12)
	UIFramework.addStroke(menu, Colors.SlotBorder, 2)

	ui.settingsMenu = menu
	state.frame = menu
	UIFramework.registerComponent("SettingsMenu", menu)

	-- Create focus mode
	state.focusMode = UIFramework.createFocusMode(menu, ui.screenGui)

	-- Header
	UIFramework.createPopupHeader({
		title = "Settings",
		icon = "⚙",
		headerColor = Color3.fromRGB(138, 43, 226),
		onClose = function() SettingsMenu.close() end,
		parent = menu,
	})

	-- Message
	local msg = Instance.new("TextLabel")
	msg.Size = UDim2.new(1, -40, 0, 80)
	msg.Position = UDim2.new(0.5, 0, 0.5, 10)
	msg.AnchorPoint = Vector2.new(0.5, 0.5)
	msg.BackgroundTransparency = 1
	msg.Text = "Settings UI not found!\n\nPlace your Settings Frame in:\nStarterGui/DoneScreens/Settings"
	msg.TextColor3 = Colors.TextMuted
	msg.TextScaled = true
	msg.Font = Enum.Font.GothamMedium
	msg.TextWrapped = true
	msg.Parent = menu

	UIFramework.onViewportChanged("SettingsMenu", function()
		local newPos, newSize = Grid.gridTopCentered(CONFIG.GRID.colSpan, CONFIG.GRID.rowSpan, CONFIG.GRID.topOffset)
		menu.Position = newPos
		menu.Size = newSize
	end)

	UIFramework.preparePopup(menu)

	MenuManager.registerMenu({
		id = "settingsMenu",
		frame = menu,
		layer = MenuManager.Layer.FLOATING_POPUP,
		onOpen = function()
			UIState.state.settingsMenuOpen = true
			if state.focusMode then
				state.focusMode.show()
			end
		end,
		onClose = function()
			UIState.state.settingsMenuOpen = false
			if state.focusMode then
				state.focusMode.hide()
			end
		end,
	})

	local api = MenuManager.createAPI("settingsMenu")
	SettingsMenu.open = api.open
	SettingsMenu.close = api.close
	SettingsMenu.toggle = api.toggle
	SettingsMenu.isOpen = api.isOpen
end

return SettingsMenu
