--[[
	UIComponents - Reusable UI component builders

	Reduces boilerplate by providing factory functions for common patterns:
	- createLabel: Text label with size constraints
	- createButton: Button with hover effects
	- createScrollGrid: Scrolling frame with grid layout
	- createCard: Generic card with click area
	- createBlockCard: Block preview card (for building games)
]]

local UIComponents = {}

-- Will be set by UIFramework to avoid circular deps
UIComponents._framework = nil

-- ============================================================================
-- LABEL WITH CONSTRAINTS
-- ============================================================================
function UIComponents.createLabel(config)
	local label = Instance.new("TextLabel")
	label.Name = config.name or "Label"
	label.Size = config.size or UDim2.new(1, 0, 0, 20)
	label.Position = config.position or UDim2.new(0, 0, 0, 0)
	label.AnchorPoint = config.anchor or Vector2.new(0, 0)
	label.BackgroundTransparency = 1
	label.Text = config.text or ""
	label.TextColor3 = config.color or Color3.new(1, 1, 1)
	label.TextScaled = true
	label.Font = config.font or Enum.Font.GothamMedium
	label.TextXAlignment = config.alignX or Enum.TextXAlignment.Left
	label.TextYAlignment = config.alignY or Enum.TextYAlignment.Center
	if config.truncate then
		label.TextTruncate = Enum.TextTruncate.AtEnd
	end
	label.Parent = config.parent

	if config.minSize or config.maxSize then
		local constraint = Instance.new("UITextSizeConstraint")
		constraint.MinTextSize = config.minSize or 8
		constraint.MaxTextSize = config.maxSize or 18
		constraint.Parent = label
	end

	return label
end

-- ============================================================================
-- BUTTON WITH HOVER
-- ============================================================================
function UIComponents.createButton(config)
	local fw = UIComponents._framework
	local btn = Instance.new("TextButton")
	btn.Name = config.name or "Button"
	btn.Size = config.size or UDim2.new(0, 100, 0, 32)
	btn.Position = config.position or UDim2.new(0, 0, 0, 0)
	btn.AnchorPoint = config.anchor or Vector2.new(0, 0)
	btn.BackgroundColor3 = config.bgColor or Color3.fromRGB(40, 40, 50)
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = false
	btn.Text = config.text or ""
	btn.TextColor3 = config.textColor or Color3.new(1, 1, 1)
	btn.TextScaled = config.textScaled ~= false
	btn.Font = config.font or Enum.Font.GothamBold
	btn.Parent = config.parent

	if config.cornerRadius and fw then
		fw.addCorner(btn, config.cornerRadius)
	end

	if config.minSize or config.maxSize then
		local constraint = Instance.new("UITextSizeConstraint")
		constraint.MinTextSize = config.minSize or 9
		constraint.MaxTextSize = config.maxSize or 14
		constraint.Parent = btn
	end

	-- Hover effects
	if config.hoverColor and fw then
		local originalBg = btn.BackgroundColor3
		btn.MouseEnter:Connect(function()
			fw.smoothTween(btn, {BackgroundColor3 = config.hoverColor}):Play()
		end)
		btn.MouseLeave:Connect(function()
			fw.smoothTween(btn, {BackgroundColor3 = originalBg}):Play()
		end)
	end

	-- Sound integration
	if config.playSound ~= false and fw and fw.SoundManager then
		btn.MouseButton1Click:Connect(function()
			fw.SoundManager.playButtonClick()
		end)
	end

	-- Hover sound (optional)
	if config.playHoverSound and fw and fw.SoundManager then
		btn.MouseEnter:Connect(function()
			fw.SoundManager.playButtonHover()
		end)
	end

	if config.onClick then
		btn.MouseButton1Click:Connect(config.onClick)
	end

	return btn
end

-- ============================================================================
-- SCROLLING GRID
-- ============================================================================
function UIComponents.createScrollGrid(config)
	local fw = UIComponents._framework

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = config.name or "ScrollGrid"
	scroll.Size = config.size or UDim2.new(1, 0, 1, 0)
	scroll.Position = config.position or UDim2.new(0, 0, 0, 0)
	scroll.BackgroundTransparency = 1
	scroll.ScrollBarThickness = config.scrollBarThickness or 4
	scroll.ScrollBarImageColor3 = config.scrollBarColor or Color3.fromRGB(60, 60, 80)
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.BorderSizePixel = 0
	scroll.Parent = config.parent

	local grid = Instance.new("UIGridLayout")
	grid.Name = "GridLayout"
	grid.CellSize = config.cellSize or UDim2.new(0, 90, 0, 108)
	grid.CellPadding = config.cellPadding or UDim2.new(0, 6, 0, 6)
	grid.HorizontalAlignment = config.hAlign or Enum.HorizontalAlignment.Left
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = scroll

	return scroll, grid
