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

-- ============================================================================
-- CREATE IMAGE
-- ============================================================================
-- Create an ImageLabel with optional aspect ratio preservation
-- @param config: Table with image configuration
--   - name: Name of the ImageLabel
--   - image: rbxassetid://xxx or empty string
--   - size: UDim2 size
--   - position: UDim2 position
--   - transparency: Image transparency (0-1)
--   - scaleType: Enum.ScaleType (default Stretch)
--   - preserveAspectRatio: boolean to add UIAspectRatioConstraint
--   - aspectRatio: number for aspect ratio (default 1)
--   - cornerRadius: optional corner radius
--   - parent: optional parent instance
--   - zIndex: optional z-index
-- @return ImageLabel: The created image instance
function Styling.createImage(config)
	local img = Instance.new("ImageLabel")
	img.Name = config.name or "Image"
	img.Size = config.size or UDim2.new(1, 0, 1, 0)
	img.Position = config.position or UDim2.new(0, 0, 0, 0)
	img.BackgroundTransparency = 1
	img.Image = config.image or ""
	img.ScaleType = config.scaleType or Enum.ScaleType.Stretch
	img.ImageTransparency = config.transparency or 0

	if config.anchorPoint then
		img.AnchorPoint = config.anchorPoint
	end

	if config.zIndex then
		img.ZIndex = config.zIndex
	end

	if config.preserveAspectRatio then
		local aspect = Instance.new("UIAspectRatioConstraint")
		aspect.AspectRatio = config.aspectRatio or 1
		aspect.AspectType = Enum.AspectType.FitWithinMaxSize
		aspect.Parent = img
	end

	if config.cornerRadius then
		Styling.addCorner(img, config.cornerRadius)
	end

	if config.parent then
		img.Parent = config.parent
	end

	return img
end

-- ============================================================================
-- CREATE BACKGROUND IMAGE
-- ============================================================================
-- Create a background image that fills parent (for menu backgrounds)
-- @param parent: The parent GuiObject
-- @param imageId: rbxassetid://xxx string
-- @param transparency: Image transparency (default 0)
-- @param scaleType: Enum.ScaleType (default Slice for 9-slice, Stretch otherwise)
-- @return ImageLabel: The created background image
function Styling.createBackgroundImage(parent, imageId, transparency, scaleType)
	local bg = Instance.new("ImageLabel")
	bg.Name = "BackgroundImage"
	bg.Size = UDim2.new(1, 0, 1, 0)
	bg.Position = UDim2.new(0, 0, 0, 0)
	bg.BackgroundTransparency = 1
	bg.Image = imageId or ""
	bg.ImageTransparency = transparency or 0
	bg.ScaleType = scaleType or Enum.ScaleType.Stretch
	bg.ZIndex = 0  -- Behind other content
	bg.Parent = parent
	return bg
end

-- ============================================================================
-- CREATE IMAGE BUTTON
-- ============================================================================
-- Create an ImageButton with hover effects
-- @param config: Table with button configuration
--   - name: Name of the ImageButton
--   - image: rbxassetid://xxx
--   - hoverImage: optional different image on hover
--   - size: UDim2 size
--   - position: UDim2 position
--   - transparency: Image transparency
--   - cornerRadius: optional corner radius
--   - parent: optional parent instance
--   - onClick: optional click callback
-- @return ImageButton: The created image button
function Styling.createImageButton(config)
	local btn = Instance.new("ImageButton")
	btn.Name = config.name or "ImageButton"
	btn.Size = config.size or UDim2.new(0, 50, 0, 50)
	btn.Position = config.position or UDim2.new(0, 0, 0, 0)
	btn.BackgroundTransparency = 1
	btn.Image = config.image or ""
	btn.ImageTransparency = config.transparency or 0
	btn.AutoButtonColor = false

	if config.anchorPoint then
		btn.AnchorPoint = config.anchorPoint
	end

	if config.zIndex then
		btn.ZIndex = config.zIndex
	end

	if config.cornerRadius then
		Styling.addCorner(btn, config.cornerRadius)
	end

	-- Hover effects
	local normalImage = config.image or ""
	local hoverImage = config.hoverImage or normalImage

	btn.MouseEnter:Connect(function()
		if hoverImage ~= normalImage then
			btn.Image = hoverImage
		end
		btn.ImageTransparency = math.max(0, (config.transparency or 0) - 0.1)
	end)

	btn.MouseLeave:Connect(function()
		btn.Image = normalImage
		btn.ImageTransparency = config.transparency or 0
	end)

	if config.onClick then
		btn.MouseButton1Click:Connect(config.onClick)
	end

	if config.parent then
		btn.Parent = config.parent
	end

	return btn
end

return Styling
