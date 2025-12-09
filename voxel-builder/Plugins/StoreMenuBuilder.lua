--[[
	StoreMenuBuilder Plugin

	Creates a responsive StoreMenu UI in StarterGui/DoneScreens folder.
	Features:
	- Scale-based sizing for responsive layout
	- Grid of purchasable item cards
	- Configurable store items

	Usage:
	1. Open in Roblox Studio
	2. Click "Build StoreMenu" in the plugin toolbar
	3. Menu appears in StarterGui/DoneScreens/StoreMenu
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
Helpers.HeaderGradients = { Store = { Color1 = Color3.fromRGB(0, 180, 100), Color2 = Color3.fromRGB(0, 120, 60) } }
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

local Colors = Helpers.Colors
local Radius = Helpers.Radius
local Assets = Helpers.Assets
local Gradients = Helpers.HeaderGradients

-- ============================================================================
-- CONFIGURATION - CUSTOMIZE YOUR STORE ITEMS HERE
-- ============================================================================
local CONFIG = {
	MENU_TITLE = "Store",
	MenuPreset = { width = 0.40, height = 0.60, aspect = 1.1 },

	-- Store items - add/edit items here
	ITEMS = {
		{ name = "100 Coins", price = 50, productId = 0, image = "" },
		{ name = "500 Coins", price = 200, productId = 0, image = "" },
		{ name = "VIP Pass", price = 500, productId = 0, image = "" },
		{ name = "Extra Slot", price = 150, productId = 0, image = "" },
		{ name = "Speed Boost", price = 75, productId = 0, image = "" },
		{ name = "Block Pack", price = 300, productId = 0, image = "" },
	},
}

-- ============================================================================
-- HELPER: CREATE ITEM CARD
-- ============================================================================
local function createItemCard(parent, itemData, layoutOrder)
	local card = Instance.new("Frame")
	card.Name = "Item_" .. layoutOrder
	card.BackgroundColor3 = Colors.ElementBg
	card.BackgroundTransparency = Colors.ElementBgTransparency
	card.LayoutOrder = layoutOrder
	card.Parent = parent

	Helpers.addCorner(card, Radius.MD)

	-- Image area
	local imageArea = Instance.new("Frame")
	imageArea.Name = "ImageArea"
	imageArea.Size = UDim2.new(0.85, 0, 0.50, 0)
	imageArea.Position = UDim2.new(0.5, 0, 0.08, 0)
	imageArea.AnchorPoint = Vector2.new(0.5, 0)
	imageArea.BackgroundColor3 = Colors.Panel
	imageArea.Parent = card

	Helpers.addCorner(imageArea, Radius.SM)

	-- Image or placeholder
	if itemData.image and itemData.image ~= "" then
		local imageLabel = Instance.new("ImageLabel")
		imageLabel.Name = "ItemImage"
		imageLabel.Size = UDim2.new(1, 0, 1, 0)
		imageLabel.BackgroundTransparency = 1
		imageLabel.Image = itemData.image
		imageLabel.ScaleType = Enum.ScaleType.Fit
		imageLabel.Parent = imageArea
	else
		local iconText = Instance.new("TextLabel")
		iconText.Name = "IconText"
		iconText.Size = UDim2.new(1, 0, 1, 0)
		iconText.BackgroundTransparency = 1
		iconText.Text = "?"
		iconText.TextColor3 = Colors.TextMuted
		iconText.TextScaled = true
		iconText.Font = Enum.Font.GothamBold
		iconText.Parent = imageArea
	end

	-- Item name
	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "Name"
	nameLabel.Size = UDim2.new(0.85, 0, 0.15, 0)
	nameLabel.Position = UDim2.new(0.5, 0, 0.60, 0)
	nameLabel.AnchorPoint = Vector2.new(0.5, 0)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Text = itemData.name
	nameLabel.TextColor3 = Colors.TextPrimary
	nameLabel.TextScaled = true
	nameLabel.Font = Enum.Font.GothamMedium
	nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
	nameLabel.Parent = card

	Helpers.addTextStroke(nameLabel, 1.5)

	-- Buy button
	local buyBtn = Instance.new("TextButton")
	buyBtn.Name = "BuyBtn"
	buyBtn.Size = UDim2.new(0.85, 0, 0.18, 0)
	buyBtn.Position = UDim2.new(0.5, 0, 0.92, 0)
	buyBtn.AnchorPoint = Vector2.new(0.5, 1)
	buyBtn.BackgroundColor3 = Colors.Success
	buyBtn.Text = "R$ " .. itemData.price
	buyBtn.TextColor3 = Colors.TextPrimary
	buyBtn.TextScaled = true
	buyBtn.Font = Enum.Font.GothamBold
	buyBtn.Parent = card

	if itemData.productId and itemData.productId > 0 then
		buyBtn:SetAttribute("ProductId", itemData.productId)
	end

	Helpers.addCorner(buyBtn, Radius.SM)
	Helpers.addTextStroke(buyBtn, 1.5)

	return card
end

-- ============================================================================
-- BUILD STORE MENU
-- ============================================================================
local function buildStoreMenu()
	-- Get or create DoneScreens folder
	local doneScreens = StarterGui:FindFirstChild("DoneScreens")
	if not doneScreens then
		doneScreens = Instance.new("Folder")
		doneScreens.Name = "DoneScreens"
		doneScreens.Parent = StarterGui
	end

	-- Remove existing
	local existing = doneScreens:FindFirstChild("StoreMenu")
	if existing then
		existing:Destroy()
	end

	-- Root frame
	local storeMenu = Helpers.createMenuRoot(doneScreens, "StoreMenu", CONFIG.MenuPreset)

	-- Main background
	Helpers.createMainBG(storeMenu, 1.15)

	-- Header
	Helpers.createHeader(storeMenu, CONFIG.MENU_TITLE, Gradients.Store, Assets.StarIcon, 10)

	-- Content (Grid Area)
	local content = Instance.new("ScrollingFrame")
	content.Name = "Content"
	content.Size = UDim2.new(0.94, 0, 1.00, 0)
	content.Position = UDim2.new(0.03, 0, 0.13, 0)
	content.BackgroundColor3 = Colors.ElementBg
	content.BackgroundTransparency = Colors.ElementBgTransparency
	content.BorderSizePixel = 0
	content.ScrollBarThickness = 4
	content.ScrollBarImageColor3 = Color3.fromRGB(100, 100, 120)
	content.AutomaticCanvasSize = Enum.AutomaticSize.Y
	content.Parent = storeMenu

	Helpers.addCorner(content, Radius.MD)

	-- Grid layout
	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellSize = UDim2.new(0.30, 0, 0.40, 0)
	gridLayout.CellPadding = UDim2.new(0.025, 0, 0.03, 0)
	gridLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = content

	Helpers.addScalePadding(content, 0.02)

	-- Create items from config
	for i, itemData in ipairs(CONFIG.ITEMS) do
		createItemCard(content, itemData, i)
	end

	ChangeHistoryService:SetWaypoint("Built StoreMenu")

	print("[StoreMenuBuilder] Created responsive StoreMenu in StarterGui/DoneScreens")
	return storeMenu
end

-- ============================================================================
-- PLUGIN SETUP
-- ============================================================================
local toolbar = plugin:CreateToolbar("Menu Builders")
local buildButton = toolbar:CreateButton(
	"Build StoreMenu",
	"Create responsive StoreMenu in DoneScreens",
	"rbxassetid://6031280882"
)

buildButton.Click:Connect(function()
	buildStoreMenu()
end)

print("[StoreMenuBuilder] Plugin loaded - Click 'Build StoreMenu' to generate")
