--[[
	ActionButtons - R (Rotate), Q (Open/Close), C (Copy) action buttons

	Positioned between the MainToolbar and BuildMenu.
	Square buttons with icons and letter badges in top-left.

	Colors:
	- R = Orange (rotate icon)
	- Q = Green when open, Red when closed (toggle icon)
	- C = Blue (copy icon)
]]

local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UIFramework = require(ReplicatedStorage.UIFramework.UIFramework)
local UIState = require(script.Parent.UIState)
local UIHelpers = require(script.Parent.UIHelpers)

local ActionButtons = {}

-- Forward declarations for cross-module functions (set by init.lua)
ActionButtons.onRotate = nil
ActionButtons.onToggle = nil
ActionButtons.onCopy = nil

-- Track toggle state (open/closed)
local isOpen = false

-- ============================================================================
-- CREATE
-- ============================================================================
function ActionButtons.create()
	local Colors = UIState.Colors
	local ui = UIState.ui

	-- Get grid layout for current device
	local gridLayout = UIHelpers.getGridLayout()
	local toolbarGrid = gridLayout.toolbar

	-- Container for action buttons - positioned above toolbar
	local container = Instance.new("Frame")
	container.Name = "ActionButtons"
	container.Size = UDim2.new(0, 180, 0, 50)  -- Will be updated by layout
	container.Position = UDim2.new(0.5, 0, 1, 0)
	container.AnchorPoint = Vector2.new(0.5, 1)
	container.BackgroundTransparency = 1
	container.Visible = false  -- Start hidden, only show when build tool selected
	container.Parent = ui.screenGui
	ui.actionButtons = container

	-- Register for positioning
	UIFramework.registerComponent("ActionButtons", container)

	-- Layout for buttons
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 8)
	layout.Parent = container

	-- Button definitions (Q in middle, twice as wide with "Blocks" text)
	local buttons = {
		{
			id = "rotate",
			key = "R",
			icon = "\u{21BB}",  -- Rotate symbol
			color = Colors.RotateBtn,
			order = 1,
			wide = false,
		},
		{
			id = "toggle",
			key = "Q",
			text = "Blocks",  -- Text instead of icon for wide button
			colorOpen = Colors.ToggleOpenBtn,
			colorClose = Colors.ToggleCloseBtn,
			order = 2,
			wide = true,  -- Q button is twice as wide
		},
		{
			id = "copy",
			key = "C",
			icon = "\u{2398}",  -- Copy symbol
			color = Colors.CopyBtn,
			order = 3,
			wide = false,
		},
	}

	for _, btnData in ipairs(buttons) do
		ActionButtons.createButton(btnData)
	end

	-- Listen for viewport changes
	UIFramework.onViewportChanged("ActionButtons", function(width, height, scale)
		ActionButtons.updateLayout()
	end)

	-- Initial layout
	task.defer(function()
		ActionButtons.updateLayout()
	end)
end

