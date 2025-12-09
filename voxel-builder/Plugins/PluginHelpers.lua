--[[
	PluginHelpers - Shared theme constants and helper functions for all menu builder plugins

	This module centralizes all UI styling to match the UIFramework patterns in ReplicatedStorage.
	All menu builder plugins should require this module instead of defining their own helpers.

	Values are kept in sync with:
	- ReplicatedStorage/UIFramework/Core/Theme.lua
	- ReplicatedStorage/UIFramework/Core/Styling.lua
	- ReplicatedStorage/UIFramework/Layout/LayoutDefaults.lua
]]

local PluginHelpers = {}

-- ============================================================================
-- MENU PRESETS (matches LayoutDefaults.MenuPresets for PC)
-- ============================================================================
PluginHelpers.MenuPresets = {
	fullscreen = { width = 0.70, height = 0.80, aspect = 1.0 },
	large = { width = 0.50, height = 0.55, aspect = 1.1 },
	medium = { width = 0.35, height = 0.45, aspect = 1.05 },
	small = { width = 0.25, height = 0.30, aspect = 1.0 },
	bottomSheet = { width = 0.40, height = 0.40, aspect = 1.2 },
	sidePanel = { width = 0.25, height = 0.70, aspect = 0.5 },
}

-- ============================================================================
-- SPACING (matches Theme.Spacing)
-- ============================================================================
PluginHelpers.Spacing = {
	XS = 4,
	SM = 8,
	MD = 12,
	LG = 16,
	XL = 24,
	XXL = 32,
}

-- ============================================================================
-- BORDER RADIUS (matches Theme.Radius)
-- ============================================================================
PluginHelpers.Radius = {
	None = 0,
	SM = 4,
	MD = 8,
	LG = 12,
	XL = 16,
	XXL = 24,
	Full = 9999,
}

-- ============================================================================
-- TYPOGRAPHY (matches Theme.Typography)
-- ============================================================================
PluginHelpers.Typography = {
	FontFamily = {
		Default = Enum.Font.Gotham,
		Medium = Enum.Font.GothamMedium,
		Bold = Enum.Font.GothamBold,
		Black = Enum.Font.GothamBlack,
	},
	Size = {
		XS = 10,
		SM = 12,
		MD = 14,
		LG = 16,
		XL = 20,
		XXL = 24,
	},
}

-- ============================================================================
-- COLORS (matches Theme.Colors)
-- ============================================================================
PluginHelpers.Colors = {
	-- Backgrounds
	Background = Color3.fromRGB(20, 20, 25),
	Panel = Color3.fromRGB(35, 35, 45),
	PanelLight = Color3.fromRGB(45, 45, 55),
	Surface = Color3.fromRGB(30, 30, 40),

	-- Main UI
	MainBg = Color3.fromRGB(0, 0, 0),
	MainBgTransparency = 0.65,
	ElementBg = Color3.fromRGB(0, 0, 0),
	ElementBgTransparency = 0.5,

	-- Slots/Buttons
	SlotBg = Color3.fromRGB(35, 35, 45),
	SlotHover = Color3.fromRGB(50, 50, 65),
	SlotSelected = Color3.fromRGB(60, 60, 75),
	SlotBorder = Color3.fromRGB(60, 60, 75),

	-- Accents
	Primary = Color3.fromRGB(99, 102, 241),
	PrimaryHover = Color3.fromRGB(129, 132, 255),
	Secondary = Color3.fromRGB(75, 85, 99),
	Success = Color3.fromRGB(34, 197, 94),
	Danger = Color3.fromRGB(239, 68, 68),
	Warning = Color3.fromRGB(251, 191, 36),
	Info = Color3.fromRGB(100, 180, 255),

	-- Text
	TextPrimary = Color3.fromRGB(255, 255, 255),
	TextSecondary = Color3.fromRGB(180, 180, 190),
	TextMuted = Color3.fromRGB(120, 120, 135),
	TextDisabled = Color3.fromRGB(80, 80, 90),

	-- Strokes
	StrokeBlack = Color3.fromRGB(0, 0, 0),
	StrokeWhite = Color3.fromRGB(255, 255, 255),

	-- Overlay
	Overlay = Color3.fromRGB(0, 0, 0),
}

