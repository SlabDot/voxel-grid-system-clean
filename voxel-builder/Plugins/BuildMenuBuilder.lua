--[[
	BuildMenuBuilder Plugin

	Creates a responsive BuildMenu UI in StarterGui/DoneScreens folder.
	Features:
	- Purple gradient "Index" header
	- Category tabs on left side
	- Block grid with search on right side
	- Scale-based sizing for responsive layout

	Usage:
	1. Open in Roblox Studio
	2. Click "Build BuildMenu" in the plugin toolbar
	3. Menu appears in StarterGui/DoneScreens/BuildMenu
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local StarterGui = game:GetService("StarterGui")

-- ============================================================================
-- EMBEDDED PLUGIN HELPERS (inlined for standalone plugin)
-- ============================================================================
local Helpers = {}
Helpers.MenuPresets = {
	buildMenu = { width = 0.85, height = 0.70, aspect = 1.4 }
}
Helpers.Radius = { None = 0, SM = 4, MD = 8, LG = 12, XL = 16, Full = 9999 }
Helpers.Stroke = { Thin = 1, Default = 2, Medium = 3, Thick = 5, HeaderText = 2.5, TitleText = 3.5 }
Helpers.Typography = { FontFamily = { Default = Enum.Font.Gotham, Medium = Enum.Font.GothamMedium, Bold = Enum.Font.GothamBold, Black = Enum.Font.GothamBlack } }
Helpers.Colors = {
	Panel = Color3.fromRGB(35, 35, 45),
	MainBg = Color3.fromRGB(0, 0, 0),
	MainBgTransparency = 0.65,
	ElementBg = Color3.fromRGB(0, 0, 0),
	ElementBgTransparency = 0.5,
	SlotBg = Color3.fromRGB(50, 50, 60),
	SlotBorder = Color3.fromRGB(80, 80, 95),
	TextPrimary = Color3.fromRGB(255, 255, 255),
	TextMuted = Color3.fromRGB(120, 120, 135),
	StrokeBlack = Color3.fromRGB(0, 0, 0),
	CategoryActive = Color3.fromRGB(100, 80, 160),
	CategoryInactive = Color3.fromRGB(60, 60, 75),
}
Helpers.HeaderGradients = {
	Build = { Color1 = Color3.fromRGB(140, 80, 200), Color2 = Color3.fromRGB(90, 50, 140) }
}
Helpers.Assets = { CloseButton = "rbxassetid://92829368191485" }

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
	preset = preset or Helpers.MenuPresets.buildMenu
	local menu = Instance.new("Frame")
	menu.Name = name
	menu.Size = UDim2.new(preset.width, 0, preset.height, 0)
	menu.Position = UDim2.new(0.5, 0, 0.5, 0)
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
	mainBG.Size = UDim2.new(1, 0, heightScale or 1, 0)
	mainBG.BackgroundColor3 = Helpers.Colors.MainBg
	mainBG.BackgroundTransparency = Helpers.Colors.MainBgTransparency
	mainBG.Parent = parent
	Helpers.addCorner(mainBG, Helpers.Radius.LG)
	Helpers.addStroke(mainBG, Helpers.Colors.StrokeBlack, Helpers.Stroke.Thick)
	return mainBG
end

function Helpers.createHeader(parent, title, gradientColors, icon, aspectRatio)
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0.12, 0)
	header.BackgroundTransparency = 1
	header.Parent = parent
	Helpers.addAspectRatio(header, aspectRatio or 12)

	local headerBG = Instance.new("Frame")
	headerBG.Name = "HeaderBG"
	headerBG.Size = UDim2.new(1, 0, 1, 0)
	headerBG.BackgroundColor3 = Color3.new(1, 1, 1)
	headerBG.Parent = header
	if gradientColors then Helpers.addGradient(headerBG, gradientColors.Color1, gradientColors.Color2) end
	Helpers.addCorner(headerBG, Helpers.Radius.LG)
	Helpers.addStroke(headerBG, Helpers.Colors.StrokeBlack, Helpers.Stroke.Thick)

	local headerTxT = Instance.new("Frame")
	headerTxT.Name = "HeaderTxT"
	headerTxT.Size = UDim2.new(0.50, 0, 0.71, 0)
	headerTxT.Position = UDim2.new(0.04, 0, 0.16, 0)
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
	closeBtn.Size = UDim2.new(0.05, 0, 0.67, 0)
	closeBtn.Position = UDim2.new(0.97, 0, 0.5, 0)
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
local Gradients = Helpers.HeaderGradients

-- ============================================================================
-- CONFIGURATION
-- ============================================================================
local CONFIG = {
	MENU_TITLE = "Index",
	MenuPreset = { width = 0.85, height = 0.70, aspect = 1.4 },

	-- Sample categories (runtime will populate from BuildingConfig)
	CATEGORIES = {
		{ id = "Normal", name = "Normal", color = Color3.fromRGB(100, 100, 120), order = 1 },
		{ id = "Nature", name = "Nature", color = Color3.fromRGB(80, 160, 80), order = 2 },
		{ id = "Industrial", name = "Industrial", color = Color3.fromRGB(160, 120, 80), order = 3 },
		{ id = "Decorative", name = "Decorative", color = Color3.fromRGB(180, 80, 160), order = 4 },
	},
}

-- ============================================================================
-- HELPER: CREATE CATEGORY BUTTON TEMPLATE
-- ============================================================================
local function createCategoryTemplate(parent)
	local btn = Instance.new("TextButton")
	btn.Name = "Category_Template"
	btn.Size = UDim2.new(1, 0, 0, 28)
	btn.BackgroundColor3 = Colors.CategoryInactive
	btn.BackgroundTransparency = 0.7
	btn.Text = "Category"
	btn.TextColor3 = Colors.TextPrimary
	btn.TextScaled = true
	btn.Font = Enum.Font.GothamMedium
	btn.AutoButtonColor = false
	btn.Visible = false
	btn.Parent = parent

	Helpers.addCorner(btn, Radius.SM)

	local constraint = Instance.new("UITextSizeConstraint")
	constraint.MinTextSize = 9
	constraint.MaxTextSize = 13
	constraint.Parent = btn

	return btn
end

-- ============================================================================
-- HELPER: CREATE BLOCK CARD TEMPLATE
-- ============================================================================
local function createBlockTemplate(parent)
	local card = Instance.new("Frame")
	card.Name = "Block_Template"
	card.BackgroundColor3 = Colors.SlotBg
	card.BackgroundTransparency = 0
	card.Visible = false
	card.Parent = parent

	Helpers.addCorner(card, Radius.MD)
	Helpers.addStroke(card, Colors.SlotBorder, 2)

	-- Selection stroke (hidden by default)
	local selectionStroke = Instance.new("UIStroke")
	selectionStroke.Name = "SelectionStroke"
	selectionStroke.Color = Color3.fromRGB(255, 200, 50)
	selectionStroke.Thickness = 3
	selectionStroke.Transparency = 1
	selectionStroke.Parent = card

	-- Click area FIRST (lowest layer) - invisible button for interaction
	local clickArea = Instance.new("TextButton")
	clickArea.Name = "ClickArea"
	clickArea.Size = UDim2.new(1, 0, 1, 0)
	clickArea.BackgroundTransparency = 1
	clickArea.Text = ""
	clickArea.ZIndex = 1
	clickArea.AutoButtonColor = false  -- Prevent gray effect on press
	clickArea.Parent = card

	-- Preview area (for 3D viewport) - on top of click area
	local previewArea = Instance.new("Frame")
	previewArea.Name = "PreviewArea"
	previewArea.Size = UDim2.new(0.9, 0, 0.52, 0)
	previewArea.Position = UDim2.new(0.5, 0, 0.03, 0)
	previewArea.AnchorPoint = Vector2.new(0.5, 0)
	previewArea.BackgroundTransparency = 1  -- Fully transparent for 3D viewport
	previewArea.ClipsDescendants = true
	previewArea.ZIndex = 2
	previewArea.Parent = card

	-- Block name - bigger and more visible
	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "BlockName"
	nameLabel.Size = UDim2.new(0.94, 0, 0.22, 0)
	nameLabel.Position = UDim2.new(0.5, 0, 0.56, 0)
	nameLabel.AnchorPoint = Vector2.new(0.5, 0)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Text = "Block Name"
	nameLabel.TextColor3 = Colors.TextPrimary
	nameLabel.TextScaled = true
	nameLabel.Font = Enum.Font.GothamBold
	nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
	nameLabel.ZIndex = 3
	nameLabel.Parent = card

	Helpers.addTextStroke(nameLabel, 2)

	local nameConstraint = Instance.new("UITextSizeConstraint")
	nameConstraint.MinTextSize = 10
	nameConstraint.MaxTextSize = 16
	nameConstraint.Parent = nameLabel

	-- Price label - more visible
	local priceLabel = Instance.new("TextLabel")
	priceLabel.Name = "PriceLabel"
	priceLabel.Size = UDim2.new(0.9, 0, 0.16, 0)
	priceLabel.Position = UDim2.new(0.5, 0, 0.78, 0)
	priceLabel.AnchorPoint = Vector2.new(0.5, 0)
	priceLabel.BackgroundTransparency = 1
	priceLabel.Text = "$0"
	priceLabel.TextColor3 = Color3.fromRGB(100, 255, 100)  -- Green for price
	priceLabel.TextScaled = true
	priceLabel.Font = Enum.Font.GothamBold
	priceLabel.ZIndex = 3
	priceLabel.Parent = card

	Helpers.addTextStroke(priceLabel, 1.5)

	local priceConstraint = Instance.new("UITextSizeConstraint")
	priceConstraint.MinTextSize = 9
	priceConstraint.MaxTextSize = 14
	priceConstraint.Parent = priceLabel

	-- Interactable indicator (small icon)
	local interactableIcon = Instance.new("TextLabel")
	interactableIcon.Name = "InteractableIcon"
	interactableIcon.Size = UDim2.new(0.2, 0, 0.12, 0)
	interactableIcon.Position = UDim2.new(0.95, 0, 0.02, 0)
	interactableIcon.AnchorPoint = Vector2.new(1, 0)
	interactableIcon.BackgroundTransparency = 1
	interactableIcon.Text = "⚡"
	interactableIcon.TextColor3 = Color3.fromRGB(255, 200, 50)
	interactableIcon.TextScaled = true
	interactableIcon.Font = Enum.Font.GothamBold
	interactableIcon.Visible = false
	interactableIcon.ZIndex = 4
	interactableIcon.Parent = card

	return card
end

-- ============================================================================
-- BUILD BUILD MENU
-- ============================================================================
local function buildBuildMenu()
	-- Get or create DoneScreens folder
	local doneScreens = StarterGui:FindFirstChild("DoneScreens")
	if not doneScreens then
		doneScreens = Instance.new("Folder")
		doneScreens.Name = "DoneScreens"
		doneScreens.Parent = StarterGui
	end

	-- Remove existing
	local existing = doneScreens:FindFirstChild("BuildMenu")
	if existing then
		existing:Destroy()
	end

	-- Root frame
	local buildMenu = Helpers.createMenuRoot(doneScreens, "BuildMenu", CONFIG.MenuPreset)

	-- Main background
	Helpers.createMainBG(buildMenu, 1)

	-- Header (purple gradient)
	Helpers.createHeader(buildMenu, CONFIG.MENU_TITLE, Gradients.Build, nil, 12)

	-- Left Panel (Categories)
	local leftPanel = Instance.new("Frame")
	leftPanel.Name = "Categories"
	leftPanel.Size = UDim2.new(0.22, 0, 0.82, 0)
	leftPanel.Position = UDim2.new(0.015, 0, 0.14, 0)
	leftPanel.BackgroundColor3 = Colors.ElementBg
	leftPanel.BackgroundTransparency = Colors.ElementBgTransparency
	leftPanel.Parent = buildMenu

	Helpers.addCorner(leftPanel, Radius.MD)

	-- Categories title
	local catTitle = Instance.new("TextLabel")
	catTitle.Name = "CategoriesTitle"
	catTitle.Size = UDim2.new(1, 0, 0.08, 0)
	catTitle.Position = UDim2.new(0, 0, 0.02, 0)
	catTitle.BackgroundTransparency = 1
	catTitle.Text = "Types"
	catTitle.TextColor3 = Colors.TextPrimary
	catTitle.TextScaled = true
	catTitle.Font = Enum.Font.GothamBold
	catTitle.Parent = leftPanel

	local catTitleConstraint = Instance.new("UITextSizeConstraint")
	catTitleConstraint.MinTextSize = 10
	catTitleConstraint.MaxTextSize = 16
	catTitleConstraint.Parent = catTitle

	Helpers.addTextStroke(catTitle, 1.5)

	-- Category container
	local catContainer = Instance.new("ScrollingFrame")
	catContainer.Name = "CatContainer"
	catContainer.Size = UDim2.new(0.92, 0, 0.86, 0)
	catContainer.Position = UDim2.new(0.04, 0, 0.12, 0)
	catContainer.BackgroundTransparency = 1
	catContainer.ScrollBarThickness = 3
	catContainer.ScrollBarImageColor3 = Colors.SlotBorder
	catContainer.AutomaticCanvasSize = Enum.AutomaticSize.Y
	catContainer.Parent = leftPanel

	local catLayout = Instance.new("UIListLayout")
	catLayout.Padding = UDim.new(0.02, 0)
	catLayout.SortOrder = Enum.SortOrder.LayoutOrder
	catLayout.Parent = catContainer

	-- Category template
	createCategoryTemplate(catContainer)

	-- Right Panel (Block Grid)
	local rightPanel = Instance.new("Frame")
	rightPanel.Name = "BlockGrid"
	rightPanel.Size = UDim2.new(0.745, 0, 0.82, 0)
	rightPanel.Position = UDim2.new(0.245, 0, 0.14, 0)
	rightPanel.BackgroundColor3 = Colors.ElementBg
	rightPanel.BackgroundTransparency = Colors.ElementBgTransparency
	rightPanel.Parent = buildMenu

	Helpers.addCorner(rightPanel, Radius.MD)

	-- Grid title
	local gridTitle = Instance.new("TextLabel")
	gridTitle.Name = "GridTitle"
	gridTitle.Size = UDim2.new(0.5, 0, 0.07, 0)
	gridTitle.Position = UDim2.new(0.02, 0, 0.01, 0)
	gridTitle.BackgroundTransparency = 1
	gridTitle.Text = "Normal!"
	gridTitle.TextColor3 = Colors.TextPrimary
	gridTitle.TextScaled = true
	gridTitle.Font = Enum.Font.GothamBold
	gridTitle.TextXAlignment = Enum.TextXAlignment.Left
	gridTitle.Parent = rightPanel

	local gridTitleConstraint = Instance.new("UITextSizeConstraint")
	gridTitleConstraint.MinTextSize = 12
	gridTitleConstraint.MaxTextSize = 18
	gridTitleConstraint.Parent = gridTitle

	Helpers.addTextStroke(gridTitle, 1.5)

	-- Search box
	local searchBox = Instance.new("TextBox")
	searchBox.Name = "SearchBox"
	searchBox.Size = UDim2.new(0.35, 0, 0.06, 0)
	searchBox.Position = UDim2.new(0.98, 0, 0.015, 0)
	searchBox.AnchorPoint = Vector2.new(1, 0)
	searchBox.BackgroundColor3 = Colors.SlotBg
	searchBox.Text = ""
	searchBox.PlaceholderText = "Search..."
	searchBox.PlaceholderColor3 = Colors.TextMuted
	searchBox.TextColor3 = Colors.TextPrimary
	searchBox.TextScaled = true
	searchBox.Font = Enum.Font.GothamMedium
	searchBox.Parent = rightPanel

	Helpers.addCorner(searchBox, Radius.SM)
	Helpers.addStroke(searchBox, Colors.SlotBorder, 1)

	local searchConstraint = Instance.new("UITextSizeConstraint")
	searchConstraint.MinTextSize = 9
	searchConstraint.MaxTextSize = 12
	searchConstraint.Parent = searchBox

	-- Grid scroll area
	local gridScroll = Instance.new("ScrollingFrame")
	gridScroll.Name = "GridScroll"
	gridScroll.Size = UDim2.new(0.96, 0, 0.86, 0)
	gridScroll.Position = UDim2.new(0.02, 0, 0.10, 0)
	gridScroll.BackgroundTransparency = 1
	gridScroll.ScrollBarThickness = 4
	gridScroll.ScrollBarImageColor3 = Colors.SlotBorder
	gridScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	gridScroll.Parent = rightPanel

	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.Name = "GridLayout"
	gridLayout.CellSize = UDim2.new(0.23, 0, 0.28, 0)
	gridLayout.CellPadding = UDim2.new(0.015, 0, 0.02, 0)
	gridLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = gridScroll

	Helpers.addScalePadding(gridScroll, 0.01)

	-- Block template
	createBlockTemplate(gridScroll)

	-- Legend
	local legend = Instance.new("TextLabel")
	legend.Name = "Legend"
	legend.Size = UDim2.new(0.35, 0, 0.04, 0)
	legend.Position = UDim2.new(0.99, 0, 0.97, 0)
	legend.AnchorPoint = Vector2.new(1, 1)
	legend.BackgroundTransparency = 1
	legend.Text = "  Interactable    Price Exp."
	legend.TextColor3 = Colors.TextMuted
	legend.TextScaled = true
	legend.Font = Enum.Font.Gotham
	legend.TextXAlignment = Enum.TextXAlignment.Right
	legend.Parent = buildMenu

	local legendConstraint = Instance.new("UITextSizeConstraint")
	legendConstraint.MinTextSize = 7
	legendConstraint.MaxTextSize = 10
	legendConstraint.Parent = legend

	ChangeHistoryService:SetWaypoint("Built BuildMenu")

	print("[BuildMenuBuilder] Created responsive BuildMenu in StarterGui/DoneScreens")
	return buildMenu
end

-- ============================================================================
-- PLUGIN SETUP
-- ============================================================================
local toolbar = plugin:CreateToolbar("Menu Builders")
local buildButton = toolbar:CreateButton(
	"Build BuildMenu",
	"Create responsive BuildMenu in DoneScreens",
	"rbxassetid://6031280882"
)

buildButton.Click:Connect(function()
	buildBuildMenu()
end)

print("[BuildMenuBuilder] Plugin loaded - Click 'Build BuildMenu' to generate")
