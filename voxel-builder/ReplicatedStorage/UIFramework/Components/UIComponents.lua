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

return UIComponents