-- ============================================================================
-- HEADER GRADIENTS (menu-specific colors)
-- ============================================================================
PluginHelpers.HeaderGradients = {
	Save = {
		Color1 = Color3.fromRGB(100, 180, 255),
		Color2 = Color3.fromRGB(60, 120, 200),
	},
	Manage = {
		Color1 = Color3.fromRGB(120, 100, 200),
		Color2 = Color3.fromRGB(80, 60, 140),
	},
	Store = {
		Color1 = Color3.fromRGB(0, 180, 100),
		Color2 = Color3.fromRGB(0, 120, 60),
	},
	Loyalty = {
		Color1 = Color3.fromRGB(220, 50, 100),
		Color2 = Color3.fromRGB(160, 30, 70),
	},
	Assets = {
		Color1 = Color3.fromRGB(100, 80, 180),
		Color2 = Color3.fromRGB(60, 40, 120),
	},
	Sabotage = {
		Color1 = Color3.fromRGB(200, 50, 50),
		Color2 = Color3.fromRGB(140, 30, 30),
	},
	Settings = {
		Color1 = Color3.fromRGB(138, 43, 226),
		Color2 = Color3.fromRGB(90, 20, 150),
	},
	Spins = {
		Color1 = Color3.fromRGB(255, 200, 50),
		Color2 = Color3.fromRGB(200, 150, 30),
	},
}

-- ============================================================================
-- ASSETS (matches Styling.Assets)
-- ============================================================================
PluginHelpers.Assets = {
	-- Buttons
	BigButton = "rbxassetid://130171986672749",
	SmallButton = "rbxassetid://119601912436648",
	PurpleButton = "rbxassetid://72824158287959",
	GreenButton = "rbxassetid://88398046154552",
	NegButton = "rbxassetid://72687599363780",
	GiftButton = "rbxassetid://100086585539179",

	-- Close/Icons
	CloseButton = "rbxassetid://92829368191485",
	PersonIcon = "rbxassetid://108760303044230",
	RobuxIcon = "rbxassetid://135764795315007",
	GiftIcon = "rbxassetid://133508944304100",
	CoinIcon = "rbxassetid://100721858477927",
	StarIcon = "rbxassetid://107365270394884",

	-- Backgrounds
	MenuBackground = "rbxassetid://82829396012495",
	ProfileFrame = "rbxassetid://138873119924064",
	QuestFrame = "rbxassetid://137557430187207",
	CheckMark = "rbxassetid://97286604387225",
}

-- ============================================================================
-- STROKE THICKNESSES
-- ============================================================================
PluginHelpers.Stroke = {
	Thin = 1,
	Default = 2,
	Medium = 3,
	Thick = 5,
	HeaderText = 2.5,
	TitleText = 3.5,
}

-- ============================================================================
-- HELPER FUNCTIONS
-- ============================================================================

-- Add corner radius to an element
function PluginHelpers.addCorner(parent, radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius or PluginHelpers.Radius.MD)
	corner.Parent = parent
	return corner
end

-- Add stroke to an element
function PluginHelpers.addStroke(parent, color, thickness)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color or PluginHelpers.Colors.StrokeBlack
	stroke.Thickness = thickness or PluginHelpers.Stroke.Default
	stroke.Parent = parent
	return stroke
end

-- Add text stroke (contextual)
function PluginHelpers.addTextStroke(parent, thickness)
	local stroke = Instance.new("UIStroke")
	stroke.Color = PluginHelpers.Colors.StrokeBlack
	stroke.Thickness = thickness or PluginHelpers.Stroke.Default
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.Parent = parent
	return stroke
end

-- Add gradient to an element
function PluginHelpers.addGradient(parent, color1, color2, rotation)
	local gradient = Instance.new("UIGradient")
	if color1 and color2 then
		gradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, color1),
			ColorSequenceKeypoint.new(1, color2),
		})
	end
	gradient.Rotation = rotation or 90
	gradient.Parent = parent
	return gradient
end

-- Add padding to an element
function PluginHelpers.addPadding(parent, top, bottom, left, right)
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, top or PluginHelpers.Spacing.SM)
	padding.PaddingBottom = UDim.new(0, bottom or top or PluginHelpers.Spacing.SM)
	padding.PaddingLeft = UDim.new(0, left or top or PluginHelpers.Spacing.SM)
	padding.PaddingRight = UDim.new(0, right or left or top or PluginHelpers.Spacing.SM)
	padding.Parent = parent
	return padding
end

-- Add scale-based padding
function PluginHelpers.addScalePadding(parent, scale)
	scale = scale or 0.02
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(scale, 0)
	padding.PaddingBottom = UDim.new(scale, 0)
	padding.PaddingLeft = UDim.new(scale, 0)
	padding.PaddingRight = UDim.new(scale, 0)
	padding.Parent = parent
	return padding
end

-- Add list layout
function PluginHelpers.addListLayout(parent, paddingScale, direction)
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(paddingScale or 0.02, 0)
	layout.FillDirection = direction or Enum.FillDirection.Vertical
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = parent
	return layout
end