end

-- ============================================================================
-- GENERIC CARD
-- ============================================================================
function UIComponents.createCard(config)
	local fw = UIComponents._framework

	local card = Instance.new("Frame")
	card.Name = config.name or "Card"
	card.Size = config.size or UDim2.new(1, 0, 1, 0)
	card.Position = config.position or UDim2.new(0, 0, 0, 0)
	card.BackgroundColor3 = config.bgColor or Color3.fromRGB(35, 35, 45)
	card.BorderSizePixel = 0
	card.Parent = config.parent

	if config.cornerRadius and fw then
		fw.addCorner(card, config.cornerRadius)
	end

	-- Optional click area with hover
	if config.onClick or config.hoverColor then
		local clickArea = Instance.new("TextButton")
		clickArea.Name = "ClickArea"
		clickArea.Size = UDim2.new(1, 0, 1, 0)
		clickArea.BackgroundTransparency = 1
		clickArea.Text = ""
		clickArea.Parent = card

		if config.onClick then
			clickArea.MouseButton1Click:Connect(config.onClick)
		end

		if config.hoverColor and fw then
			local originalBg = card.BackgroundColor3
			clickArea.MouseEnter:Connect(function()
				fw.smoothTween(card, {BackgroundColor3 = config.hoverColor}):Play()
			end)
			clickArea.MouseLeave:Connect(function()
				fw.smoothTween(card, {BackgroundColor3 = originalBg}):Play()
			end)
		end
	end

	return card
end

-- ============================================================================
-- BLOCK CARD (for building games)
-- ============================================================================
function UIComponents.createBlockCard(config)
	local fw = UIComponents._framework
	local template = config.template
	local info = config.info or {}
	local colors = config.colors

	local card = Instance.new("Frame")
	card.Name = template.Name
	card.Size = UDim2.new(1, 0, 1, 0)
	card.BackgroundColor3 = colors.SlotBg
	card.Parent = config.parent

	if fw then fw.addCorner(card, 8) end

	-- Selection stroke (green highlight when selected)
	local selectionStroke = Instance.new("UIStroke")
	selectionStroke.Name = "SelectionStroke"
	selectionStroke.Color = Color3.fromRGB(0, 200, 80)  -- Bright green
	selectionStroke.Thickness = 3
	selectionStroke.Transparency = 1  -- Hidden by default
	selectionStroke.Parent = card

	-- 3D preview area
	local previewFrame = Instance.new("Frame")
	previewFrame.Name = "PreviewArea"
	previewFrame.Size = UDim2.new(1, -8, 0.55, 0)
	previewFrame.Position = UDim2.new(0, 4, 0, 4)
	previewFrame.BackgroundColor3 = colors.Panel
	previewFrame.Parent = card
	if fw then fw.addCorner(previewFrame, 6) end

	-- 3D preview callback
	if config.on3DPreview then
		config.on3DPreview(template, previewFrame)
	end

	-- Block name
	UIComponents.createLabel({
		name = "Name",
		size = UDim2.new(1, -8, 0.22, 0),
		position = UDim2.new(0, 4, 0.58, 0),
		text = info.displayName or template.Name,
		color = colors.TextPrimary,
		minSize = 8, maxSize = 12,
		truncate = true,
		parent = card,
	})

	-- Price
	UIComponents.createLabel({
		name = "Price",
		size = UDim2.new(1, -8, 0.16, 0),
		position = UDim2.new(0, 4, 1, -4),
		anchor = Vector2.new(0, 1),
		text = (info.priceExponential and "▲ " or "● ") .. (info.price or 0),
		color = colors.Warning,
		font = Enum.Font.GothamBold,
		minSize = 8, maxSize = 11,
		parent = card,
	})

	-- Click area with hover
	local clickArea = Instance.new("TextButton")
	clickArea.Name = "ClickArea"
	clickArea.Size = UDim2.new(1, 0, 1, 0)
	clickArea.BackgroundTransparency = 1
	clickArea.Text = ""
	clickArea.Parent = card

	if config.onSelect then
		clickArea.MouseButton1Click:Connect(function()
			-- Get parent card (clickArea.Parent) to ensure we have the reference
			local parentCard = clickArea.Parent
			config.onSelect(template, parentCard)
		end)
	end

	if fw then
		clickArea.MouseEnter:Connect(function()
			fw.smoothTween(card, {BackgroundColor3 = colors.SlotHover}):Play()
		end)
		clickArea.MouseLeave:Connect(function()
			fw.smoothTween(card, {BackgroundColor3 = colors.SlotBg}):Play()
		end)
	end

	return card
