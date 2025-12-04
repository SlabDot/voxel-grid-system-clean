--[[
	ResponsiveScaling - Viewport-based UI scaling system

	Handles responsive UI scaling based on screen size:
	- Automatic scale calculation
	- Viewport change callbacks
	- Size and value scaling utilities
]]

local Workspace = game:GetService("Workspace")

local ResponsiveScaling = {}

-- ============================================================================
-- SCALING CONSTANTS
-- ============================================================================
-- Reference resolution for scaling (designed at 1920x1080)
ResponsiveScaling.REFERENCE_WIDTH = 1920
ResponsiveScaling.REFERENCE_HEIGHT = 1080
ResponsiveScaling.MIN_SCALE = 0.6
ResponsiveScaling.MAX_SCALE = 1.0

-- Current viewport info
ResponsiveScaling.viewport = {
	width = 1920,
	height = 1080,
	scale = 1,
}

-- Callbacks registered for viewport changes
local viewportCallbacks = {}

-- ============================================================================
-- GET VIEWPORT SIZE
-- ============================================================================
-- Get current viewport size from camera
-- @return Vector2: Viewport dimensions
function ResponsiveScaling.getViewportSize()
	local camera = Workspace.CurrentCamera
	if camera then
		return camera.ViewportSize
	end
	return Vector2.new(1920, 1080)
end

-- ============================================================================
-- GET SCALE
-- ============================================================================
-- Calculate responsive scale factor based on viewport
-- @return number: Scale factor (clamped to MIN_SCALE - MAX_SCALE)
function ResponsiveScaling.getScale()
	local viewportSize = ResponsiveScaling.getViewportSize()
	local widthScale = viewportSize.X / ResponsiveScaling.REFERENCE_WIDTH
	local heightScale = viewportSize.Y / ResponsiveScaling.REFERENCE_HEIGHT
	local scale = math.min(widthScale, heightScale)
	return math.clamp(scale, ResponsiveScaling.MIN_SCALE, ResponsiveScaling.MAX_SCALE)
end

-- ============================================================================
-- ON VIEWPORT CHANGED
-- ============================================================================
-- Register a callback to be called when viewport changes
-- @param id: Unique identifier for the callback
-- @param callback: Function to call with (viewportWidth, viewportHeight, scale)
function ResponsiveScaling.onViewportChanged(id, callback)
	viewportCallbacks[id] = callback
end

-- ============================================================================
-- OFF VIEWPORT CHANGED
-- ============================================================================
-- Unregister a viewport change callback
-- @param id: Unique identifier for the callback to remove
function ResponsiveScaling.offViewportChanged(id)
	viewportCallbacks[id] = nil
end

-- ============================================================================
-- SETUP RESPONSIVE SCALING
-- ============================================================================
-- Setup responsive scaling for a ScreenGui
-- Automatically adjusts UIScale based on viewport size
-- @param screenGui: The ScreenGui to make responsive
-- @return uiScale: The UIScale object
function ResponsiveScaling.setupResponsiveScaling(screenGui)
	local camera = Workspace.CurrentCamera

	-- Create UIScale if it doesn't exist
	local uiScale = screenGui:FindFirstChild("ResponsiveScale")
	if not uiScale then
		uiScale = Instance.new("UIScale")
		uiScale.Name = "ResponsiveScale"
		uiScale.Parent = screenGui
	end

	-- Function to update scale based on viewport
	local function updateScale()
		local viewportSize = camera.ViewportSize
		local widthScale = viewportSize.X / ResponsiveScaling.REFERENCE_WIDTH
		local heightScale = viewportSize.Y / ResponsiveScaling.REFERENCE_HEIGHT

		-- Use the smaller scale to ensure UI fits on screen
		local scale = math.min(widthScale, heightScale)

		-- Clamp to min/max
		scale = math.clamp(scale, ResponsiveScaling.MIN_SCALE, ResponsiveScaling.MAX_SCALE)

		uiScale.Scale = scale

		-- Update stored viewport info
		ResponsiveScaling.viewport.width = viewportSize.X
		ResponsiveScaling.viewport.height = viewportSize.Y
		ResponsiveScaling.viewport.scale = scale

		-- Notify all registered callbacks
		for _, callback in pairs(viewportCallbacks) do
			task.spawn(callback, viewportSize.X, viewportSize.Y, scale)
		end
	end

	-- Initial update
	updateScale()

	-- Connect to viewport size changes
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)

	return uiScale
end

-- ============================================================================
-- RESPONSIVE SIZE
-- ============================================================================
-- Calculate a responsive size based on viewport
-- Uses scale-based sizing with pixel constraints
-- @param baseWidth: Base width in pixels (at 1920x1080)
-- @param baseHeight: Base height in pixels (at 1920x1080)
-- @param maxWidthPercent: Maximum width as percentage of viewport (0-1)
-- @param maxHeightPercent: Maximum height as percentage of viewport (0-1)
-- @return UDim2: Responsive size
function ResponsiveScaling.responsiveSize(baseWidth, baseHeight, maxWidthPercent, maxHeightPercent)
	local viewport = ResponsiveScaling.getViewportSize()
	local scale = ResponsiveScaling.getScale()

	-- Scale base dimensions
	local scaledWidth = baseWidth * scale
	local scaledHeight = baseHeight * scale

	-- Apply max constraints based on viewport
	if maxWidthPercent then
		local maxWidth = viewport.X * maxWidthPercent
		scaledWidth = math.min(scaledWidth, maxWidth)
	end

	if maxHeightPercent then
		local maxHeight = viewport.Y * maxHeightPercent
		scaledHeight = math.min(scaledHeight, maxHeight)
	end

	return UDim2.new(0, scaledWidth, 0, scaledHeight)
end

-- ============================================================================
-- RESPONSIVE VALUE
-- ============================================================================
-- Get responsive value scaled to viewport
-- @param baseValue: Base value in pixels (at 1920x1080)
-- @return number: Scaled value
function ResponsiveScaling.responsiveValue(baseValue)
	return baseValue * ResponsiveScaling.getScale()
end

-- ============================================================================
-- RESPONSIVE UDIM2
-- ============================================================================
-- Create a UDim2 with responsive pixel values
-- @param xScale: X scale (0-1)
-- @param xOffset: X offset in pixels (will be scaled)
-- @param yScale: Y scale (0-1)
-- @param yOffset: Y offset in pixels (will be scaled)
-- @return UDim2
function ResponsiveScaling.responsiveUDim2(xScale, xOffset, yScale, yOffset)
	local scale = ResponsiveScaling.getScale()
	return UDim2.new(xScale, xOffset * scale, yScale, yOffset * scale)
end

return ResponsiveScaling
