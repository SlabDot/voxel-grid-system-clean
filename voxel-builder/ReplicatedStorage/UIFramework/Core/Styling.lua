--[[
	Styling - UI styling helpers

	Contains functions for adding common UI styling elements:
	- Rounded corners
	- Borders/strokes
	- Padding
]]

local Theme = require(script.Parent.Theme)

local Styling = {}

-- ============================================================================
-- ADD CORNER
-- ============================================================================
-- Add rounded corners to a UI element
-- @param parent: The GuiObject to add corners to
-- @param radius: Corner radius in pixels (default 8)
-- @return UICorner: The created corner instance
function Styling.addCorner(parent, radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius or Theme.Radius.MD)
	corner.Parent = parent
	return corner
end

-- ============================================================================
-- ADD STROKE
-- ============================================================================
-- Add stroke/border to a UI element
-- @param parent: The GuiObject to add stroke to
-- @param color: Stroke color (default Theme.Colors.SlotBorder)
-- @param thickness: Stroke thickness in pixels (default 2)
-- @return UIStroke: The created stroke instance
function Styling.addStroke(parent, color, thickness)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color or Theme.Colors.SlotBorder
	stroke.Thickness = thickness or 2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border  -- Render outside corners
	stroke.Parent = parent
	return stroke
end

-- ============================================================================
-- ADD PADDING
-- ============================================================================
-- Add uniform padding to a UI element
-- @param parent: The GuiObject to add padding to
-- @param padding: Padding in pixels (applied to all sides)
-- @return UIPadding: The created padding instance
function Styling.addPadding(parent, padding)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, padding)
	pad.PaddingBottom = UDim.new(0, padding)
	pad.PaddingLeft = UDim.new(0, padding)
	pad.PaddingRight = UDim.new(0, padding)
	pad.Parent = parent
	return pad
end

-- ============================================================================
-- ADD PADDING CUSTOM
-- ============================================================================
-- Add custom padding to a UI element (different values per side)
-- @param parent: The GuiObject to add padding to
-- @param top, bottom, left, right: Padding values in pixels
-- @return UIPadding: The created padding instance
function Styling.addPaddingCustom(parent, top, bottom, left, right)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, top or 0)
	pad.PaddingBottom = UDim.new(0, bottom or 0)
	pad.PaddingLeft = UDim.new(0, left or 0)
	pad.PaddingRight = UDim.new(0, right or 0)
	pad.Parent = parent
	return pad
end

return Styling