end

-- ============================================================================
-- PANEL (frame with background and corner)
-- ============================================================================
function UIComponents.createPanel(config)
	local fw = UIComponents._framework

	local panel = Instance.new("Frame")
	panel.Name = config.name or "Panel"
	panel.Size = config.size or UDim2.new(1, 0, 1, 0)
	panel.Position = config.position or UDim2.new(0, 0, 0, 0)
	panel.BackgroundColor3 = config.bgColor or Color3.fromRGB(25, 25, 35)
	panel.BackgroundTransparency = config.transparency or 0
	panel.BorderSizePixel = 0
	panel.Parent = config.parent

	if config.cornerRadius and fw then
		fw.addCorner(panel, config.cornerRadius)
	end

	if config.stroke and fw then
		fw.addStroke(panel, config.strokeColor, config.strokeWidth or 1)
	end

	return panel
end

-- ============================================================================
-- SCROLL CONTAINER (scrolling frame with list layout and padding)
-- Eliminates ~30 lines of boilerplate per usage
-- ============================================================================
function UIComponents.createScrollContainer(config)
	local fw = UIComponents._framework

	-- ScrollingFrame
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = config.name or "ScrollContainer"
	scroll.Size = config.size or UDim2.new(1, -24, 1, -70)
	scroll.Position = config.position or UDim2.new(0, 12, 0, 58)
	scroll.BackgroundColor3 = config.bgColor or Color3.fromRGB(35, 35, 45)
	scroll.BackgroundTransparency = config.bgTransparency or 0.5
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = config.scrollBarThickness or 4
	scroll.ScrollBarImageColor3 = config.scrollBarColor or Color3.fromRGB(80, 80, 100)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.Parent = config.parent

	if config.cornerRadius and fw then
		fw.addCorner(scroll, config.cornerRadius)
	end

	-- UIListLayout
	local listLayout = Instance.new("UIListLayout")
	listLayout.Name = "ListLayout"
	listLayout.Padding = UDim.new(0, config.itemPadding or 12)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.HorizontalAlignment = config.hAlign or Enum.HorizontalAlignment.Center
	listLayout.Parent = scroll

	-- UIPadding
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, config.paddingTop or 10)
	padding.PaddingBottom = UDim.new(0, config.paddingBottom or 10)
	padding.PaddingLeft = UDim.new(0, config.paddingLeft or 10)
	padding.PaddingRight = UDim.new(0, config.paddingRight or 10)
	padding.Parent = scroll

	return scroll, listLayout
end

-- ============================================================================
-- POPUP HEADER (header with icon, title, subtitle, and close button)
-- Eliminates ~40 lines of boilerplate per usage
-- ============================================================================
function UIComponents.createPopupHeader(config)
	local fw = UIComponents._framework

	-- Header frame
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = config.size or UDim2.new(1, 0, 0, 50)
	header.Position = config.position or UDim2.new(0, 0, 0, 0)
	header.BackgroundColor3 = config.headerColor or Color3.fromRGB(80, 80, 140)
	header.BorderSizePixel = 0
	header.Parent = config.parent

	-- Top rounded corners only
	local headerCorner = Instance.new("UICorner")
	headerCorner.CornerRadius = UDim.new(0, config.cornerRadius or 12)
	headerCorner.Parent = header

	-- Fix bottom corners (square them off)
	local cornerFix = Instance.new("Frame")
	cornerFix.Name = "CornerFix"
	cornerFix.Size = UDim2.new(1, 0, 0, 15)
	cornerFix.Position = UDim2.new(0, 0, 1, -15)
	cornerFix.BackgroundColor3 = config.headerColor or Color3.fromRGB(80, 80, 140)
	cornerFix.BorderSizePixel = 0
	cornerFix.Parent = header

	-- Icon (optional)
	local iconLabel = nil
	if config.icon then
		iconLabel = Instance.new("TextLabel")
		iconLabel.Name = "Icon"
		iconLabel.Size = UDim2.new(0, 30, 0, 30)
		iconLabel.Position = UDim2.new(0, 15, 0.5, 0)
		iconLabel.AnchorPoint = Vector2.new(0, 0.5)
		iconLabel.BackgroundTransparency = 1
		iconLabel.Text = config.icon
		iconLabel.TextColor3 = Color3.new(1, 1, 1)
		iconLabel.TextScaled = true
		iconLabel.Font = Enum.Font.GothamBold
		iconLabel.Parent = header
	end

	-- Title
	local titlePos = config.icon and UDim2.new(0, 50, 0.5, 0) or UDim2.new(0, 15, 0.5, 0)
	local titleLabel = UIComponents.createLabel({
		name = "Title",
		text = config.title or "Title",
		size = UDim2.new(0.6, 0, 0, 28),
		position = titlePos,
		anchor = Vector2.new(0, 0.5),
		color = Color3.new(1, 1, 1),
		font = Enum.Font.GothamBold,
		minSize = 16, maxSize = 22,
		parent = header,
	})

	-- Close button
	local closeBtn = nil
	if config.onClose then
		closeBtn = UIComponents.createButton({
			name = "CloseBtn",
			size = UDim2.new(0, 32, 0, 32),
			position = UDim2.new(1, -10, 0.5, 0),
			anchor = Vector2.new(1, 0.5),
			bgColor = config.closeBtnColor or Color3.fromRGB(200, 80, 80),
			text = "X",
			textColor = Color3.new(1, 1, 1),
			cornerRadius = 6,
			minSize = 14, maxSize = 18,
			onClick = config.onClose,
			parent = header,
		})
	end

	return {
		header = header,
		icon = iconLabel,
		title = titleLabel,
		closeBtn = closeBtn,
	}
