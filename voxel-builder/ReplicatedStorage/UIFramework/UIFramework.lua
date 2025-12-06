--[[
	UIFramework - Main hub module for the shared UI framework

	This is the entry point for all UI framework functionality.
	Require this module to access all sub-modules.

	Usage:
		local UIFramework = require(ReplicatedStorage.UIFramework.UIFramework)

		-- Access sub-modules
		local Colors = UIFramework.Theme.Colors
		UIFramework.Styling.addCorner(button, 8)
		UIFramework.Animations.playRippleEffect(button)

		-- Or use convenience re-exports
		UIFramework.addCorner(button, 8)
		UIFramework.smoothTween(button, {Size = ...})

	Folder Structure:
		UIFramework/
		├── Core/           - Theme, Styling, Animations, Effects, ThemeOverrides
		├── Layout/         - DeviceDetection, ResponsiveScaling, Grid, LayoutDefaults, Preview3D
		├── Components/     - UIComponents, Components, DefaultTools, BaseMenu, BasePopup
		├── Managers/       - MenuManager, Toast, SoundManager, PopupManager, MenuRegistry
		└── Menus/          - Menu implementations (BuildMenu, SaveMenu, etc.)
]]

local UIFramework = {}

-- ============================================================================
-- LOAD CORE MODULES
-- ============================================================================
UIFramework.Theme = require(script.Parent.Core.Theme)
UIFramework.Styling = require(script.Parent.Core.Styling)
UIFramework.Animations = require(script.Parent.Core.Animations)
UIFramework.Effects = require(script.Parent.Core.Effects)
UIFramework.ThemeOverrides = require(script.Parent.Core.ThemeOverrides)

-- ============================================================================
-- LOAD LAYOUT MODULES
-- ============================================================================
UIFramework.DeviceDetection = require(script.Parent.Layout.DeviceDetection)
UIFramework.Grid = require(script.Parent.Layout.Grid)
UIFramework.ResponsiveScaling = require(script.Parent.Layout.ResponsiveScaling)
UIFramework.Preview3D = require(script.Parent.Layout.Preview3D)
UIFramework.LayoutDefaults = require(script.Parent.Layout.LayoutDefaults)
UIFramework.SceneUI = require(script.Parent.Layout.SceneUI)

-- ============================================================================
-- LOAD COMPONENT MODULES
-- ============================================================================
UIFramework.Components = require(script.Parent.Components.Components)
UIFramework.UIComponents = require(script.Parent.Components.UIComponents)
UIFramework.DefaultTools = require(script.Parent.Components.DefaultTools)
UIFramework.BaseMenu = require(script.Parent.Components.BaseMenu)
UIFramework.BasePopup = require(script.Parent.Components.BasePopup)
UIFramework.Slider = require(script.Parent.Components.Slider)
UIFramework.Toggle = require(script.Parent.Components.Toggle)

-- ============================================================================
-- LOAD MANAGER MODULES
-- ============================================================================
UIFramework.MenuManager = require(script.Parent.Managers.MenuManager)
UIFramework.Toast = require(script.Parent.Managers.Toast)
UIFramework.SoundManager = require(script.Parent.Managers.SoundManager)
UIFramework.PopupManager = require(script.Parent.Managers.PopupManager)
UIFramework.MenuRegistry = require(script.Parent.Managers.MenuRegistry)

-- ============================================================================
-- CONNECT INTERNAL REFERENCES
-- ============================================================================
-- MenuManager
UIFramework.MenuManager._animations = UIFramework.Animations
UIFramework.MenuManager._soundManager = UIFramework.SoundManager

-- Toast
UIFramework.Toast._soundManager = UIFramework.SoundManager

-- PopupManager
UIFramework.PopupManager._animations = UIFramework.Animations
UIFramework.PopupManager._soundManager = UIFramework.SoundManager
UIFramework.PopupManager._menuManager = UIFramework.MenuManager

-- MenuRegistry
UIFramework.MenuRegistry._menuManager = UIFramework.MenuManager
UIFramework.MenuRegistry._theme = UIFramework.Theme
UIFramework.MenuRegistry._animations = UIFramework.Animations

-- BaseMenu
UIFramework.BaseMenu._theme = UIFramework.Theme
UIFramework.BaseMenu._themeOverrides = UIFramework.ThemeOverrides
UIFramework.BaseMenu._animations = UIFramework.Animations
UIFramework.BaseMenu._soundManager = UIFramework.SoundManager
UIFramework.BaseMenu._menuManager = UIFramework.MenuManager

-- BasePopup
UIFramework.BasePopup._theme = UIFramework.Theme
UIFramework.BasePopup._themeOverrides = UIFramework.ThemeOverrides
UIFramework.BasePopup._animations = UIFramework.Animations
UIFramework.BasePopup._soundManager = UIFramework.SoundManager
UIFramework.BasePopup._popupManager = UIFramework.PopupManager

-- UIComponents
UIFramework.UIComponents._framework = UIFramework

-- Slider
UIFramework.Slider._framework = UIFramework

-- Toggle
UIFramework.Toggle._framework = UIFramework

-- SceneUI
UIFramework.SceneUI._menuManager = UIFramework.MenuManager
UIFramework.SceneUI._animations = UIFramework.Animations

-- Short aliases for common modules
UIFramework.Device = UIFramework.DeviceDetection
UIFramework.Responsive = UIFramework.ResponsiveScaling

-- ============================================================================
-- CONVENIENCE RE-EXPORTS (Frequently used functions)
-- ============================================================================

-- Colors
UIFramework.Colors = UIFramework.Theme.Colors

