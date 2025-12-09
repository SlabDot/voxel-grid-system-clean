--[[
	PopupManager - Modal popup layer management

	Handles modal popups that appear on top of everything else:
	- Creates/manages dim overlay
	- Blocks input to lower layers
	- ESC key closes top popup
	- Integrates with MenuManager for coordination

	Usage:
		local PopupManager = require(ReplicatedStorage.UIFramework.Managers.PopupManager)
		PopupManager.initialize(screenGui)
		PopupManager.showPopup(popupFrame)
		PopupManager.hidePopup(popupFrame)
]]

local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local PopupManager = {}

-- Will be set by UIFramework
PopupManager._animations = nil
PopupManager._soundManager = nil
PopupManager._menuManager = nil

-- ============================================================================
-- STATE
-- ============================================================================

local screenGui = nil
local popupStack = {}  -- Stack of open popups (for nested popups)
local isInitialized = false
local escapeConnection = nil

-- ============================================================================
-- INITIALIZATION
-- ============================================================================

-- Initialize the popup manager
-- @param gui: The ScreenGui to use
-- NOTE: Dim overlay is now handled by UIFramework.createFocusMode (shared overlay)
-- Each menu creates its own focusMode API that shares the same overlay
function PopupManager.initialize(gui)
	if isInitialized then return end

	screenGui = gui

	-- NOTE: No longer creating PopupDimOverlay here
	-- All menus use UIFramework.createFocusMode() which shares a single overlay
	-- This prevents duplicate overlays

	-- Setup ESC key to close popups
	escapeConnection = UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed then return end

		if input.KeyCode == Enum.KeyCode.Escape then
			if #popupStack > 0 then
				local topPopup = popupStack[#popupStack]
				if topPopup.closeOnEscape ~= false then
					PopupManager.hidePopup(topPopup.frame)
				end
			end
		end
	end)

	isInitialized = true
end

-- ============================================================================
-- DIM OVERLAY (Handled by UIFramework.createFocusMode - shared overlay)
-- ============================================================================
-- NOTE: Dim overlay is now managed by each menu via UIFramework.createFocusMode()
-- which shares a single overlay instance. No overlay code needed here.

-- ============================================================================
-- POPUP MANAGEMENT
-- ============================================================================

-- Show a popup
-- @param frame: The popup frame to show
-- @param options: Optional configuration
--   - closeOnOverlayClick: Close when clicking overlay (default true)
--   - closeOnEscape: Close when pressing ESC (default true)
--   - playSound: Play open sound (default true)
--   - onClose: Callback when popup closes
function PopupManager.showPopup(frame, options)
	options = options or {}

	if not isInitialized then
		warn("[PopupManager] Not initialized. Call initialize() first.")
		return
	end

	-- Check if popup is already open
	for _, popup in ipairs(popupStack) do
		if popup.frame == frame then
			return  -- Already open
		end
	end

	-- Add to stack
	table.insert(popupStack, {
		frame = frame,
		closeOnOverlayClick = options.closeOnOverlayClick ~= false,
		closeOnEscape = options.closeOnEscape ~= false,
		onClose = options.onClose,
	})

	-- NOTE: Overlay is handled by each menu's focusMode (shared)

	-- Play sound
	if options.playSound ~= false and PopupManager._soundManager then
		PopupManager._soundManager.playPopupOpen()
	end

	-- Set ZIndex above overlay
	frame.ZIndex = 100 + #popupStack

	-- Show with animation
	if PopupManager._animations then
		PopupManager._animations.playPopupOpen(frame)
	else
		frame.Visible = true
	end
end

-- Hide a popup
-- @param frame: The popup frame to hide (optional, hides top popup if nil)
function PopupManager.hidePopup(frame)
	if #popupStack == 0 then return end

	local popupIndex = nil
	local popupData = nil

	if frame then
		-- Find specific popup in stack
		for i, popup in ipairs(popupStack) do
			if popup.frame == frame then
				popupIndex = i
				popupData = popup
				break
			end
		end
	else
		-- Hide top popup
		popupIndex = #popupStack
		popupData = popupStack[popupIndex]
		frame = popupData.frame
	end

	if not popupData then return end

	-- Remove from stack
	table.remove(popupStack, popupIndex)

	-- Play sound
	if PopupManager._soundManager then
		PopupManager._soundManager.playPopupClose()
	end

	-- Hide with animation
	if PopupManager._animations then
		PopupManager._animations.playPopupClose(frame, function()
			-- Call onClose callback
			if popupData.onClose then
				popupData.onClose()
			end
		end)
	else
		frame.Visible = false
		if popupData.onClose then
			popupData.onClose()
		end
	end

	-- NOTE: Overlay is handled by each menu's focusMode (shared)
end

-- Hide all popups
function PopupManager.hideAll()
	while #popupStack > 0 do
		PopupManager.hidePopup()
	end
end

-- ============================================================================
-- QUERIES
-- ============================================================================

-- Check if a popup is open
-- @param frame: Optional specific popup frame to check
-- @return boolean
function PopupManager.isPopupOpen(frame)
	if frame then
		for _, popup in ipairs(popupStack) do
			if popup.frame == frame then
				return true
			end
		end
		return false
	else
		return #popupStack > 0
	end
end

-- Get the top popup
-- @return Frame or nil
function PopupManager.getTopPopup()
	if #popupStack > 0 then
		return popupStack[#popupStack].frame
	end
	return nil
end

-- Get popup count
-- @return number
function PopupManager.getPopupCount()
	return #popupStack
end

-- ============================================================================
-- CLEANUP
-- ============================================================================

-- Cleanup and disconnect
function PopupManager.cleanup()
	if escapeConnection then
		escapeConnection:Disconnect()
		escapeConnection = nil
	end

	popupStack = {}
	isInitialized = false
end

return PopupManager
