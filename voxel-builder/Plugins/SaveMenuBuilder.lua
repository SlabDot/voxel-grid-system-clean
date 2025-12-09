--[[
	SaveMenuBuilder Plugin

	Creates a responsive SaveMenu UI in StarterGui/DoneScreens folder.
	Features:
	- Scale-based sizing for responsive layout
	- UIAspectRatioConstraint for proper proportions
	- Grid system compatible structure
	- UIFramework integration ready

	Usage:
	1. Open in Roblox Studio
	2. Click "Build SaveMenu" in the plugin toolbar
	3. Menu appears in StarterGui/DoneScreens/SaveMenu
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
	TextPrimary = Color3.fromRGB(255, 255, 255), TextSecondary = Color3.fromRGB(180, 180, 190),
	TextMuted = Color3.fromRGB(120, 120, 135), StrokeBlack = Color3.fromRGB(0, 0, 0),
}
Helpers.HeaderGradients = { Save = { Color1 = Color3.fromRGB(100, 180, 255), Color2 = Color3.fromRGB(60, 120, 200) } }
Helpers.Assets = {
	CloseButton = "rbxassetid://92829368191485", StarIcon = "rbxassetid://107365270394884",
	BigButton = "rbxassetid://130171986672749", NegButton = "rbxassetid://72687599363780",
}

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
local Stroke = Helpers.Stroke
local Gradients = Helpers.HeaderGradients

-- ============================================================================
-- CONFIGURATION
-- ============================================================================
local CONFIG = {
	-- UI Dimensions (using medium preset)
	MenuPreset = Helpers.MenuPresets.medium,

	-- Slot Settings
	MaxSlots = 3,
	SlotHeight = 0.30,

	-- Slot Card Layout
	SlotIcon = { Width = 0.15, Height = 0.70, Radius = Radius.SM },
	SlotName = { Width = 0.55, Height = 0.25, YPos = 0.12 },
	SlotCount = { Width = 0.55, Height = 0.20, YPos = 0.40 },
	SlotDate = { Width = 0.55, Height = 0.18, YPos = 0.62 },
	ActionButton = { Width = 0.12, Height = 0.45 },
}

-- ============================================================================
-- SLOT CARD CREATION
-- ============================================================================
local function createSlotCard(parent, slotIndex)
	local slot = Instance.new("Frame")
	slot.Name = "Slot_" .. slotIndex
	slot.Size = UDim2.new(1, 0, CONFIG.SlotHeight, 0)
	slot.BackgroundColor3 = Colors.ElementBg
	slot.BackgroundTransparency = Colors.ElementBgTransparency
	slot.LayoutOrder = slotIndex
	slot.Parent = parent

	-- Icon (scale-based with aspect ratio)
	local iconFrame = Instance.new("Frame")
	iconFrame.Name = "Icon"
	iconFrame.Size = UDim2.new(CONFIG.SlotIcon.Width, 0, CONFIG.SlotIcon.Height, 0)
	iconFrame.Position = UDim2.new(0.02, 0, 0.5, 0)
	iconFrame.AnchorPoint = Vector2.new(0, 0.5)
	iconFrame.BackgroundColor3 = Colors.Panel
	iconFrame.Parent = slot

	Helpers.addCorner(iconFrame, CONFIG.SlotIcon.Radius)
	Helpers.addAspectRatio(iconFrame, 1)

	local iconText = Instance.new("TextLabel")
	iconText.Name = "IconText"
	iconText.Size = UDim2.new(1, 0, 1, 0)
	iconText.BackgroundTransparency = 1
	iconText.Text = tostring(slotIndex)
	iconText.TextColor3 = Colors.TextMuted
	iconText.Font = Enum.Font.GothamBold
	iconText.TextScaled = true
	iconText.Parent = iconFrame

	-- Name
	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "Name"
	nameLabel.Size = UDim2.new(CONFIG.SlotName.Width, 0, CONFIG.SlotName.Height, 0)
	nameLabel.Position = UDim2.new(0.20, 0, CONFIG.SlotName.YPos, 0)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Text = "Slot " .. slotIndex
	nameLabel.TextColor3 = Colors.TextPrimary
	nameLabel.TextScaled = true
	nameLabel.Font = Enum.Font.GothamBold
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	nameLabel.Parent = slot

	Helpers.addTextStroke(nameLabel, 1.5)

	-- Object count
	local countLabel = Instance.new("TextLabel")
	countLabel.Name = "ObjectCount"
	countLabel.Size = UDim2.new(CONFIG.SlotCount.Width, 0, CONFIG.SlotCount.Height, 0)
	countLabel.Position = UDim2.new(0.20, 0, CONFIG.SlotCount.YPos, 0)
	countLabel.BackgroundTransparency = 1
	countLabel.Text = "0 blocks"
	countLabel.TextColor3 = Colors.TextMuted
	countLabel.TextScaled = true
	countLabel.Font = Enum.Font.Gotham
	countLabel.TextXAlignment = Enum.TextXAlignment.Left
	countLabel.Parent = slot

	Helpers.addTextStroke(countLabel, 1)

	-- Date
	local dateLabel = Instance.new("TextLabel")
	dateLabel.Name = "Date"
	dateLabel.Size = UDim2.new(CONFIG.SlotDate.Width, 0, CONFIG.SlotDate.Height, 0)
	dateLabel.Position = UDim2.new(0.20, 0, CONFIG.SlotDate.YPos, 0)
	dateLabel.BackgroundTransparency = 1
	dateLabel.Text = ""
	dateLabel.TextColor3 = Colors.TextMuted
	dateLabel.TextScaled = true
	dateLabel.Font = Enum.Font.Gotham
	dateLabel.TextXAlignment = Enum.TextXAlignment.Left
	dateLabel.Parent = slot

	Helpers.addTextStroke(dateLabel, 1)

	-- Action button
	local actionBtn = Instance.new("TextButton")
	actionBtn.Name = "ActionBtn"
	actionBtn.Size = UDim2.new(CONFIG.ActionButton.Width, 0, CONFIG.ActionButton.Height, 0)
	actionBtn.Position = UDim2.new(0.96, 0, 0.5, 0)
	actionBtn.AnchorPoint = Vector2.new(1, 0.5)
	actionBtn.BackgroundColor3 = Colors.Panel
	actionBtn.Text = "..."
	actionBtn.TextColor3 = Colors.TextSecondary
	actionBtn.TextScaled = true
	actionBtn.Font = Enum.Font.GothamMedium
	actionBtn.Parent = slot

	Helpers.addCorner(actionBtn, CONFIG.SlotIcon.Radius)
	Helpers.addAspectRatio(actionBtn, 1)

	-- Click area
	local clickArea = Instance.new("TextButton")
	clickArea.Name = "ClickArea"
	clickArea.Size = UDim2.new(0.85, 0, 1, 0)
	clickArea.BackgroundTransparency = 1
	clickArea.Text = ""
	clickArea.Parent = slot

	return slot
end

-- ============================================================================
-- BUILD SAVE MENU
-- ============================================================================
local function buildSaveMenu()
	-- Get or create DoneScreens folder
	local doneScreens = StarterGui:FindFirstChild("DoneScreens")
	if not doneScreens then
		doneScreens = Instance.new("Folder")
		doneScreens.Name = "DoneScreens"
		doneScreens.Parent = StarterGui
	end

	-- Remove existing
	local existing = doneScreens:FindFirstChild("SaveMenu")
	if existing then
		existing:Destroy()
	end

	-- Root frame
	local saveMenu = Helpers.createMenuRoot(doneScreens, "SaveMenu", CONFIG.MenuPreset)

	-- Main background
	Helpers.createMainBG(saveMenu, 1.27)

	-- Header
	Helpers.createHeader(saveMenu, "Saved Builds", Gradients.Save, Assets.StarIcon, 10)

	-- Content
	local content = Helpers.createContent(saveMenu, UDim2.new(0.94, 0, 1.08, 0), UDim2.new(0.03, 0, 0.15, 0))

	-- Slot list
	local slotList = Instance.new("ScrollingFrame")
	slotList.Name = "SlotList"
	slotList.Size = UDim2.new(1, 0, 0.85, 0)
	slotList.Position = UDim2.new(0, 0, 0, 0)
	slotList.BackgroundColor3 = Colors.ElementBg
	slotList.BackgroundTransparency = Colors.ElementBgTransparency
	slotList.BorderSizePixel = 0
	slotList.ScrollBarThickness = 4
	slotList.ScrollBarImageColor3 = Color3.fromRGB(100, 100, 120)
	slotList.AutomaticCanvasSize = Enum.AutomaticSize.Y
	slotList.Parent = content

	Helpers.addListLayout(slotList, 0.02)
	Helpers.addScalePadding(slotList, 0.02)

	-- Slot cards
	for i = 1, CONFIG.MaxSlots do
		createSlotCard(slotList, i)
	end

	-- Save button
	local saveBtn = Instance.new("Frame")
	saveBtn.Name = "SaveBtn"
	saveBtn.Size = UDim2.new(0.48, 0, 0.12, 0)
	saveBtn.Position = UDim2.new(0.01, 0, 0.88, 0)
	saveBtn.BackgroundTransparency = 1
	saveBtn.Parent = content

	local saveBtnImage = Instance.new("ImageButton")
	saveBtnImage.Name = "Button"
	saveBtnImage.Size = UDim2.new(1, 0, 1, 0)
	saveBtnImage.BackgroundTransparency = 1
	saveBtnImage.Image = Assets.BigButton
	saveBtnImage.Parent = saveBtn

	local saveBtnText = Instance.new("TextLabel")
	saveBtnText.Name = "TxT"
	saveBtnText.Size = UDim2.new(0.8, 0, 0.6, 0)
	saveBtnText.Position = UDim2.new(0.5, 0, 0.5, 0)
	saveBtnText.AnchorPoint = Vector2.new(0.5, 0.5)
	saveBtnText.BackgroundTransparency = 1
	saveBtnText.Text = "Save Build"
	saveBtnText.TextColor3 = Colors.TextPrimary
	saveBtnText.Font = Enum.Font.GothamBold
	saveBtnText.TextScaled = true
	saveBtnText.Parent = saveBtnImage

	Helpers.addTextStroke(saveBtnText, 2)

	-- Clear button
	local clearBtn = Instance.new("Frame")
	clearBtn.Name = "ClearBtn"
	clearBtn.Size = UDim2.new(0.48, 0, 0.12, 0)
	clearBtn.Position = UDim2.new(0.51, 0, 0.88, 0)
	clearBtn.BackgroundTransparency = 1
	clearBtn.Parent = content

	local clearBtnImage = Instance.new("ImageButton")
	clearBtnImage.Name = "Button"
	clearBtnImage.Size = UDim2.new(1, 0, 1, 0)
	clearBtnImage.BackgroundTransparency = 1
	clearBtnImage.Image = Assets.NegButton
	clearBtnImage.Parent = clearBtn

	local clearBtnText = Instance.new("TextLabel")
	clearBtnText.Name = "TxT"
	clearBtnText.Size = UDim2.new(0.8, 0, 0.6, 0)
	clearBtnText.Position = UDim2.new(0.5, 0, 0.5, 0)
	clearBtnText.AnchorPoint = Vector2.new(0.5, 0.5)
	clearBtnText.BackgroundTransparency = 1
	clearBtnText.Text = "Clear Plot"
	clearBtnText.TextColor3 = Colors.TextPrimary
	clearBtnText.Font = Enum.Font.GothamBold
	clearBtnText.TextScaled = true
	clearBtnText.Parent = clearBtnImage

	Helpers.addTextStroke(clearBtnText, 2)

	ChangeHistoryService:SetWaypoint("Built SaveMenu")

	print("[SaveMenuBuilder] Created responsive SaveMenu in StarterGui/DoneScreens")
	return saveMenu
end

-- ============================================================================
-- PLUGIN SETUP
-- ============================================================================
local toolbar = plugin:CreateToolbar("Menu Builders")
local buildButton = toolbar:CreateButton(
	"Build SaveMenu",
	"Create responsive SaveMenu in DoneScreens",
	"rbxassetid://6031280882"
)

buildButton.Click:Connect(function()
	buildSaveMenu()
end)

print("[SaveMenuBuilder] Plugin loaded - Click 'Build SaveMenu' to generate")