-- Add grid layout
function PluginHelpers.addGridLayout(parent, cellSize, cellPadding)
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = cellSize or UDim2.new(0.30, 0, 0.30, 0)
	layout.CellPadding = cellPadding or UDim2.new(0.025, 0, 0.025, 0)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = parent
	return layout
end

-- Add aspect ratio constraint
function PluginHelpers.addAspectRatio(parent, ratio)
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = ratio or 1
	aspect.Parent = parent
	return aspect
end

-- ============================================================================
-- COMPONENT BUILDERS
-- ============================================================================

-- Create menu root frame with aspect ratio
function PluginHelpers.createMenuRoot(parent, name, preset)
	preset = preset or PluginHelpers.MenuPresets.medium

	local menu = Instance.new("Frame")
	menu.Name = name
	menu.Size = UDim2.new(preset.width, 0, preset.height, 0)
	menu.Position = UDim2.new(0.5, 0, 0.45, 0)
	menu.AnchorPoint = Vector2.new(0.5, 0.5)
	menu.BackgroundTransparency = 1
	menu.Visible = false
	menu.Parent = parent

	PluginHelpers.addAspectRatio(menu, preset.aspect)

	return menu
end

-- Create main background
function PluginHelpers.createMainBG(parent, heightScale)
	local mainBG = Instance.new("Frame")
	mainBG.Name = "MainBG"
	mainBG.Size = UDim2.new(1, 0, heightScale or 1.15, 0)
	mainBG.Position = UDim2.new(0, 0, 0, 0)
	mainBG.BackgroundColor3 = PluginHelpers.Colors.MainBg
	mainBG.BackgroundTransparency = PluginHelpers.Colors.MainBgTransparency
	mainBG.Parent = parent

	PluginHelpers.addStroke(mainBG, PluginHelpers.Colors.StrokeBlack, PluginHelpers.Stroke.Thick)

	return mainBG
end

-- Create header with gradient
function PluginHelpers.createHeader(parent, title, gradientColors, icon, aspectRatio)
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0.12, 0)
	header.Position = UDim2.new(0, 0, 0, 0)
	header.BackgroundTransparency = 1
	header.Parent = parent

	PluginHelpers.addAspectRatio(header, aspectRatio or 10)

	-- Header background
	local headerBG = Instance.new("Frame")
	headerBG.Name = "HeaderBG"
	headerBG.Size = UDim2.new(1, 0, 1, 0)
	headerBG.BackgroundColor3 = Color3.new(1, 1, 1)
	headerBG.Parent = header

	if gradientColors then
		PluginHelpers.addGradient(headerBG, gradientColors.Color1, gradientColors.Color2)
	end
	PluginHelpers.addStroke(headerBG, PluginHelpers.Colors.StrokeBlack, PluginHelpers.Stroke.Thick)

	-- Icon (optional)
	if icon then
		local iconLabel = Instance.new("ImageLabel")
		iconLabel.Name = "Icon"
		iconLabel.Size = UDim2.new(0.08, 0, 0.62, 0)
		iconLabel.Position = UDim2.new(0.03, 0, 0.19, 0)
		iconLabel.BackgroundTransparency = 1
		iconLabel.Image = icon
		iconLabel.Parent = header
	end

	-- Title container
	local headerTxT = Instance.new("Frame")
	headerTxT.Name = "HeaderTxT"
	headerTxT.Size = UDim2.new(0.50, 0, 0.71, 0)
	headerTxT.Position = UDim2.new(icon and 0.13 or 0.04, 0, 0.16, 0)
	headerTxT.BackgroundTransparency = 1
	headerTxT.Parent = header

	-- Title text
	local titleTxt = Instance.new("TextLabel")
	titleTxt.Name = "TxT"
	titleTxt.Size = UDim2.new(1, 0, 0.95, 0)
	titleTxt.Position = UDim2.new(0, 0, 0, 0)
	titleTxt.BackgroundTransparency = 1
	titleTxt.Text = title
	titleTxt.TextColor3 = PluginHelpers.Colors.TextPrimary
	titleTxt.TextScaled = true
	titleTxt.Font = PluginHelpers.Typography.FontFamily.Black
	titleTxt.TextXAlignment = Enum.TextXAlignment.Left
	titleTxt.Parent = headerTxT

	PluginHelpers.addTextStroke(titleTxt, PluginHelpers.Stroke.HeaderText)

	-- Close button
	local closeBtn = Instance.new("ImageButton")
	closeBtn.Name = "CloseButton"
	closeBtn.Size = UDim2.new(0.09, 0, 0.67, 0)
	closeBtn.Position = UDim2.new(0.93, 0, 0.5, 0)
	closeBtn.AnchorPoint = Vector2.new(0.5, 0.5)
	closeBtn.BackgroundTransparency = 1
	closeBtn.Parent = header

	local xText = Instance.new("TextLabel")
	xText.Name = "X"
	xText.Size = UDim2.new(0.52, 0, 0.85, 0)
	xText.Position = UDim2.new(0.25, 0, 0.07, 0)
	xText.BackgroundTransparency = 1
	xText.Text = "X"
	xText.TextColor3 = PluginHelpers.Colors.TextPrimary
	xText.TextScaled = true
	xText.Font = PluginHelpers.Typography.FontFamily.Black
	xText.Parent = closeBtn

	PluginHelpers.addTextStroke(xText, PluginHelpers.Stroke.TitleText)

	local closeBtnBg = Instance.new("ImageLabel")
	closeBtnBg.Name = "CloseButtonBG"
	closeBtnBg.Size = UDim2.new(1, 0, 1, 0)
	closeBtnBg.BackgroundTransparency = 1
	closeBtnBg.Image = PluginHelpers.Assets.CloseButton
	closeBtnBg.Parent = closeBtn

	return header, headerBG, closeBtn
