--[[
	AssetsMenuBuilder Plugin

	Creates a responsive AssetsMenu UI in StarterGui/DoneScreens folder.
	Features:
	- Two-panel layout (grid left, preview right)
	- Scale-based sizing for responsive layout
	- Item card template for inventory items
	- Configurable items and categories

	Usage:
	1. Open in Roblox Studio
	2. Click "Build AssetsMenu" in the plugin toolbar
	3. Menu appears in StarterGui/DoneScreens/AssetsMenu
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
	Success = Color3.fromRGB(34, 197, 94),
	TextPrimary = Color3.fromRGB(255, 255, 255), TextMuted = Color3.fromRGB(120, 120, 135),
	StrokeBlack = Color3.fromRGB(0, 0, 0),
}
Helpers.HeaderGradients = { Assets = { Color1 = Color3.fromRGB(100, 80, 180), Color2 = Color3.fromRGB(60, 40, 120) } }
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

function Helpers.createContent(parent, size, position)
	local content = Instance.new("Frame")
	content.Name = "Content"
	content.Size = size or UDim2.new(0.94, 0, 1.05, 0)
	content.Position = position or UDim2.new(0.03, 0, 0.13, 0)
	content.BackgroundTransparency = 1
	content.Parent = parent
	return content
end

local Colors = Helpers.Colors
local Radius = Helpers.Radius
local Assets = Helpers.Assets
local Gradients = Helpers.HeaderGradients

-- ============================================================================
-- CONFIGURATION - Customize inventory categories and items here
-- ============================================================================
local CONFIG = {
	MenuPreset = { width = 0.45, height = 0.55, aspect = 1.3 },

	-- Sample inventory items (customize this!)
	SAMPLE_ITEMS = {
		{ name = "Rare Pickaxe", rarity = "Rare", equipped = false, category = "Tools" },
		{ name = "Golden Helmet", rarity = "Legendary", equipped = true, category = "Hats" },
		{ name = "Speed Boots", rarity = "Epic", equipped = false, category = "Accessories" },
		{ name = "Builder's Gloves", rarity = "Common", equipped = false, category = "Accessories" },
		{ name = "Diamond Sword", rarity = "Legendary", equipped = false, category = "Tools" },
		{ name = "Mining Bag", rarity = "Rare", equipped = false, category = "Accessories" },
	},

	-- Rarity colors (customize these!)
	RARITY_COLORS = {
		Common = Color3.fromRGB(180, 180, 180),
		Rare = Color3.fromRGB(50, 150, 255),
		Epic = Color3.fromRGB(180, 50, 255),
		Legendary = Color3.fromRGB(255, 200, 50),
	},

	-- Item categories
	CATEGORIES = { "All", "Tools", "Hats", "Accessories" },
}

-- Menu-specific colors
local AccentColor = Color3.fromRGB(140, 120, 220)

-- ============================================================================
-- ITEM CARD HELPERS
-- ============================================================================
local function createItemCard(parent, index, itemData)
	local rarityColor = CONFIG.RARITY_COLORS[itemData.rarity] or CONFIG.RARITY_COLORS.Common

	local card = Instance.new("Frame")
	card.Name = "Item_" .. index
	card.BackgroundColor3 = Colors.Panel
	card.LayoutOrder = index
	card.Parent = parent

	Helpers.addCorner(card, Radius.SM)
	Helpers.addStroke(card, rarityColor, 2)

	-- Icon area
	local iconArea = Instance.new("Frame")
	iconArea.Name = "IconArea"
	iconArea.Size = UDim2.new(0.85, 0, 0.60, 0)
	iconArea.Position = UDim2.new(0.5, 0, 0.08, 0)
	iconArea.AnchorPoint = Vector2.new(0.5, 0)
	iconArea.BackgroundColor3 = Colors.ElementBg
	iconArea.BackgroundTransparency = Colors.ElementBgTransparency
	iconArea.Parent = card

	Helpers.addCorner(iconArea, Radius.SM)

	local iconText = Instance.new("TextLabel")
	iconText.Name = "IconText"
	iconText.Size = UDim2.new(1, 0, 1, 0)
	iconText.BackgroundTransparency = 1
	iconText.Text = itemData.name:sub(1, 1)
	iconText.TextColor3 = rarityColor
	iconText.TextScaled = true
	iconText.Font = Enum.Font.GothamBold
	iconText.Parent = iconArea

	-- Equipped badge
	if itemData.equipped then
		local badge = Instance.new("Frame")
		badge.Name = "EquippedBadge"
		badge.Size = UDim2.new(0.25, 0, 0.20, 0)
		badge.Position = UDim2.new(0.95, 0, 0.05, 0)
		badge.AnchorPoint = Vector2.new(1, 0)
		badge.BackgroundColor3 = Colors.Success
		badge.Parent = card

		Helpers.addCorner(badge, Radius.MD)
	end

	-- Click area
	local clickArea = Instance.new("TextButton")
	clickArea.Name = "ClickArea"
	clickArea.Size = UDim2.new(1, 0, 1, 0)
	clickArea.BackgroundTransparency = 1
	clickArea.Text = ""
	clickArea.Parent = card

	return card
end

local function createItemCardTemplate(parent)
	local card = Instance.new("Frame")
	card.Name = "Item_Template"
	card.BackgroundColor3 = Colors.Panel
	card.Visible = false
	card.Parent = parent

	Helpers.addCorner(card, Radius.SM)
	Helpers.addStroke(card, CONFIG.RARITY_COLORS.Common, 2)

	local iconArea = Instance.new("Frame")
	iconArea.Name = "IconArea"
	iconArea.Size = UDim2.new(0.85, 0, 0.60, 0)
	iconArea.Position = UDim2.new(0.5, 0, 0.08, 0)
	iconArea.AnchorPoint = Vector2.new(0.5, 0)
	iconArea.BackgroundColor3 = Colors.ElementBg
	iconArea.BackgroundTransparency = Colors.ElementBgTransparency
	iconArea.Parent = card

	Helpers.addCorner(iconArea, Radius.SM)

	local iconText = Instance.new("TextLabel")
	iconText.Name = "IconText"
	iconText.Size = UDim2.new(1, 0, 1, 0)
	iconText.BackgroundTransparency = 1
	iconText.Text = "?"
	iconText.TextColor3 = Colors.TextMuted
	iconText.TextScaled = true
	iconText.Font = Enum.Font.GothamBold
	iconText.Parent = iconArea

	local equippedBadge = Instance.new("Frame")
	equippedBadge.Name = "EquippedBadge"
	equippedBadge.Size = UDim2.new(0.20, 0, 0.20, 0)
	equippedBadge.Position = UDim2.new(0.95, 0, 0.05, 0)
	equippedBadge.AnchorPoint = Vector2.new(1, 0)
	equippedBadge.BackgroundColor3 = Colors.Success
	equippedBadge.Visible = false
	equippedBadge.Parent = card

	Helpers.addCorner(equippedBadge, Radius.MD)

	local clickArea = Instance.new("TextButton")
	clickArea.Name = "ClickArea"
	clickArea.Size = UDim2.new(1, 0, 1, 0)
	clickArea.BackgroundTransparency = 1
	clickArea.Text = ""
	clickArea.Parent = card

	return card
end

-- ============================================================================
-- BUILD ASSETS MENU
-- ============================================================================
local function buildAssetsMenu()
	-- Get or create DoneScreens folder
	local doneScreens = StarterGui:FindFirstChild("DoneScreens")
	if not doneScreens then
		doneScreens = Instance.new("Folder")
		doneScreens.Name = "DoneScreens"
		doneScreens.Parent = StarterGui
	end

	-- Remove existing
	local existing = doneScreens:FindFirstChild("AssetsMenu")
	if existing then
		existing:Destroy()
	end

	-- Root frame
	local assetsMenu = Helpers.createMenuRoot(doneScreens, "AssetsMenu", CONFIG.MenuPreset)

	-- Main background
	Helpers.createMainBG(assetsMenu, 1.15)

	-- Header
	Helpers.createHeader(assetsMenu, "Inventory", Gradients.Assets, Assets.StarIcon, 12)

	-- Content (Two-panel layout)
	local content = Helpers.createContent(assetsMenu, UDim2.new(0.94, 0, 1.00, 0), UDim2.new(0.03, 0, 0.12, 0))

	-- Grid area (Left side)
	local gridArea = Instance.new("ScrollingFrame")
	gridArea.Name = "GridArea"
	gridArea.Size = UDim2.new(0.54, 0, 1, 0)
	gridArea.Position = UDim2.new(0, 0, 0, 0)
	gridArea.BackgroundColor3 = Colors.ElementBg
	gridArea.BackgroundTransparency = Colors.ElementBgTransparency
	gridArea.BorderSizePixel = 0
	gridArea.ScrollBarThickness = 4
	gridArea.ScrollBarImageColor3 = Color3.fromRGB(100, 100, 120)
	gridArea.AutomaticCanvasSize = Enum.AutomaticSize.Y
	gridArea.Parent = content

	Helpers.addCorner(gridArea, Radius.MD)

	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellSize = UDim2.new(0.30, 0, 0.28, 0)
	gridLayout.CellPadding = UDim2.new(0.025, 0, 0.02, 0)
	gridLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = gridArea

	Helpers.addScalePadding(gridArea, 0.025)

	-- Item template
	createItemCardTemplate(gridArea)

	-- Create sample items
	for i, itemData in ipairs(CONFIG.SAMPLE_ITEMS) do
		createItemCard(gridArea, i, itemData)
	end

	-- Preview area (Right side)
	local previewArea = Instance.new("Frame")
	previewArea.Name = "PreviewArea"
	previewArea.Size = UDim2.new(0.44, 0, 1, 0)
	previewArea.Position = UDim2.new(0.56, 0, 0, 0)
	previewArea.BackgroundColor3 = Colors.ElementBg
	previewArea.BackgroundTransparency = Colors.ElementBgTransparency
	previewArea.Parent = content

	Helpers.addCorner(previewArea, Radius.MD)

	-- Preview image
	local previewImage = Instance.new("Frame")
	previewImage.Name = "PreviewImage"
	previewImage.Size = UDim2.new(0.85, 0, 0.45, 0)
	previewImage.Position = UDim2.new(0.5, 0, 0.03, 0)
	previewImage.AnchorPoint = Vector2.new(0.5, 0)
	previewImage.BackgroundColor3 = Colors.Panel
	previewImage.Parent = previewArea

	Helpers.addCorner(previewImage, Radius.MD)

	local previewIcon = Instance.new("TextLabel")
	previewIcon.Name = "Icon"
	previewIcon.Size = UDim2.new(1, 0, 1, 0)
	previewIcon.BackgroundTransparency = 1
	previewIcon.Text = "?"
	previewIcon.TextColor3 = Colors.TextMuted
	previewIcon.TextScaled = true
	previewIcon.Font = Enum.Font.GothamBold
	previewIcon.Parent = previewImage

	-- Preview name
	local previewName = Instance.new("TextLabel")
	previewName.Name = "PreviewName"
	previewName.Size = UDim2.new(0.85, 0, 0.10, 0)
	previewName.Position = UDim2.new(0.5, 0, 0.50, 0)
	previewName.AnchorPoint = Vector2.new(0.5, 0)
	previewName.BackgroundTransparency = 1
	previewName.Text = "Select an item"
	previewName.TextColor3 = Colors.TextPrimary
	previewName.TextScaled = true
	previewName.Font = Enum.Font.GothamBold
	previewName.Parent = previewArea

	Helpers.addTextStroke(previewName, 2)

	-- Preview type
	local previewType = Instance.new("TextLabel")
	previewType.Name = "PreviewType"
	previewType.Size = UDim2.new(0.85, 0, 0.07, 0)
	previewType.Position = UDim2.new(0.5, 0, 0.62, 0)
	previewType.AnchorPoint = Vector2.new(0.5, 0)
	previewType.BackgroundTransparency = 1
	previewType.Text = ""
	previewType.TextColor3 = Colors.TextMuted
	previewType.TextScaled = true
	previewType.Font = Enum.Font.Gotham
	previewType.Parent = previewArea

	Helpers.addTextStroke(previewType, 1)

	-- Preview rarity
	local previewRarity = Instance.new("TextLabel")
	previewRarity.Name = "PreviewRarity"
	previewRarity.Size = UDim2.new(0.85, 0, 0.07, 0)
	previewRarity.Position = UDim2.new(0.5, 0, 0.71, 0)
	previewRarity.AnchorPoint = Vector2.new(0.5, 0)
	previewRarity.BackgroundTransparency = 1
	previewRarity.Text = ""
	previewRarity.TextColor3 = Colors.TextMuted
	previewRarity.TextScaled = true
	previewRarity.Font = Enum.Font.GothamMedium
	previewRarity.Parent = previewArea

	Helpers.addTextStroke(previewRarity, 1)

	-- Equip button
	local equipBtn = Instance.new("TextButton")
	equipBtn.Name = "EquipBtn"
	equipBtn.Size = UDim2.new(0.85, 0, 0.12, 0)
	equipBtn.Position = UDim2.new(0.5, 0, 0.95, 0)
	equipBtn.AnchorPoint = Vector2.new(0.5, 1)
	equipBtn.BackgroundColor3 = Colors.Success
	equipBtn.Text = "Equip"
	equipBtn.TextColor3 = Colors.TextPrimary
	equipBtn.TextScaled = true
	equipBtn.Font = Enum.Font.GothamBold
	equipBtn.Visible = false
	equipBtn.Parent = previewArea

	Helpers.addCorner(equipBtn, Radius.MD)
	Helpers.addTextStroke(equipBtn, 1.5)

	ChangeHistoryService:SetWaypoint("Built AssetsMenu")

	print("[AssetsMenuBuilder] Created responsive AssetsMenu in StarterGui/DoneScreens")
	return assetsMenu
end

-- ============================================================================
-- PLUGIN SETUP
-- ============================================================================
local toolbar = plugin:CreateToolbar("Menu Builders")
local buildButton = toolbar:CreateButton(
	"Build AssetsMenu",
	"Create responsive AssetsMenu in DoneScreens",
	"rbxassetid://6031280882"
)

buildButton.Click:Connect(function()
	buildAssetsMenu()
end)

print("[AssetsMenuBuilder] Plugin loaded - Click 'Build AssetsMenu' to generate")
