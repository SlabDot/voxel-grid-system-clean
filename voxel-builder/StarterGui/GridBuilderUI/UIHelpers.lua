--[[
	UIHelpers - GridBuilderUI-specific helpers only

	This module contains ONLY GridBuilderUI-specific functionality:
	1. Grid layout definitions for toolbar/menu/popup (24x48 grid positions)
	2. Wrapped create3DPreview that uses UIState.state.viewportConnections

	For shared UI functions and device values, use UIFramework directly:
	- UIFramework.getDeviceConfig() for generic device values
	- UIFramework.getMenuPreset() for menu sizing
	- UIFramework.MenuManager for menu coordination
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Import shared UIFramework
local UIFramework = require(ReplicatedStorage.UIFramework.UIFramework)
local UIState = require(script.Parent.UIState)

local UIHelpers = {}

-- ============================================================================
-- 3D PREVIEW (Wrapper that uses UIState.state.viewportConnections)
-- ============================================================================
function UIHelpers.create3DPreview(object, parent, size)
	return UIFramework.Preview3D.create3DPreview(
		object,
		parent,
		size,
		UIState.state.viewportConnections
	)
end

-- ============================================================================
-- GRIDBUILDERUI-SPECIFIC: GRID LAYOUT DEFINITIONS
-- ============================================================================

-- Get grid layout values for different devices
-- Returns column spans and row positions for UI components
-- Grid is 24 columns x 48 rows
function UIHelpers.getGridLayout()
	local deviceType = UIFramework.getDeviceType()

	-- Grid layout definitions per device (24x48 grid)
	-- Note: buildMenu.gap must be large enough to fit actionButtons (rowSpan + bottomGap + extra)
	local layouts = {
		phone = {
			-- Toolbar: wide, at bottom (maxSize limits button size on large screens)
			toolbar = { colSpan = 22, rowSpan = 8, bottomOffset = 1, gap = 0.08, maxSize = 80 },
			-- ActionButtons: above toolbar, only visible when build tool selected
			-- elementSpacing: fixed pixel gap between UI elements (not based on button size)
			actionButtons = { rowSpan = 4, bottomGap = 0.1, elementSpacing = 8 },
			-- BuildMenu: almost full height, gap accounts for actionButtons
			buildMenu = { colSpan = 23, rowSpan = 38, gap = 1.5 },
			-- ConfigPopup: bottom sheet style
			configPopup = { colSpan = 23, rowSpan = 22, bottomOffset = 0.5 },
		},
		tablet = {
			toolbar = { colSpan = 12, rowSpan = 8, bottomOffset = 1, gap = 0.08, maxSize = 90 },
			actionButtons = { rowSpan = 5, bottomGap = 0.1, elementSpacing = 10 },
			buildMenu = { colSpan = 16, rowSpan = 36, gap = 1.5 },
			configPopup = { colSpan = 10, rowSpan = 20, bottomOffset = 0.5 },
		},
		pc = {
			toolbar = { colSpan = 9, rowSpan = 8, bottomOffset = 1, gap = 0.08, maxSize = 100 },
			actionButtons = { rowSpan = 5, bottomGap = 0.1, elementSpacing = 12 },
			buildMenu = { colSpan = 12, rowSpan = 36, gap = 1.5 },
			configPopup = { colSpan = 8, rowSpan = 20, bottomOffset = 0.5 },
		},
		console = {
			toolbar = { colSpan = 10, rowSpan = 9, bottomOffset = 1.5, gap = 0.08, maxSize = 110 },
			actionButtons = { rowSpan = 6, bottomGap = 0.1, elementSpacing = 14 },
			buildMenu = { colSpan = 12, rowSpan = 36, gap = 2 },
			configPopup = { colSpan = 9, rowSpan = 20, bottomOffset = 1 },
		},
	}

	return layouts[deviceType] or layouts.pc
end

-- ============================================================================
-- CALCULATE BOTTOM STACK HEIGHT
-- ============================================================================
-- Returns the total pixel height from bottom of screen to top of action buttons
-- This accounts for maxSize limits on toolbar and action buttons
-- @param includeActionButtons: whether to include action buttons in calculation
-- @return totalHeight: pixels from bottom, actualToolbarHeight, actualActionHeight
function UIHelpers.getBottomStackHeight(includeActionButtons)
	local UIFramework = require(ReplicatedStorage.UIFramework.UIFramework)
	local viewportSize = UIFramework.getViewportSize()
	local layout = UIHelpers.getGridLayout()
	local GRID_ROWS = 48

	-- Calculate actual toolbar height (with maxSize limit)
	local toolbarCalcSize = math.floor((layout.toolbar.rowSpan / GRID_ROWS) * viewportSize.Y)
	local toolbarMaxSize = layout.toolbar.maxSize or 100
	local actualToolbarHeight = math.min(toolbarCalcSize, toolbarMaxSize)

	-- Toolbar bottom offset in pixels
	local toolbarBottomOffset = (layout.toolbar.bottomOffset / GRID_ROWS) * viewportSize.Y

	-- Use elementSpacing from grid config instead of fixed 4px
	local elementGap = layout.actionButtons.elementSpacing or 12

	local totalHeight = actualToolbarHeight + toolbarBottomOffset
	local actualActionHeight = 0

	if includeActionButtons then
		-- Calculate actual action buttons height (with maxSize limit)
		local actionCalcSize = math.floor((layout.actionButtons.rowSpan / GRID_ROWS) * viewportSize.Y)
		local actionMaxSize = math.floor(toolbarMaxSize * 0.6)
		actualActionHeight = math.min(actionCalcSize, actionMaxSize)

		totalHeight = totalHeight + elementGap + actualActionHeight + elementGap
	end

	return totalHeight, actualToolbarHeight, actualActionHeight
end

-- ============================================================================
-- CALCULATE ACTION BUTTONS CENTER Y POSITION
-- ============================================================================
-- Returns the Y offset from bottom of screen for centering ActionButtons
-- between the MainToolbar top edge and BuildMenu bottom edge
-- @param actionButtonHeight: height of the action buttons container in pixels
-- @return centerY: offset from bottom of screen to position ActionButtons (centered)
function UIHelpers.getActionButtonsCenterY(actionButtonHeight)
	local UIFramework = require(ReplicatedStorage.UIFramework.UIFramework)
	local viewportSize = UIFramework.getViewportSize()
	local layout = UIHelpers.getGridLayout()
	local GRID_ROWS = 48

	local elementSpacing = layout.actionButtons.elementSpacing or 12

	-- Calculate toolbar top edge (from bottom of screen)
	local toolbarCalcSize = math.floor((layout.toolbar.rowSpan / GRID_ROWS) * viewportSize.Y)
	local toolbarMaxSize = layout.toolbar.maxSize or 100
	local actualToolbarHeight = math.min(toolbarCalcSize, toolbarMaxSize)
	local toolbarBottomOffset = (layout.toolbar.bottomOffset / GRID_ROWS) * viewportSize.Y
	local toolbarTopFromBottom = toolbarBottomOffset + actualToolbarHeight

	-- Calculate BuildMenu bottom edge (from bottom of screen)
	-- BuildMenu sits above the full bottom stack (toolbar + action buttons + gaps)
	local fullStackHeight = UIHelpers.getBottomStackHeight(true)
	local buildMenuBottomFromScreen = fullStackHeight + elementSpacing

	-- The gap where ActionButtons should be centered is between:
	-- - Bottom boundary: toolbarTopFromBottom + elementSpacing (above toolbar with gap)
	-- - Top boundary: buildMenuBottomFromScreen - elementSpacing (below menu with gap)
	local gapBottom = toolbarTopFromBottom + elementSpacing
	local gapTop = buildMenuBottomFromScreen - elementSpacing

	-- Center the action buttons in this gap
	-- centerY is the offset from screen bottom to the BOTTOM edge of ActionButtons
	local availableSpace = gapTop - gapBottom
	local centerY = gapBottom + (availableSpace - actionButtonHeight) / 2 + actionButtonHeight

	return centerY
end

return UIHelpers
