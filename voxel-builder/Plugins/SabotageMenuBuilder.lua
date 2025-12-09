--[[
	SabotageMenuBuilder Plugin

	Creates a responsive SabotageMenu UI in StarterGui/DoneScreens folder.
	Features:
	- Scale-based sizing for responsive layout
	- Scroll list of sabotage items with icons, descriptions, cooldowns
	- Configurable sabotage items

	Usage:
	1. Open in Roblox Studio
	2. Click "Build SabotageMenu" in the plugin toolbar
	3. Menu appears in StarterGui/DoneScreens/SabotageMenu
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local StarterGui = game:GetService("StarterGui")

-- ============================================================================
-- EMBEDDED PLUGIN HELPERS (inlined for standalone plugin)
-- ============================================================================
local Helpers = {}
Helpers.MenuPresets = { medium = { width = 0.35, height = 0.45, aspect = 1.05 } }
Helpers.Radius = { None = 0, SM = 4, MD = 8, LG = 12, XL = 16, Full = 9999 }
Helpers.Stroke = { Thin = 1, Default = 2, Medium = 3, Thick = 5, HeaderText = 2.5, TitleText = 3.5 }
Helpers.Typography = { FontFamily = { Default = Enum.Font.Gotham, Medium = Enum.Font.GothamMedium, Bold = Enum.Font.GothamBold, Black = Enum.Font.GothamBlack } }
Helpers.Colors = {
	Panel = Color3.fromRGB(35, 35, 45), MainBg = Color3.fromRGB(0, 0, 0), MainBgTransparency = 0.65,
	ElementBg = Color3.fromRGB(0, 0, 0), ElementBgTransparency = 0.5,
	TextPrimary = Color3.fromRGB(255, 255, 255), TextMuted = Color3.fromRGB(120, 120, 135),
	StrokeBlack = Color3.fromRGB(0, 0, 0),
}
Helpers.HeaderGradients = { Sabotage = { Color1 = Color3.fromRGB(200, 50, 50), Color2 = Color3.fromRGB(140, 30, 30) } }
Helpers.Assets = { CloseButton = "rbxassetid://92829368191485", StarIcon = "rbxassetid://107365270394884" }

function Helpers.addCorner(parent, radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius or Helpers.Radius.MD)
	corner.Parent = parent
	return corner
end

function Helpers.addStroke(parent, color, thickness)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color or Helpers.Colors.StrokeBlack
	stroke.Thickness = thickness or Helpers.Stroke.Default
	stroke.Parent = parent
	return stroke
end

function Helpers.addTextStroke(parent, thickness)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Helpers.Colors.StrokeBlack
	stroke.Thickness = thickness or Helpers.Stroke.Default
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.Parent = parent
	return stroke
end

function Helpers.addGradient(parent, color1, color2, rotation)
	local gradient = Instance.new("UIGradient")
	if color1 and color2 then
		gradient.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, color1), ColorSequenceKeypoint.new(1, color2) })
	end
	gradient.Rotation = rotation or 90
	gradient.Parent = parent
	return gradient
end

function Helpers.addListLayout(parent, paddingScale, direction)
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(paddingScale or 0.02, 0)
	layout.FillDirection = direction or Enum.FillDirection.Vertical
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = parent
	return layout
end

function Helpers.addAspectRatio(parent, ratio)
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = ratio or 1
	aspect.Parent = parent
	return aspect
end

function Helpers.addScalePadding(parent, scale)
	scale = scale or 0.02
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(scale, 0)
	padding.PaddingBottom = UDim.new(scale, 0)
	padding.PaddingLeft = UDim.new(scale, 0)
	padding.PaddingRight = UDim.new(scale, 0)
	padding.Parent = parent
	return padding
end

function Helpers.createMenuRoot(parent, name, preset)
	preset = preset or Helpers.MenuPresets.medium
	local menu = Instance.new("Frame")
	menu.Name = name
	menu.Size = UDim2.new(preset.width, 0, preset.height, 0)
	menu.Position = UDim2.new(0.5, 0, 0.45, 0)
	menu.AnchorPoint = Vector2.new(0.5, 0.5)
	menu.BackgroundTransparency = 1
	menu.Visible = false
	menu.Parent = parent
	Helpers.addAspectRatio(menu, preset.aspect)
	return menu
