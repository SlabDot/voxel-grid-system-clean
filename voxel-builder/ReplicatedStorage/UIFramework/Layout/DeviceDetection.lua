--[[
	DeviceDetection - Device type and input detection

	Detects the current device type (phone, tablet, PC, console)
	and provides utilities for input-aware UI design.
]]

local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local Workspace = game:GetService("Workspace")

local DeviceDetection = {}

-- ============================================================================
-- DEVICE TYPE ENUM
-- ============================================================================
DeviceDetection.DeviceType = {
	PHONE = "phone",
	TABLET = "tablet",
	PC = "pc",
	CONSOLE = "console",
}

-- Cached device type (computed once, reused)
local cachedDeviceType = nil

-- Local helper for viewport size (use ResponsiveScaling.getViewportSize for public API)
local function getViewportSize()
	local camera = Workspace.CurrentCamera
	if camera then
		return camera.ViewportSize
	end
	return Vector2.new(1920, 1080)
end

-- ============================================================================
-- GET DEVICE TYPE
-- ============================================================================
-- Detect current device type based on input capabilities and screen size
-- @return string: One of DeviceType values
function DeviceDetection.getDeviceType()
	-- Return cached value if available
	if cachedDeviceType then
		return cachedDeviceType
	end

	local viewport = getViewportSize()

	-- Check for gamepad-only (console)
	if UserInputService.GamepadEnabled
		and not UserInputService.MouseEnabled
		and not UserInputService.TouchEnabled then
		cachedDeviceType = DeviceDetection.DeviceType.CONSOLE
		return cachedDeviceType
	end

	-- Check for touch devices (mobile/tablet)
	if UserInputService.TouchEnabled then
		local minDimension = math.min(viewport.X, viewport.Y)
		local maxDimension = math.max(viewport.X, viewport.Y)

		-- Phone: smaller screens or narrow widths
		if minDimension < 500 or (maxDimension < 900 and viewport.X < 768) then
			cachedDeviceType = DeviceDetection.DeviceType.PHONE
		else
			cachedDeviceType = DeviceDetection.DeviceType.TABLET
		end
		return cachedDeviceType
	end

	cachedDeviceType = DeviceDetection.DeviceType.PC
	return cachedDeviceType
end

-- ============================================================================
-- IS TOUCH DEVICE
-- ============================================================================
-- Check if current device is touch-based (phone or tablet)
-- @return boolean: True if touch device
function DeviceDetection.isTouchDevice()
	local deviceType = DeviceDetection.getDeviceType()
	return deviceType == DeviceDetection.DeviceType.PHONE
		or deviceType == DeviceDetection.DeviceType.TABLET
end

-- ============================================================================
-- IS MOBILE
-- ============================================================================
-- Check if current device is a phone (smallest touch device)
-- @return boolean: True if phone
function DeviceDetection.isMobile()
	return DeviceDetection.getDeviceType() == DeviceDetection.DeviceType.PHONE
end

-- ============================================================================
-- IS CONSOLE
-- ============================================================================
-- Check if current device is a console (gamepad-only)
-- @return boolean: True if console
function DeviceDetection.isConsole()
	return DeviceDetection.getDeviceType() == DeviceDetection.DeviceType.CONSOLE
end

-- ============================================================================
-- GET SAFE AREA INSETS
-- ============================================================================
-- Get safe area insets (for notches, status bars, etc.)
-- @return table: { top, left, bottom, right } insets in pixels
function DeviceDetection.getSafeAreaInsets()
	local topInset = GuiService:GetGuiInset()
	return {
		top = topInset.Y,
		left = topInset.X,
		bottom = 0,
		right = 0,
	}
end

-- ============================================================================
-- CLEAR CACHE
-- ============================================================================
-- Clear the cached device type (useful if input changes at runtime)
function DeviceDetection.clearCache()
	cachedDeviceType = nil
end

return DeviceDetection