-- ============================================================================
-- CREATE BUTTON
-- ============================================================================
function ActionButtons.createButton(btnData)
	local Colors = UIState.Colors
	local ui = UIState.ui

	-- Main button frame
	local button = Instance.new("TextButton")
	button.Name = btnData.id .. "Btn"
	button.Size = UDim2.new(0, 50, 0, 50)  -- Will be updated by layout
	button.BackgroundColor3 = btnData.color or btnData.colorClose
	button.BorderSizePixel = 0
	button.AutoButtonColor = false
	button.Text = ""
	button.LayoutOrder = btnData.order
	button.ClipsDescendants = true  -- For ripple effect
	button.Parent = ui.actionButtons
	UIFramework.addCorner(button, 10)

	-- Store wide property as attribute for updateLayout
	button:SetAttribute("Wide", btnData.wide or false)

	-- Icon or text in center
	local icon = Instance.new("TextLabel")
	icon.Name = "Icon"
	icon.BackgroundTransparency = 1
	icon.TextColor3 = Colors.TextPrimary
	icon.TextScaled = true
	icon.Parent = button

	if btnData.wide and btnData.text then
		-- Wide button with text (like "Blocks")
		icon.Size = UDim2.new(0.75, 0, 0.7, 0)
		icon.Position = UDim2.new(0.55, 0, 0.5, 0)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Text = btnData.text
		icon.Font = Enum.Font.GothamBold
	else
		-- Square button with icon
		icon.Size = UDim2.new(0.65, 0, 0.65, 0)
		icon.Position = UDim2.new(0.5, 0, 0.5, 0)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Text = btnData.icon or "?"
		icon.Font = Enum.Font.GothamBold
	end

	local iconConstraint = Instance.new("UITextSizeConstraint")
	iconConstraint.MinTextSize = 16
	iconConstraint.MaxTextSize = 32
	iconConstraint.Parent = icon

	-- Key badge in TOP-LEFT corner (INSIDE button, scales with it)
	local badge = Instance.new("TextLabel")
	badge.Name = "Badge"
	badge.Size = UDim2.new(0.35, 0, 0.35, 0)
	badge.Position = UDim2.new(0.05, 0, 0.05, 0)
	badge.AnchorPoint = Vector2.new(0, 0)
	badge.BackgroundColor3 = Colors.Background
	badge.BackgroundTransparency = 0.1
	badge.Text = btnData.key
	badge.TextColor3 = Colors.TextPrimary
	badge.TextScaled = true
	badge.Font = Enum.Font.GothamBold
	badge.ZIndex = 2
	badge.Parent = button
	UIFramework.addCorner(badge, 6)

	local badgeConstraint = Instance.new("UITextSizeConstraint")
	badgeConstraint.MinTextSize = 10
	badgeConstraint.MaxTextSize = 18
	badgeConstraint.Parent = badge

	-- Store references
	ui[btnData.id .. "ActionBtn"] = button
	ui[btnData.id .. "ActionIcon"] = icon

	-- Hover effect
	button.MouseEnter:Connect(function()
		UIFramework.smoothTween(button, {BackgroundTransparency = 0.2}):Play()
	end)

	button.MouseLeave:Connect(function()
		UIFramework.smoothTween(button, {BackgroundTransparency = 0}):Play()
	end)

	-- Click handler
	button.MouseButton1Click:Connect(function()
		-- Play ripple effect with button's color
		local rippleColor = button.BackgroundColor3
		UIFramework.playRippleEffect(button, rippleColor, 0.35)

		-- Call appropriate handler
		if btnData.id == "rotate" then
			if ActionButtons.onRotate then
				ActionButtons.onRotate()
			end
		elseif btnData.id == "toggle" then
			ActionButtons.toggle()
			if ActionButtons.onToggle then
				ActionButtons.onToggle(isOpen)
			end
		elseif btnData.id == "copy" then
			if ActionButtons.onCopy then
				ActionButtons.onCopy()
			end
		end
	end)
end

-- ============================================================================
-- CONSTANTS
-- ============================================================================
local GRID_ROWS = 48

-- ============================================================================
-- UPDATE LAYOUT
-- ============================================================================
function ActionButtons.updateLayout()
	local ui = UIState.ui
	if not ui.actionButtons then return end

	-- Get grid layout for current device
	local gridLayout = UIHelpers.getGridLayout()
	local toolbarGrid = gridLayout.toolbar
	local actionGrid = gridLayout.actionButtons

	-- Get actual heights from helper (accounts for maxSize limits)
	local bottomStackHeight, actualToolbarHeight, actualActionHeight = UIHelpers.getBottomStackHeight(false)

	-- Use the calculated action button size
	local buttonSize = actualActionHeight
	if buttonSize == 0 then
		-- Fallback if not calculated yet
		local viewportSize = UIFramework.getViewportSize()
		local calculatedSize = math.floor((actionGrid.rowSpan / GRID_ROWS) * viewportSize.Y)
		local toolbarMaxSize = toolbarGrid.maxSize or 100
		local maxSize = math.floor(toolbarMaxSize * 0.6)
		buttonSize = math.min(calculatedSize, maxSize)
	end

	local wideButtonWidth = buttonSize * 2  -- Q button is twice as wide
	-- Use elementSpacing from grid config instead of button-size-based gap
	local elementSpacing = actionGrid.elementSpacing or 12
	local gap = elementSpacing

	-- Total width: 2 square buttons + 1 wide button + gaps
	local containerWidth = (buttonSize * 2) + wideButtonWidth + (gap * 2)
	local containerHeight = buttonSize

	-- Position centered between MainToolbar top and BuildMenu bottom
	local centerY = UIHelpers.getActionButtonsCenterY(containerHeight)
	ui.actionButtons.Size = UDim2.new(0, containerWidth, 0, containerHeight)
	ui.actionButtons.Position = UDim2.new(0.5, 0, 1, -centerY)

	-- Update button sizes and gap
	local badgeSize = math.floor(buttonSize * 0.35)
	for _, child in ipairs(ui.actionButtons:GetChildren()) do
		if child:IsA("TextButton") then
			local isWide = child:GetAttribute("Wide")
			if isWide then
				child.Size = UDim2.new(0, wideButtonWidth, 0, buttonSize)
			else
				child.Size = UDim2.new(0, buttonSize, 0, buttonSize)
			end
			-- Update corner radius
			local corner = child:FindFirstChildOfClass("UICorner")
			if corner then
				corner.CornerRadius = UDim.new(0, math.floor(buttonSize * 0.2))
			end
			-- Update badge size (keep square even on wide buttons)
			local badge = child:FindFirstChild("Badge")
			if badge then
				badge.Size = UDim2.new(0, badgeSize, 0, badgeSize)
				badge.Position = UDim2.new(0, 4, 0, 4)
			end
		elseif child:IsA("UIListLayout") then
			child.Padding = UDim.new(0, gap)
		end
	end