end

function Helpers.createMainBG(parent, heightScale)
	local mainBG = Instance.new("Frame")
	mainBG.Name = "MainBG"
	mainBG.Size = UDim2.new(1, 0, heightScale or 1.15, 0)
	mainBG.BackgroundColor3 = Helpers.Colors.MainBg
	mainBG.BackgroundTransparency = Helpers.Colors.MainBgTransparency
	mainBG.Parent = parent
	Helpers.addStroke(mainBG, Helpers.Colors.StrokeBlack, Helpers.Stroke.Thick)
	return mainBG
end

function Helpers.createHeader(parent, title, gradientColors, icon, aspectRatio)
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0.12, 0)
	header.BackgroundTransparency = 1
	header.Parent = parent
	Helpers.addAspectRatio(header, aspectRatio or 10)

	local headerBG = Instance.new("Frame")
	headerBG.Name = "HeaderBG"
	headerBG.Size = UDim2.new(1, 0, 1, 0)
	headerBG.BackgroundColor3 = Color3.new(1, 1, 1)
	headerBG.Parent = header
	if gradientColors then Helpers.addGradient(headerBG, gradientColors.Color1, gradientColors.Color2) end
	Helpers.addStroke(headerBG, Helpers.Colors.StrokeBlack, Helpers.Stroke.Thick)

	if icon then
		local iconLabel = Instance.new("ImageLabel")
		iconLabel.Name = "Icon"
		iconLabel.Size = UDim2.new(0.08, 0, 0.62, 0)
		iconLabel.Position = UDim2.new(0.03, 0, 0.19, 0)
		iconLabel.BackgroundTransparency = 1
		iconLabel.Image = icon
		iconLabel.Parent = header
	end

	local headerTxT = Instance.new("Frame")
	headerTxT.Name = "HeaderTxT"
	headerTxT.Size = UDim2.new(0.50, 0, 0.71, 0)
	headerTxT.Position = UDim2.new(icon and 0.13 or 0.04, 0, 0.16, 0)
	headerTxT.BackgroundTransparency = 1
	headerTxT.Parent = header

	local titleTxt = Instance.new("TextLabel")
	titleTxt.Name = "TxT"
	titleTxt.Size = UDim2.new(1, 0, 0.95, 0)
	titleTxt.BackgroundTransparency = 1
	titleTxt.Text = title
	titleTxt.TextColor3 = Helpers.Colors.TextPrimary
	titleTxt.TextScaled = true
	titleTxt.Font = Helpers.Typography.FontFamily.Black
	titleTxt.TextXAlignment = Enum.TextXAlignment.Left
	titleTxt.Parent = headerTxT
	Helpers.addTextStroke(titleTxt, Helpers.Stroke.HeaderText)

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
	xText.TextColor3 = Helpers.Colors.TextPrimary
	xText.TextScaled = true
	xText.Font = Helpers.Typography.FontFamily.Black
	xText.Parent = closeBtn
	Helpers.addTextStroke(xText, Helpers.Stroke.TitleText)

	local closeBtnBg = Instance.new("ImageLabel")
	closeBtnBg.Name = "CloseButtonBG"
	closeBtnBg.Size = UDim2.new(1, 0, 1, 0)
	closeBtnBg.BackgroundTransparency = 1
	closeBtnBg.Image = Helpers.Assets.CloseButton
	closeBtnBg.Parent = closeBtn

	return header, headerBG, closeBtn
end

