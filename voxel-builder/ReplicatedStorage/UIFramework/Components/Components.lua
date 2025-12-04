--[[
	Components - Component registry for relative positioning

	Allows UI components to register themselves and query other
	components' bounds for relative positioning.
]]

local Components = {}

-- Storage for registered components
Components.components = {}

-- ============================================================================
-- REGISTER COMPONENT
-- ============================================================================
-- Register a component for tracking
-- @param name: Unique name for the component
-- @param frame: The GuiObject to register
function Components.registerComponent(name, frame)
	Components.components[name] = frame
end

-- ============================================================================
-- UNREGISTER COMPONENT
-- ============================================================================
-- Unregister a component
-- @param name: Name of the component to unregister
function Components.unregisterComponent(name)
	Components.components[name] = nil
end

-- ============================================================================
-- GET COMPONENT
-- ============================================================================
-- Get a registered component by name
-- @param name: Name of the component
-- @return GuiObject or nil
function Components.getComponent(name)
	return Components.components[name]
end

-- ============================================================================
-- GET COMPONENT BOUNDS
-- ============================================================================
-- Get component bounds (absolute position and size)
-- @param name: Name of the component
-- @return table with bounds info or nil if not found
function Components.getComponentBounds(name)
	local frame = Components.components[name]
	if not frame then return nil end

	local pos = frame.AbsolutePosition
	local size = frame.AbsoluteSize

	return {
		frame = frame,
		x = pos.X,
		y = pos.Y,
		width = size.X,
		height = size.Y,
		top = pos.Y,
		bottom = pos.Y + size.Y,
		left = pos.X,
		right = pos.X + size.X,
	}
end

-- ============================================================================
-- CLEAR ALL
-- ============================================================================
-- Clear all registered components
function Components.clearAll()
	Components.components = {}
end

return Components
