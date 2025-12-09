--[[
	ConfigPopupBuilder Plugin

	Creates a responsive ConfigPopup UI in StarterGui/DoneScreens folder.
	Features:
	- Header with block preview, name, and close button
	- Color/Material tabs with Reset button
	- Grid of color/material buttons with templates
	- Scale-based sizing for responsive layout

	Usage:
	1. Open in Roblox Studio
	2. Click "Build ConfigPopup" in the plugin toolbar
	3. Menu appears in StarterGui/DoneScreens/ConfigPopup
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local StarterGui = game:GetService("StarterGui")

-- ============================================================================
-- EMBEDDED PLUGIN HELPERS (inlined for standalone plugin)
-- ============================================================================
local Helpers = {}
Helpers.MenuPresets = {
	configPopup = { width = 0.60, height = 0.65, aspect = 1.1 }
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
	TextSecondary = Color3.fromRGB(180, 180, 190),
	TextMuted = Color3.fromRGB(120, 120, 135),
	StrokeBlack = Color3.fromRGB(0, 0, 0),
	Warning = Color3.fromRGB(251, 191, 36),
	Success = Color3.fromRGB(34, 197, 94),
	TabActive = Color3.fromRGB(251, 191, 36),
	TabInactive = Color3.fromRGB(50, 50, 60),
}
Helpers.HeaderGradients = {
	Config = { Color1 = Color3.fromRGB(100, 100, 140), Color2 = Color3.fromRGB(60, 60, 90) }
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
	preset = preset or Helpers.MenuPresets.configPopup
	local menu = Instance.new("Frame")
	menu.Name = name
	menu.Size = UDim2.new(preset.width, 0, preset.height, 0)
	menu.Position = UDim2.new(0.75, 0, 0.5, 0)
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
	mainBG.ZIndex = 1  -- Ensure background is behind content
	mainBG.Parent = parent
	Helpers.addCorner(mainBG, Helpers.Radius.LG)
	Helpers.addStroke(mainBG, Helpers.Colors.StrokeBlack, Helpers.Stroke.Thick)
	return mainBG
end

local Colors = Helpers.Colors
local Radius = Helpers.Radius
local Gradients = Helpers.HeaderGradients

-- ============================================================================
-- CONFIGURATION
-- ============================================================================
local CONFIG = {
	MENU_TITLE = "Configure",
	MenuPreset = { width = 0.60, height = 0.65, aspect = 1.1 },

	-- Sample colors (runtime will load from BuildingConfig)
	COLORS = {
		{ id = "white", name = "White", color = Color3.fromRGB(255, 255, 255) },
		{ id = "lightgray", name = "Light Gray", color = Color3.fromRGB(200, 200, 200) },
		{ id = "gray", name = "Gray", color = Color3.fromRGB(128, 128, 128) },
		{ id = "darkgray", name = "Dark Gray", color = Color3.fromRGB(64, 64, 64) },
		{ id = "black", name = "Black", color = Color3.fromRGB(20, 20, 20) },
		{ id = "red", name = "Red", color = Color3.fromRGB(220, 50, 50) },
		{ id = "green", name = "Green", color = Color3.fromRGB(50, 220, 50) },
		{ id = "blue", name = "Blue", color = Color3.fromRGB(50, 50, 220) },
	},

	-- Sample materials (runtime will use full list)
	MATERIALS = {
		{ id = "Plastic", name = "Plastic" },
		{ id = "Wood", name = "Wood" },
		{ id = "Slate", name = "Slate" },
		{ id = "Concrete", name = "Concrete" },
	},
}

-- ============================================================================
-- HELPER: CREATE COLOR BUTTON TEMPLATE
-- ============================================================================
local function createColorTemplate(parent)
	local btn = Instance.new("TextButton")
	btn.Name = "Color_Template"
	btn.Size = UDim2.new(1, 0, 1, 0)
	btn.BackgroundColor3 = Colors.TextPrimary
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = false
	btn.Text = ""
	btn.Visible = false
	btn.Parent = parent

	Helpers.addCorner(btn, Radius.SM)

	-- Selection stroke (starts subtle)
	local stroke = Instance.new("UIStroke")
	stroke.Name = "SelectionStroke"
	stroke.Color = Colors.SlotBorder
	stroke.Thickness = 2
	stroke.Transparency = 0.5
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = btn

	-- Default indicator badge
	local badge = Instance.new("TextLabel")
	badge.Name = "DefaultBadge"
	badge.Size = UDim2.new(0, 14, 0, 14)
	badge.Position = UDim2.new(1, -2, 0, 2)
	badge.AnchorPoint = Vector2.new(1, 0)
	badge.BackgroundColor3 = Colors.Panel
	badge.Text = "D"
	badge.TextColor3 = Colors.TextSecondary
	badge.TextSize = 9
	badge.Font = Enum.Font.GothamBold
	badge.Visible = false
	badge.Parent = btn

	Helpers.addCorner(badge, 4)

	return btn
end

-- ============================================================================
-- HELPER: CREATE MATERIAL BUTTON TEMPLATE
-- ============================================================================
local function createMaterialTemplate(parent)
	local btn = Instance.new("TextButton")
	btn.Name = "Material_Template"
	btn.Size = UDim2.new(1, 0, 1, 0)
	btn.BackgroundColor3 = Colors.SlotBg
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = false
	btn.Text = "Mat"
	btn.TextColor3 = Colors.TextSecondary
	btn.TextSize = 10
	btn.Font = Enum.Font.GothamBold
	btn.Visible = false
	btn.Parent = parent

	Helpers.addCorner(btn, Radius.SM)

	-- Selection stroke (starts subtle)
	local stroke = Instance.new("UIStroke")
	stroke.Name = "SelectionStroke"
	stroke.Color = Colors.SlotBorder
	stroke.Thickness = 1
	stroke.Transparency = 0.5
	stroke.Parent = btn

	-- Default indicator badge
	local badge = Instance.new("TextLabel")
	badge.Name = "DefaultBadge"
	badge.Size = UDim2.new(0, 14, 0, 14)
	badge.Position = UDim2.new(1, -2, 0, 2)
	badge.AnchorPoint = Vector2.new(1, 0)
	badge.BackgroundColor3 = Colors.Panel
	badge.Text = "D"
	badge.TextColor3 = Colors.TextSecondary
	badge.TextSize = 9
	badge.Font = Enum.Font.GothamBold
	badge.Visible = false
	badge.Parent = btn

	Helpers.addCorner(badge, 4)

	return btn
end

-- ============================================================================
-- BUILD CONFIG POPUP
-- ============================================================================
local function buildConfigPopup()
	-- Get or create DoneScreens folder
	local doneScreens = StarterGui:FindFirstChild("DoneScreens")
	if not doneScreens then
		doneScreens = Instance.new("Folder")
		doneScreens.Name = "DoneScreens"
		doneScreens.Parent = StarterGui
	end

	-- Remove existing
	local existing = doneScreens:FindFirstChild("ConfigPopup")
	if existing then
		existing:Destroy()
	end

	-- Root frame (halfway to right) - styled directly, no separate MainBG
	local configPopup = Instance.new("Frame")
	configPopup.Name = "ConfigPopup"
	configPopup.Size = UDim2.new(CONFIG.MenuPreset.width, 0, CONFIG.MenuPreset.height, 0)
	configPopup.Position = UDim2.new(0.75, 0, 0.5, 0)
	configPopup.AnchorPoint = Vector2.new(0.5, 0.5)
	configPopup.BackgroundColor3 = Colors.MainBg
	configPopup.BackgroundTransparency = Colors.MainBgTransparency
	configPopup.Visible = false
	configPopup.Parent = doneScreens

	Helpers.addAspectRatio(configPopup, CONFIG.MenuPreset.aspect)
	Helpers.addCorner(configPopup, Radius.LG)
	Helpers.addStroke(configPopup, Colors.StrokeBlack, Helpers.Stroke.Thick)

	-- Header frame
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(0.92, 0, 0.08, 0)
	header.Position = UDim2.new(0.04, 0, 0.015, 0)
	header.BackgroundTransparency = 1
	header.Parent = configPopup

	-- Icon frame (3D preview area)
	local iconFrame = Instance.new("Frame")
	iconFrame.Name = "IconFrame"
	iconFrame.Size = UDim2.new(0.15, 0, 1, 0)
	iconFrame.Position = UDim2.new(0, 0, 0, 0)
	iconFrame.BackgroundColor3 = Colors.Panel
	iconFrame.Parent = header

	Helpers.addCorner(iconFrame, Radius.MD)

	-- Placeholder for 3D preview
	local iconPlaceholder = Instance.new("TextLabel")
	iconPlaceholder.Name = "IconPlaceholder"
	iconPlaceholder.Size = UDim2.new(1, 0, 1, 0)
	iconPlaceholder.BackgroundTransparency = 1
	iconPlaceholder.Text = "?"
	iconPlaceholder.TextColor3 = Colors.TextMuted
	iconPlaceholder.TextScaled = true
	iconPlaceholder.Font = Enum.Font.GothamBold
	iconPlaceholder.Parent = iconFrame

	-- Title label
	local titleLabel = Instance.new("TextLabel")
	titleLabel.Name = "Title"
	titleLabel.Size = UDim2.new(0.55, 0, 0.45, 0)
	titleLabel.Position = UDim2.new(0.18, 0, 0.05, 0)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Text = "Configure"
	titleLabel.TextColor3 = Colors.TextPrimary
	titleLabel.TextScaled = true
	titleLabel.Font = Enum.Font.GothamBold
	titleLabel.TextXAlignment = Enum.TextXAlignment.Left
	titleLabel.Parent = header

	local titleConstraint = Instance.new("UITextSizeConstraint")
	titleConstraint.MinTextSize = 12
	titleConstraint.MaxTextSize = 16
	titleConstraint.Parent = titleLabel

	Helpers.addTextStroke(titleLabel, 1.5)

	-- Block name label
	local blockNameLabel = Instance.new("TextLabel")
	blockNameLabel.Name = "BlockName"
	blockNameLabel.Size = UDim2.new(0.55, 0, 0.40, 0)
	blockNameLabel.Position = UDim2.new(0.18, 0, 0.52, 0)
	blockNameLabel.BackgroundTransparency = 1
	blockNameLabel.Text = "Block Name"
	blockNameLabel.TextColor3 = Colors.TextSecondary
	blockNameLabel.TextScaled = true
	blockNameLabel.Font = Enum.Font.Gotham
	blockNameLabel.TextXAlignment = Enum.TextXAlignment.Left
	blockNameLabel.Parent = header

	local blockNameConstraint = Instance.new("UITextSizeConstraint")
	blockNameConstraint.MinTextSize = 10
	blockNameConstraint.MaxTextSize = 13
	blockNameConstraint.Parent = blockNameLabel

	-- Close button
	local closeBtn = Instance.new("ImageButton")
	closeBtn.Name = "CloseButton"
	closeBtn.Size = UDim2.new(0.10, 0, 0.85, 0)
	closeBtn.Position = UDim2.new(1, 0, 0.5, 0)
	closeBtn.AnchorPoint = Vector2.new(1, 0.5)
	closeBtn.BackgroundTransparency = 1
	closeBtn.Parent = header

	local xText = Instance.new("TextLabel")
	xText.Name = "X"
	xText.Size = UDim2.new(0.6, 0, 0.8, 0)
	xText.Position = UDim2.new(0.2, 0, 0.1, 0)
	xText.BackgroundTransparency = 1
	xText.Text = "X"
	xText.TextColor3 = Colors.TextPrimary
	xText.TextScaled = true
	xText.Font = Enum.Font.GothamBlack
	xText.Parent = closeBtn

	Helpers.addTextStroke(xText, Helpers.Stroke.TitleText)

	local closeBtnBg = Instance.new("ImageLabel")
	closeBtnBg.Name = "CloseButtonBG"
	closeBtnBg.Size = UDim2.new(1, 0, 1, 0)
	closeBtnBg.BackgroundTransparency = 1
	closeBtnBg.Image = Helpers.Assets.CloseButton
	closeBtnBg.Parent = closeBtn

	-- Tab container
	local tabContainer = Instance.new("Frame")
	tabContainer.Name = "Tabs"
	tabContainer.Size = UDim2.new(0.92, 0, 0.055, 0)
	tabContainer.Position = UDim2.new(0.04, 0, 0.105, 0)
	tabContainer.BackgroundTransparency = 1
	tabContainer.Parent = configPopup

	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0.01, 0)
	tabLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	tabLayout.Parent = tabContainer

	-- Color tab
	local colorTab = Instance.new("TextButton")
	colorTab.Name = "ColorTab"
	colorTab.Size = UDim2.new(0.35, 0, 1, 0)
	colorTab.BackgroundColor3 = Colors.Warning  -- Yellow for color tab
	colorTab.Text = "Color"
	colorTab.TextColor3 = Color3.fromRGB(30, 30, 35)
	colorTab.TextScaled = true
	colorTab.Font = Enum.Font.GothamBold
	colorTab.LayoutOrder = 1
	colorTab.AutoButtonColor = false
	colorTab.Parent = tabContainer

	Helpers.addCorner(colorTab, Radius.SM)

	local colorTabConstraint = Instance.new("UITextSizeConstraint")
	colorTabConstraint.MinTextSize = 10
	colorTabConstraint.MaxTextSize = 13
	colorTabConstraint.Parent = colorTab

	-- Reset button (middle)
	local resetBtn = Instance.new("TextButton")
	resetBtn.Name = "ResetBtn"
	resetBtn.Size = UDim2.new(0.15, 0, 1, 0)
	resetBtn.BackgroundColor3 = Colors.SlotBg
	resetBtn.Text = "\226\159\179"  -- Circular arrow
	resetBtn.TextColor3 = Colors.TextSecondary
	resetBtn.TextScaled = true
	resetBtn.Font = Enum.Font.Gotham
	resetBtn.LayoutOrder = 2
	resetBtn.AutoButtonColor = false
	resetBtn.Parent = tabContainer

	Helpers.addCorner(resetBtn, Radius.SM)

	-- Material tab
	local materialTab = Instance.new("TextButton")
	materialTab.Name = "MaterialTab"
	materialTab.Size = UDim2.new(0.35, 0, 1, 0)
	materialTab.BackgroundColor3 = Colors.SlotBg
	materialTab.Text = "Material"
	materialTab.TextColor3 = Colors.TextSecondary
	materialTab.TextScaled = true
	materialTab.Font = Enum.Font.GothamBold
	materialTab.LayoutOrder = 3
	materialTab.AutoButtonColor = false
	materialTab.Parent = tabContainer

	Helpers.addCorner(materialTab, Radius.SM)

	local materialTabConstraint = Instance.new("UITextSizeConstraint")
	materialTabConstraint.MinTextSize = 10
	materialTabConstraint.MaxTextSize = 13
	materialTabConstraint.Parent = materialTab

	-- Content scroll frame
	local content = Instance.new("ScrollingFrame")
	content.Name = "Content"
	content.Size = UDim2.new(0.92, 0, 0.81, 0)
	content.Position = UDim2.new(0.04, 0, 0.17, 0)
	content.BackgroundColor3 = Colors.Panel
	content.BackgroundTransparency = 0.5
	content.BorderSizePixel = 0
	content.ScrollBarThickness = 4
	content.ScrollBarImageColor3 = Colors.SlotBorder
	content.CanvasSize = UDim2.new(0, 0, 0, 0)
	content.AutomaticCanvasSize = Enum.AutomaticSize.Y
	content.Parent = configPopup

	Helpers.addCorner(content, Radius.MD)

	local contentPadding = Instance.new("UIPadding")
	contentPadding.PaddingTop = UDim.new(0.015, 0)
	contentPadding.PaddingLeft = UDim.new(0.015, 0)
	contentPadding.PaddingRight = UDim.new(0.015, 0)
	contentPadding.PaddingBottom = UDim.new(0.015, 0)
	contentPadding.Parent = content

	local contentGrid = Instance.new("UIGridLayout")
	contentGrid.Name = "ContentGrid"
	contentGrid.CellSize = UDim2.new(0.22, 0, 0.12, 0)
	contentGrid.CellPadding = UDim2.new(0.025, 0, 0.015, 0)
	contentGrid.SortOrder = Enum.SortOrder.LayoutOrder
	contentGrid.Parent = content

	-- Color template
	createColorTemplate(content)

	-- Material template
	createMaterialTemplate(content)

	-- No config message label (hidden by default)
	local noConfigLabel = Instance.new("TextLabel")
	noConfigLabel.Name = "NoConfigLabel"
	noConfigLabel.Size = UDim2.new(0.9, 0, 0.15, 0)
	noConfigLabel.Position = UDim2.new(0.5, 0, 0.5, 0)
	noConfigLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	noConfigLabel.BackgroundTransparency = 1
	noConfigLabel.Text = "No customization available"
	noConfigLabel.TextColor3 = Colors.TextMuted
	noConfigLabel.TextScaled = true
	noConfigLabel.Font = Enum.Font.Gotham
	noConfigLabel.TextWrapped = true
	noConfigLabel.Visible = false
	noConfigLabel.Parent = content

	local noConfigConstraint = Instance.new("UITextSizeConstraint")
	noConfigConstraint.MinTextSize = 10
	noConfigConstraint.MaxTextSize = 14
	noConfigConstraint.Parent = noConfigLabel

	ChangeHistoryService:SetWaypoint("Built ConfigPopup")

	print("[ConfigPopupBuilder] Created responsive ConfigPopup in StarterGui/DoneScreens")
	return configPopup
end

-- ============================================================================
-- PLUGIN SETUP
-- ============================================================================
local toolbar = plugin:CreateToolbar("Menu Builders")
local buildButton = toolbar:CreateButton(
	"Build ConfigPopup",
	"Create responsive ConfigPopup in DoneScreens",
	"rbxassetid://6031280882"
)

buildButton.Click:Connect(function()
	buildConfigPopup()
end)

print("[ConfigPopupBuilder] Plugin loaded - Click 'Build ConfigPopup' to generate")