function Helpers.createScrollContainer(parent, size, position, useListLayout)
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "Content"
	scroll.Size = size or UDim2.new(0.94, 0, 1.05, 0)
	scroll.Position = position or UDim2.new(0.03, 0, 0.13, 0)
	scroll.BackgroundColor3 = Helpers.Colors.ElementBg
	scroll.BackgroundTransparency = Helpers.Colors.ElementBgTransparency
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 4
	scroll.ScrollBarImageColor3 = Color3.fromRGB(100, 100, 120)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.Parent = parent
	Helpers.addCorner(scroll, Helpers.Radius.MD)
	if useListLayout ~= false then
		Helpers.addListLayout(scroll, 0.02)
		Helpers.addScalePadding(scroll, 0.02)
	end
	return scroll
end

local Colors = Helpers.Colors
local Radius = Helpers.Radius
local Assets = Helpers.Assets
local Gradients = Helpers.HeaderGradients

-- ============================================================================
-- CONFIGURATION - Customize sabotage items here
-- ============================================================================
local CONFIG = {
	MenuPreset = { width = 0.38, height = 0.58, aspect = 1.05 },
	ITEM_HEIGHT_SCALE = 0.22,

	-- Sabotage items (customize this!)
	SABOTAGE_ITEMS = {
		{
			name = "Lightning Strike",
			description = "Zap a random player!",
			icon = "⚡",
			price = 25,
			cooldown = 60,
			effectType = "instant"
		},
		{
			name = "Block Shuffle",
			description = "Shuffle blocks on a plot",
			icon = "🔀",
			price = 50,
			cooldown = 120,
			effectType = "plot"
		},
		{
			name = "Speed Drain",
			description = "Slow down a player",
			icon = "🐌",
			price = 30,
			cooldown = 90,
			effectType = "player"
		},
		{
			name = "Gravity Flip",
			description = "Flip someone's gravity",
			icon = "↕",
			price = 75,
			cooldown = 180,
			effectType = "player"
		},
	},
}

-- Menu-specific accent
local AccentColor = Color3.fromRGB(255, 80, 80)

-- ============================================================================
-- SABOTAGE ITEM HELPERS
-- ============================================================================
local function createSabotageItem(parent, index, itemData)
	local card = Instance.new("Frame")
	card.Name = "Item_" .. index
	card.Size = UDim2.new(1, 0, CONFIG.ITEM_HEIGHT_SCALE, 0)
	card.BackgroundColor3 = Colors.ElementBg
	card.BackgroundTransparency = Colors.ElementBgTransparency
	card.LayoutOrder = index
	card.Parent = parent

	Helpers.addCorner(card, Radius.MD)

	-- Image area
	local imageArea = Instance.new("Frame")
	imageArea.Name = "ImageArea"
	imageArea.Size = UDim2.new(0.15, 0, 0.75, 0)
	imageArea.Position = UDim2.new(0.03, 0, 0.5, 0)
	imageArea.AnchorPoint = Vector2.new(0, 0.5)
	imageArea.BackgroundColor3 = Colors.Panel
	imageArea.Parent = card

	Helpers.addCorner(imageArea, Radius.SM)
	Helpers.addAspectRatio(imageArea, 1)

	local iconText = Instance.new("TextLabel")
	iconText.Name = "IconText"
	iconText.Size = UDim2.new(1, 0, 1, 0)
	iconText.BackgroundTransparency = 1
	iconText.Text = itemData.icon or "!"
	iconText.TextColor3 = AccentColor
	iconText.TextScaled = true
	iconText.Font = Enum.Font.GothamBold
	iconText.Parent = imageArea

	-- Name
	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "Name"
	nameLabel.Size = UDim2.new(0.45, 0, 0.28, 0)
	nameLabel.Position = UDim2.new(0.22, 0, 0.12, 0)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Text = itemData.name
	nameLabel.TextColor3 = Colors.TextPrimary
	nameLabel.TextScaled = true
	nameLabel.Font = Enum.Font.GothamBold
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	nameLabel.Parent = card

	Helpers.addTextStroke(nameLabel, 1.5)

	-- Description
	local descLabel = Instance.new("TextLabel")
	descLabel.Name = "Description"
	descLabel.Size = UDim2.new(0.45, 0, 0.22, 0)
	descLabel.Position = UDim2.new(0.22, 0, 0.40, 0)
	descLabel.BackgroundTransparency = 1
	descLabel.Text = itemData.description
	descLabel.TextColor3 = Colors.TextMuted
	descLabel.TextScaled = true
	descLabel.Font = Enum.Font.Gotham
	descLabel.TextXAlignment = Enum.TextXAlignment.Left
	descLabel.Parent = card

	Helpers.addTextStroke(descLabel, 1)

	-- Cooldown
	local cooldownLabel = Instance.new("TextLabel")
	cooldownLabel.Name = "Cooldown"
	cooldownLabel.Size = UDim2.new(0.45, 0, 0.18, 0)
	cooldownLabel.Position = UDim2.new(0.22, 0, 0.65, 0)
	cooldownLabel.BackgroundTransparency = 1
	cooldownLabel.Text = "Cooldown: " .. itemData.cooldown .. "s"
	cooldownLabel.TextColor3 = Colors.TextMuted
	cooldownLabel.TextScaled = true
	cooldownLabel.Font = Enum.Font.Gotham
	cooldownLabel.TextXAlignment = Enum.TextXAlignment.Left
	cooldownLabel.Parent = card

	Helpers.addTextStroke(cooldownLabel, 1)

	-- Use button
	local useBtn = Instance.new("TextButton")
	useBtn.Name = "UseBtn"
	useBtn.Size = UDim2.new(0.22, 0, 0.45, 0)
	useBtn.Position = UDim2.new(0.95, 0, 0.5, 0)
	useBtn.AnchorPoint = Vector2.new(1, 0.5)
	useBtn.BackgroundColor3 = AccentColor
	useBtn.Text = "R$ " .. itemData.price
	useBtn.TextColor3 = Colors.TextPrimary
	useBtn.TextScaled = true
	useBtn.Font = Enum.Font.GothamBold
	useBtn.Parent = card

	Helpers.addCorner(useBtn, Radius.SM)
	Helpers.addTextStroke(useBtn, 1.5)

	return card
