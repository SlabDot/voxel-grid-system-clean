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

-- ============================================================================
-- HELPER: Create Focus Mode (dim overlay behind popups)
-- ============================================================================
-- Returns a shared dim overlay API - all menus share ONE overlay
-- @param popupFrame: The popup frame (unused, kept for API compatibility)
-- @param screenGui: The ScreenGui to parent the overlay to
-- @return table: { show(), hide(), destroy() }

-- Shared overlay state
local sharedFocusOverlay = nil
local focusOverlayRefCount = 0

function UIFramework.createFocusMode(popupFrame, screenGui)
	local TweenService = game:GetService("TweenService")

	-- Create shared overlay only once
	if not sharedFocusOverlay or not sharedFocusOverlay.Parent then
		sharedFocusOverlay = Instance.new("Frame")
		sharedFocusOverlay.Name = "FocusModeOverlay"
		sharedFocusOverlay.Size = UDim2.new(1, 0, 1, 0)
		sharedFocusOverlay.Position = UDim2.new(0, 0, 0, 0)
		sharedFocusOverlay.BackgroundColor3 = Color3.new(0, 0, 0)
		sharedFocusOverlay.BackgroundTransparency = 1
		sharedFocusOverlay.BorderSizePixel = 0
		sharedFocusOverlay.ZIndex = 50  -- Fixed ZIndex for overlay
		sharedFocusOverlay.Visible = false
		sharedFocusOverlay.Parent = screenGui

		-- Input blocker (prevents clicks through overlay)
		local blocker = Instance.new("TextButton")
		blocker.Name = "InputBlocker"
		blocker.Size = UDim2.new(1, 0, 1, 0)
		blocker.BackgroundTransparency = 1
		blocker.Text = ""
		blocker.AutoButtonColor = false
		blocker.Parent = sharedFocusOverlay

		focusOverlayRefCount = 0
	end

	-- Ensure popup frame appears ABOVE the overlay
	local function boostZIndex(element)
		if element:IsA("GuiObject") then
			-- Only boost if not already boosted (check if < 100)
			if element.ZIndex < 100 then
				element.ZIndex = element.ZIndex + 100
			end
		end
	end

	if popupFrame then
		boostZIndex(popupFrame)
		-- Boost all existing descendants
		for _, descendant in ipairs(popupFrame:GetDescendants()) do
			boostZIndex(descendant)
		end
		-- Also boost any future descendants (dynamic content)
		popupFrame.DescendantAdded:Connect(function(descendant)
			boostZIndex(descendant)
		end)
	end

	local api = {}
	local isShowing = false

	function api.show()
		if isShowing then return end
		isShowing = true
		focusOverlayRefCount = focusOverlayRefCount + 1

		sharedFocusOverlay.Visible = true

		local tween = TweenService:Create(sharedFocusOverlay,
			TweenInfo.new(0.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
			{ BackgroundTransparency = 0.5 }
		)
		tween:Play()
	end

	function api.hide()
		if not isShowing then return end
		isShowing = false
		focusOverlayRefCount = math.max(0, focusOverlayRefCount - 1)

		-- Only hide if no other menus are using it
		if focusOverlayRefCount == 0 then
			local tween = TweenService:Create(sharedFocusOverlay,
				TweenInfo.new(0.15, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
				{ BackgroundTransparency = 1 }
			)
			tween:Play()
			tween.Completed:Once(function()
				if focusOverlayRefCount == 0 then
					sharedFocusOverlay.Visible = false
				end
			end)
		end
	end

	function api.destroy()
		-- Just hide, don't destroy shared overlay
		api.hide()
	end

	return api
end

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