end

-- Create scroll container
function PluginHelpers.createScrollContainer(parent, size, position, useListLayout)
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "Content"
	scroll.Size = size or UDim2.new(0.94, 0, 1.05, 0)
	scroll.Position = position or UDim2.new(0.03, 0, 0.13, 0)
	scroll.BackgroundColor3 = PluginHelpers.Colors.ElementBg
	scroll.BackgroundTransparency = PluginHelpers.Colors.ElementBgTransparency
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 4
	scroll.ScrollBarImageColor3 = Color3.fromRGB(100, 100, 120)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.Parent = parent

	PluginHelpers.addCorner(scroll, PluginHelpers.Radius.MD)

	if useListLayout ~= false then
		PluginHelpers.addListLayout(scroll, 0.02)
		PluginHelpers.addScalePadding(scroll, 0.02)
	end

	return scroll
end

-- Create content frame (non-scrolling)
function PluginHelpers.createContent(parent, size, position)
	local content = Instance.new("Frame")
	content.Name = "Content"
	content.Size = size or UDim2.new(0.94, 0, 1.05, 0)
	content.Position = position or UDim2.new(0.03, 0, 0.13, 0)
	content.BackgroundTransparency = 1
	content.Parent = parent

	return content
end

-- Create styled text button
function PluginHelpers.createButton(parent, text, bgColor, size, position)
	local btn = Instance.new("TextButton")
	btn.Name = text:gsub("%s", "") .. "Btn"
	btn.Size = size or UDim2.new(0.30, 0, 0.12, 0)
	btn.Position = position or UDim2.new(0.5, 0, 0.5, 0)
	btn.AnchorPoint = Vector2.new(0.5, 0.5)
	btn.BackgroundColor3 = bgColor or PluginHelpers.Colors.Primary
	btn.Text = text
	btn.TextColor3 = PluginHelpers.Colors.TextPrimary
	btn.TextScaled = true
	btn.Font = PluginHelpers.Typography.FontFamily.Bold
	btn.Parent = parent

	PluginHelpers.addCorner(btn, PluginHelpers.Radius.MD)
	PluginHelpers.addTextStroke(btn, 1.5)

	return btn
end

-- Create toggle switch
function PluginHelpers.createToggle(parent, name, defaultOn, onColor)
	local toggle = Instance.new("Frame")
	toggle.Name = name .. "Toggle"
	toggle.Size = UDim2.new(0.10, 0, 0.45, 0)
	toggle.BackgroundColor3 = defaultOn and (onColor or PluginHelpers.Colors.Success) or PluginHelpers.Colors.SlotBg
	toggle.Parent = parent

	PluginHelpers.addCorner(toggle, PluginHelpers.Radius.LG)
	PluginHelpers.addAspectRatio(toggle, 2)

	-- Knob
	local knob = Instance.new("Frame")
	knob.Name = "Knob"
	knob.Size = UDim2.new(0.45, 0, 0.80, 0)
	knob.Position = UDim2.new(defaultOn and 0.50 or 0.05, 0, 0.5, 0)
	knob.AnchorPoint = Vector2.new(0, 0.5)
	knob.BackgroundColor3 = Color3.new(1, 1, 1)
	knob.Parent = toggle

	PluginHelpers.addCorner(knob, PluginHelpers.Radius.MD)

	-- Click area
	local clickArea = Instance.new("TextButton")
	clickArea.Name = "ClickArea"
	clickArea.Size = UDim2.new(1, 0, 1, 0)
	clickArea.BackgroundTransparency = 1
	clickArea.Text = ""
	clickArea.Parent = toggle

	return toggle, knob
end

return PluginHelpers