end

local function createItemTemplate(parent)
	local card = Instance.new("Frame")
	card.Name = "Item_Template"
	card.Size = UDim2.new(1, 0, CONFIG.ITEM_HEIGHT_SCALE, 0)
	card.BackgroundColor3 = Colors.ElementBg
	card.BackgroundTransparency = Colors.ElementBgTransparency
	card.Visible = false
	card.Parent = parent

	Helpers.addCorner(card, Radius.MD)

	local imageArea = Instance.new("Frame")
	imageArea.Name = "ImageArea"
	imageArea.Size = UDim2.new(0.15, 0, 0.75, 0)
	imageArea.Position = UDim2.new(0.03, 0, 0.5, 0)
	imageArea.AnchorPoint = Vector2.new(0, 0.5)
	imageArea.BackgroundColor3 = Colors.Panel
	imageArea.Parent = card

	Helpers.addCorner(imageArea, Radius.SM)
	Helpers.addAspectRatio(imageArea, 1)

	local iconText = Instance.new("TextLabel")
	iconText.Name = "IconText"
	iconText.Size = UDim2.new(1, 0, 1, 0)
	iconText.BackgroundTransparency = 1
	iconText.Text = "!"
	iconText.TextColor3 = AccentColor
	iconText.TextScaled = true
	iconText.Font = Enum.Font.GothamBold
	iconText.Parent = imageArea

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "Name"
	nameLabel.Size = UDim2.new(0.45, 0, 0.28, 0)
	nameLabel.Position = UDim2.new(0.22, 0, 0.12, 0)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Text = "Sabotage Item"
	nameLabel.TextColor3 = Colors.TextPrimary
	nameLabel.TextScaled = true
	nameLabel.Font = Enum.Font.GothamBold
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	nameLabel.Parent = card

	Helpers.addTextStroke(nameLabel, 1.5)

	local descLabel = Instance.new("TextLabel")
	descLabel.Name = "Description"
	descLabel.Size = UDim2.new(0.45, 0, 0.22, 0)
	descLabel.Position = UDim2.new(0.22, 0, 0.40, 0)
	descLabel.BackgroundTransparency = 1
	descLabel.Text = "Description here"
	descLabel.TextColor3 = Colors.TextMuted
	descLabel.TextScaled = true
	descLabel.Font = Enum.Font.Gotham
	descLabel.TextXAlignment = Enum.TextXAlignment.Left
	descLabel.Parent = card

	Helpers.addTextStroke(descLabel, 1)

	local cooldownLabel = Instance.new("TextLabel")
	cooldownLabel.Name = "Cooldown"
	cooldownLabel.Size = UDim2.new(0.45, 0, 0.18, 0)
	cooldownLabel.Position = UDim2.new(0.22, 0, 0.65, 0)
	cooldownLabel.BackgroundTransparency = 1
	cooldownLabel.Text = "Cooldown: 60s"
	cooldownLabel.TextColor3 = Colors.TextMuted
	cooldownLabel.TextScaled = true
	cooldownLabel.Font = Enum.Font.Gotham
	cooldownLabel.TextXAlignment = Enum.TextXAlignment.Left
	cooldownLabel.Parent = card

	Helpers.addTextStroke(cooldownLabel, 1)

	local useBtn = Instance.new("TextButton")
	useBtn.Name = "UseBtn"
	useBtn.Size = UDim2.new(0.22, 0, 0.45, 0)
	useBtn.Position = UDim2.new(0.95, 0, 0.5, 0)
	useBtn.AnchorPoint = Vector2.new(1, 0.5)
	useBtn.BackgroundColor3 = AccentColor
	useBtn.Text = "R$ 0"
	useBtn.TextColor3 = Colors.TextPrimary
	useBtn.TextScaled = true
	useBtn.Font = Enum.Font.GothamBold
	useBtn.Parent = card

	Helpers.addCorner(useBtn, Radius.SM)
	Helpers.addTextStroke(useBtn, 1.5)

	return card
