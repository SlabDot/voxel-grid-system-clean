--[[
	DefaultTools - Default tool definitions for building UIs

	Contains the standard Build/Delete/Config tools and their colors.
	UIs can use these directly or extend them.
]]

local DefaultTools = {}

-- ============================================================================
-- TOOL COLORS
-- ============================================================================
-- Colors specific to tools (extend Theme.Colors with these)
DefaultTools.ToolColors = {
	-- Main tools
	BuildTool = Color3.fromRGB(251, 191, 36),    -- Yellow/Gold
	DeleteTool = Color3.fromRGB(239, 68, 68),    -- Red
	ConfigTool = Color3.fromRGB(156, 163, 175),  -- Gray

	-- Action buttons (R, Q, C)
	RotateBtn = Color3.fromRGB(251, 146, 60),    -- Orange
	ToggleOpenBtn = Color3.fromRGB(34, 197, 94), -- Green (open state)
	ToggleCloseBtn = Color3.fromRGB(239, 68, 68),-- Red (close state)
	CopyBtn = Color3.fromRGB(59, 130, 246),      -- Blue
}

-- ============================================================================
-- GET DEFAULT TOOLS
-- ============================================================================
-- Get the default tools array for a toolbar
-- @param Colors: Colors table that includes ToolColors (use Theme.extend(ToolColors))
-- @return array: Array of tool definitions
function DefaultTools.getDefaultTools(Colors)
	return {
		{id = "build", name = "Build", icon = "+", color = Colors.BuildTool, key = "1"},
		{id = "delete", name = "Delete", icon = "-", color = Colors.DeleteTool, key = "2"},
		{id = "config", name = "Config", icon = "?", color = Colors.ConfigTool, key = "3"},
	}
end

-- ============================================================================
-- CREATE TOOL
-- ============================================================================
-- Create a custom tool definition
-- @param id: Unique tool identifier
-- @param name: Display name
-- @param icon: Icon (text symbol or rbxassetid://...)
-- @param color: Tool color
-- @param key: Optional keyboard shortcut (e.g., "4")
-- @return table: Tool definition
function DefaultTools.createTool(id, name, icon, color, key)
	return {
		id = id,
		name = name,
		icon = icon,
		color = color,
		key = key,
	}
end

return DefaultTools