end

-- ============================================================================
-- ADD HOVER EFFECT (standardizes hover behavior)
-- Reduces inconsistent hover patterns across files
-- ============================================================================
function UIComponents.addHoverEffect(element, config)
	local fw = UIComponents._framework
	if not fw then return end

	local normalColor = config.normalColor or element.BackgroundColor3
	local hoverColor = config.hoverColor or Color3.fromRGB(50, 50, 65)
	local normalTransparency = config.normalTransparency or element.BackgroundTransparency
	local hoverTransparency = config.hoverTransparency or normalTransparency
	local duration = config.duration or 0.15

	-- Store original values
	local originalBg = normalColor
	local originalTransparency = normalTransparency

	-- Connect hover events
	local enterConn = element.MouseEnter:Connect(function()
		if config.onEnter then config.onEnter() end
		fw.smoothTween(element, {
			BackgroundColor3 = hoverColor,
			BackgroundTransparency = hoverTransparency
		}, duration):Play()
	end)

	local leaveConn = element.MouseLeave:Connect(function()
		if config.onLeave then config.onLeave() end
		fw.smoothTween(element, {
			BackgroundColor3 = originalBg,
			BackgroundTransparency = originalTransparency
		}, duration):Play()
	end)

	-- Return cleanup function
	return function()
		enterConn:Disconnect()
		leaveConn:Disconnect()
	end
end

-- ============================================================================
-- CREATE TOGGLE ROW (label + toggle in a row, common pattern in settings)
-- ============================================================================
function UIComponents.createToggleRow(config)
	local fw = UIComponents._framework

	local row = Instance.new("Frame")
	row.Name = config.name or "ToggleRow"
	row.Size = config.size or UDim2.new(1, 0, 0, 40)
	row.BackgroundTransparency = 1
	row.Parent = config.parent

	-- Label on left
	local label = UIComponents.createLabel({
		name = "Label",
		text = config.label or "Setting",
		size = UDim2.new(0.6, 0, 1, 0),
		position = UDim2.new(0, 0, 0, 0),
		color = config.labelColor or Color3.fromRGB(200, 200, 200),
		font = Enum.Font.GothamMedium,
		alignX = Enum.TextXAlignment.Left,
		minSize = 12, maxSize = 14,
		parent = row,
	})

	-- Toggle on right (uses Toggle component if available)
	local toggle = nil
	if fw and fw.Toggle then
		toggle = fw.Toggle.create({
			name = config.name .. "Toggle",
			default = config.default or false,
			width = config.toggleWidth or 70,
			height = config.toggleHeight or 28,
			position = UDim2.new(1, 0, 0.5, 0),
			anchorPoint = Vector2.new(1, 0.5),
			onColor = config.onColor or Color3.fromRGB(0, 200, 100),
			offColor = config.offColor or Color3.fromRGB(200, 80, 120),
			showLabel = config.showToggleLabel ~= false,
			onChange = config.onChange,
			parent = row,
		})
	end

	return {
		row = row,
		label = label,
		toggle = toggle,
	}
end

return UIComponents