end

-- ============================================================================
-- BUILD SABOTAGE MENU
-- ============================================================================
local function buildSabotageMenu()
	-- Get or create DoneScreens folder
	local doneScreens = StarterGui:FindFirstChild("DoneScreens")
	if not doneScreens then
		doneScreens = Instance.new("Folder")
		doneScreens.Name = "DoneScreens"
		doneScreens.Parent = StarterGui
	end

	-- Remove existing
	local existing = doneScreens:FindFirstChild("SabotageMenu")
	if existing then
		existing:Destroy()
	end

	-- Root frame
	local sabotageMenu = Helpers.createMenuRoot(doneScreens, "SabotageMenu", CONFIG.MenuPreset)

	-- Main background
	Helpers.createMainBG(sabotageMenu, 1.20)

	-- Header
	Helpers.createHeader(sabotageMenu, "Sabotage", Gradients.Sabotage, Assets.StarIcon, 9)

	-- Content (Scroll List)
	local content = Helpers.createScrollContainer(sabotageMenu, UDim2.new(0.94, 0, 1.05, 0), UDim2.new(0.03, 0, 0.13, 0))

	-- Item template
	createItemTemplate(content)

	-- Create sabotage items
	for i, itemData in ipairs(CONFIG.SABOTAGE_ITEMS) do
		createSabotageItem(content, i, itemData)
	end

	ChangeHistoryService:SetWaypoint("Built SabotageMenu")

	print("[SabotageMenuBuilder] Created responsive SabotageMenu in StarterGui/DoneScreens")
	return sabotageMenu
end

-- ============================================================================
-- PLUGIN SETUP
-- ============================================================================
local toolbar = plugin:CreateToolbar("Menu Builders")
local buildButton = toolbar:CreateButton(
	"Build SabotageMenu",
	"Create responsive SabotageMenu in DoneScreens",
	"rbxassetid://6031280882"
)

buildButton.Click:Connect(function()
	buildSabotageMenu()
end)

print("[SabotageMenuBuilder] Plugin loaded - Click 'Build SabotageMenu' to generate")