-- Styling
UIFramework.addCorner = UIFramework.Styling.addCorner
UIFramework.addStroke = UIFramework.Styling.addStroke
UIFramework.addPadding = UIFramework.Styling.addPadding
UIFramework.addPaddingCustom = UIFramework.Styling.addPaddingCustom
UIFramework.createImage = UIFramework.Styling.createImage
UIFramework.createBackgroundImage = UIFramework.Styling.createBackgroundImage
UIFramework.createImageButton = UIFramework.Styling.createImageButton

-- Animations
UIFramework.smoothTween = UIFramework.Animations.smoothTween
UIFramework.playBubbleSelect = UIFramework.Animations.playBubbleSelect
UIFramework.playBubbleDeselect = UIFramework.Animations.playBubbleDeselect
UIFramework.preparePopup = UIFramework.Animations.preparePopup
UIFramework.playPopupOpen = UIFramework.Animations.playPopupOpen
UIFramework.playPopupClose = UIFramework.Animations.playPopupClose
UIFramework.playRippleEffect = UIFramework.Animations.playRippleEffect

-- Grid
UIFramework.gridToUDim2 = UIFramework.Grid.gridToUDim2
UIFramework.gridSize = UIFramework.Grid.gridSize
UIFramework.gridPosition = UIFramework.Grid.gridPosition
UIFramework.gridCenteredX = UIFramework.Grid.gridCenteredX
UIFramework.gridBottomCentered = UIFramework.Grid.gridBottomCentered
UIFramework.gridAboveBottom = UIFramework.Grid.gridAboveBottom

-- Device Detection
UIFramework.getDeviceType = UIFramework.DeviceDetection.getDeviceType
UIFramework.isTouchDevice = UIFramework.DeviceDetection.isTouchDevice
UIFramework.DeviceType = UIFramework.DeviceDetection.DeviceType

-- Responsive Scaling
UIFramework.getViewportSize = UIFramework.ResponsiveScaling.getViewportSize
UIFramework.getScale = UIFramework.ResponsiveScaling.getScale
UIFramework.setupResponsiveScaling = UIFramework.ResponsiveScaling.setupResponsiveScaling
UIFramework.onViewportChanged = UIFramework.ResponsiveScaling.onViewportChanged
UIFramework.offViewportChanged = UIFramework.ResponsiveScaling.offViewportChanged

-- Components
UIFramework.registerComponent = UIFramework.Components.registerComponent
UIFramework.getComponentBounds = UIFramework.Components.getComponentBounds

-- 3D Preview
UIFramework.create3DPreview = UIFramework.Preview3D.create3DPreview

-- Default Tools
UIFramework.getDefaultTools = UIFramework.DefaultTools.getDefaultTools
UIFramework.ToolColors = UIFramework.DefaultTools.ToolColors

-- Slider
UIFramework.createSlider = UIFramework.Slider.create

-- Toggle
UIFramework.createToggle = UIFramework.Toggle.create

-- UIComponents helpers
UIFramework.createScrollContainer = UIFramework.UIComponents.createScrollContainer
UIFramework.createPopupHeader = UIFramework.UIComponents.createPopupHeader
UIFramework.addHoverEffect = UIFramework.UIComponents.addHoverEffect
UIFramework.createToggleRow = UIFramework.UIComponents.createToggleRow

-- Layout Defaults
UIFramework.getDeviceConfig = UIFramework.LayoutDefaults.getDeviceConfig
UIFramework.getMenuPreset = UIFramework.LayoutDefaults.getMenuPreset
UIFramework.getMenuSize = UIFramework.LayoutDefaults.getMenuSize

-- Menu Manager (use UIFramework.MenuManager directly for full API)
UIFramework.registerMenu = UIFramework.MenuManager.registerMenu  -- Simple registration with auto-animations
UIFramework.createMenuAPI = UIFramework.MenuManager.createAPI    -- Generate open/close/toggle for modules

-- Toast notifications (use UIFramework.Toast directly for full API)
UIFramework.showToast = UIFramework.Toast.show
UIFramework.showToastWithAction = UIFramework.Toast.showWithAction

-- Sound Manager (use UIFramework.SoundManager directly for full API)
UIFramework.playSound = UIFramework.SoundManager.play

-- Effects (use UIFramework.Effects directly for full API)
UIFramework.playShimmer = UIFramework.Effects.playShimmer
UIFramework.playPulse = UIFramework.Effects.playPulse
UIFramework.playShake = UIFramework.Effects.playShake
UIFramework.applyGlow = UIFramework.Effects.applyGlow

-- SceneUI (for scene-based UI elements in ForAvilip folder)
UIFramework.getSceneFolder = UIFramework.SceneUI.getSceneFolder
UIFramework.cloneSceneUI = UIFramework.SceneUI.clone
UIFramework.findByPath = UIFramework.SceneUI.findByPath
UIFramework.wireButton = UIFramework.SceneUI.wireButton
UIFramework.wireCloseButton = UIFramework.SceneUI.wireCloseButton
UIFramework.createSceneMenu = UIFramework.SceneUI.createMenu
UIFramework.spinTo = UIFramework.SceneUI.spinTo

-- ============================================================================
-- HELPER: Create Extended Colors
-- ============================================================================
-- Create a colors table with Theme.Colors + ToolColors merged
-- @param extraColors: Optional additional colors to include
-- @return table: Merged colors table
function UIFramework.createColors(extraColors)
	local merged = {}

	-- Start with theme colors
	for k, v in pairs(UIFramework.Theme.Colors) do
		merged[k] = v
	end

	-- Add tool colors
	for k, v in pairs(UIFramework.DefaultTools.ToolColors) do
		merged[k] = v
	end

	-- Add any extra colors
	if extraColors then
		for k, v in pairs(extraColors) do
			merged[k] = v
		end
	end

	return merged
end

return UIFramework