end

-- ============================================================================
-- SHOW / HIDE (only visible when build tool selected)
-- ============================================================================
function ActionButtons.show()
	local ui = UIState.ui
	if not ui.actionButtons then return end
	ui.actionButtons.Visible = true
end

function ActionButtons.hide()
	local ui = UIState.ui
	if not ui.actionButtons then return end
	ui.actionButtons.Visible = false
end

-- ============================================================================
-- TOGGLE STATE (for Q button)
-- ============================================================================
function ActionButtons.toggle()
	local Colors = UIState.Colors
	local ui = UIState.ui

	isOpen = not isOpen

	local toggleBtn = ui.toggleActionBtn
	local toggleIcon = ui.toggleActionIcon

	if toggleBtn then
		local targetColor = isOpen and Colors.ToggleOpenBtn or Colors.ToggleCloseBtn
		UIFramework.smoothTween(toggleBtn, {BackgroundColor3 = targetColor}, 0.2):Play()
	end

	if toggleIcon then
		-- Change icon: checkmark when open, X when closed
		toggleIcon.Text = isOpen and "\u{2713}" or "\u{2715}"
	end
end

-- ============================================================================
-- SET OPEN STATE (called externally to sync state)
-- ============================================================================
function ActionButtons.setOpen(open)
	local Colors = UIState.Colors
	local ui = UIState.ui

	if isOpen == open then return end

	isOpen = open

	local toggleBtn = ui.toggleActionBtn
	local toggleIcon = ui.toggleActionIcon

	if toggleBtn then
		local targetColor = isOpen and Colors.ToggleOpenBtn or Colors.ToggleCloseBtn
		UIFramework.smoothTween(toggleBtn, {BackgroundColor3 = targetColor}, 0.2):Play()
	end

	if toggleIcon then
		toggleIcon.Text = isOpen and "\u{2713}" or "\u{2715}"
	end
end

-- ============================================================================
-- GET OPEN STATE
-- ============================================================================
function ActionButtons.isOpen()
	return isOpen
end

-- ============================================================================
-- COPY MODE STATE (for C button)
-- ============================================================================
local isCopyModeActive = false

function ActionButtons.setCopyMode(active)
	local Colors = UIState.Colors
	local ui = UIState.ui

	if isCopyModeActive == active then return end

	isCopyModeActive = active

	local copyBtn = ui.copyActionBtn
	if copyBtn then
		if active then
			-- Add blue outline when copy mode is active
			local stroke = copyBtn:FindFirstChild("CopyModeStroke")
			if not stroke then
				stroke = Instance.new("UIStroke")
				stroke.Name = "CopyModeStroke"
				stroke.Color = Color3.fromRGB(85, 170, 255)  -- Blue
				stroke.Thickness = 3
				stroke.Parent = copyBtn
			end
			stroke.Transparency = 0
		else
			-- Remove blue outline
			local stroke = copyBtn:FindFirstChild("CopyModeStroke")
			if stroke then
				stroke.Transparency = 1
			end
		end
	end
end

function ActionButtons.isCopyModeActive()
	return isCopyModeActive
end

return ActionButtons
