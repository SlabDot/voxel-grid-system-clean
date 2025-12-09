--[[
	ManageMenuBuilder Plugin

	Creates a responsive ManageMenu UI in StarterGui/DoneScreens folder.
	Features:
	- Scale-based sizing for responsive layout
	- UIAspectRatioConstraint for proper proportions
	- Player row template with avatar, name, and permission toggles
	- Grid system compatible structure

	Usage:
	1. Open in Roblox Studio
	2. Click "Build ManageMenu" in the plugin toolbar
	3. Menu appears in StarterGui/DoneScreens/ManageMenu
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
	SlotBg = Color3.fromRGB(35, 35, 45),
	Success = Color3.fromRGB(34, 197, 94), Danger = Color3.fromRGB(239, 68, 68), Warning = Color3.fromRGB(251, 191, 36),
	TextPrimary = Color3.fromRGB(255, 255, 255), TextMuted = Color3.fromRGB(120, 120, 135),
	StrokeBlack = Color3.fromRGB(0, 0, 0),
}
Helpers.HeaderGradients = { Manage = { Color1 = Color3.fromRGB(120, 100, 200), Color2 = Color3.fromRGB(80, 60, 140) } }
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
local Gradients = Helpers.HeaderGradients

-- ============================================================================
-- CONFIGURATION
-- ============================================================================
local CONFIG = {
	-- UI Dimensions (using medium preset, adjusted)
	MenuPreset = { width = 0.38, height = 0.58, aspect = 1.15 },

	-- Player Row Settings
	PlayerRowHeight = 0.18,

	-- Player Row Layout
	Avatar = { Width = 0.12, Height = 0.75, Radius = 25 },
	DisplayName = { Width = 0.35, Height = 0.35, YPos = 0.15 },
	Username = { Width = 0.35, Height = 0.28, YPos = 0.55 },
	Toggle = { Width = 0.10, Height = 0.45, Radius = Radius.LG },
	TogglePositions = { 0.54, 0.70, 0.86 },
}

-- Toggle Colors
local TOGGLE_COLORS = {
	Hide = Colors.Danger,
	Restrict = Colors.Warning,
	Build = Colors.Success,
	Off = Colors.SlotBg,
}

-- ============================================================================
-- CREATE PLAYER ROW TEMPLATE
-- ============================================================================
local function createPlayerRowTemplate(parent)
	local row = Instance.new("Frame")
	row.Name = "Player_Template"
	row.Size = UDim2.new(1, 0, CONFIG.PlayerRowHeight, 0)
	row.BackgroundColor3 = Colors.ElementBg
	row.BackgroundTransparency = Colors.ElementBgTransparency
	row.Visible = false
	row.Parent = parent

	Helpers.addCorner(row, Radius.MD)

	-- Avatar frame
	local avatarFrame = Instance.new("Frame")
	avatarFrame.Name = "Avatar"
	avatarFrame.Size = UDim2.new(CONFIG.Avatar.Width, 0, CONFIG.Avatar.Height, 0)
	avatarFrame.Position = UDim2.new(0.02, 0, 0.5, 0)
	avatarFrame.AnchorPoint = Vector2.new(0, 0.5)
	avatarFrame.BackgroundColor3 = Colors.Panel
	avatarFrame.Parent = row

	Helpers.addCorner(avatarFrame, CONFIG.Avatar.Radius)
	Helpers.addAspectRatio(avatarFrame, 1)

	local avatarImage = Instance.new("ImageLabel")
	avatarImage.Name = "Image"
	avatarImage.Size = UDim2.new(1, 0, 1, 0)
	avatarImage.BackgroundTransparency = 1
	avatarImage.Image = ""
	avatarImage.Parent = avatarFrame

	Helpers.addCorner(avatarImage, CONFIG.Avatar.Radius)

	-- Display name
	local displayName = Instance.new("TextLabel")
	displayName.Name = "DisplayName"
	displayName.Size = UDim2.new(CONFIG.DisplayName.Width, 0, CONFIG.DisplayName.Height, 0)
	displayName.Position = UDim2.new(0.16, 0, CONFIG.DisplayName.YPos, 0)
	displayName.BackgroundTransparency = 1
	displayName.Text = "Player Name"
	displayName.TextColor3 = Colors.TextPrimary
	displayName.TextScaled = true
	displayName.Font = Enum.Font.GothamBold
	displayName.TextXAlignment = Enum.TextXAlignment.Left
	displayName.Parent = row

	Helpers.addTextStroke(displayName, 1.5)

	-- Username
	local username = Instance.new("TextLabel")
	username.Name = "Username"
	username.Size = UDim2.new(CONFIG.Username.Width, 0, CONFIG.Username.Height, 0)
	username.Position = UDim2.new(0.16, 0, CONFIG.Username.YPos, 0)
	username.BackgroundTransparency = 1
	username.Text = "@username"
	username.TextColor3 = Colors.TextMuted
	username.TextScaled = true
	username.Font = Enum.Font.Gotham
	username.TextXAlignment = Enum.TextXAlignment.Left
	username.Parent = row

	Helpers.addTextStroke(username, 1)

	-- Toggle container
	local toggleContainer = Instance.new("Frame")
	toggleContainer.Name = "Toggles"
	toggleContainer.Size = UDim2.new(1, 0, 1, 0)
	toggleContainer.Position = UDim2.new(0, 0, 0, 0)
	toggleContainer.BackgroundTransparency = 1
	toggleContainer.Parent = row

	-- Create toggles
	local toggleTypes = { "hide", "restrict", "build" }
	for i, toggleName in ipairs(toggleTypes) do
		local toggle = Instance.new("Frame")
		toggle.Name = toggleName .. "Toggle"
		toggle.Size = UDim2.new(CONFIG.Toggle.Width, 0, CONFIG.Toggle.Height, 0)
		toggle.Position = UDim2.new(CONFIG.TogglePositions[i], 0, 0.5, 0)
		toggle.AnchorPoint = Vector2.new(0.5, 0.5)
		toggle.BackgroundColor3 = TOGGLE_COLORS.Off
		toggle.Parent = toggleContainer

		Helpers.addCorner(toggle, CONFIG.Toggle.Radius)
		Helpers.addAspectRatio(toggle, 2)

		local knob = Instance.new("Frame")
		knob.Name = "Knob"
		knob.Size = UDim2.new(0.45, 0, 0.80, 0)
		knob.Position = UDim2.new(0.05, 0, 0.5, 0)
		knob.AnchorPoint = Vector2.new(0, 0.5)
		knob.BackgroundColor3 = Color3.new(1, 1, 1)
		knob.Parent = toggle

		Helpers.addCorner(knob, Radius.MD)

		local clickArea = Instance.new("TextButton")
		clickArea.Name = "ClickArea"
		clickArea.Size = UDim2.new(1, 0, 1, 0)
		clickArea.BackgroundTransparency = 1
		clickArea.Text = ""
		clickArea.Parent = toggle
	end

	return row
end

-- ============================================================================
-- BUILD MANAGE MENU
-- ============================================================================
local function buildManageMenu()
	-- Get or create DoneScreens folder
	local doneScreens = StarterGui:FindFirstChild("DoneScreens")
	if not doneScreens then
		doneScreens = Instance.new("Folder")
		doneScreens.Name = "DoneScreens"
		doneScreens.Parent = StarterGui
	end

	-- Remove existing
	local existing = doneScreens:FindFirstChild("ManageMenu")
	if existing then
		existing:Destroy()
	end

	-- Root frame
	local manageMenu = Helpers.createMenuRoot(doneScreens, "ManageMenu", CONFIG.MenuPreset)

	-- Main background
	Helpers.createMainBG(manageMenu, 1.20)

	-- Header
	Helpers.createHeader(manageMenu, "Manage Players", Gradients.Manage, "rbxassetid://73575856034117", 9)

	-- Content
	local content = Helpers.createContent(manageMenu, UDim2.new(0.94, 0, 1.05, 0), UDim2.new(0.03, 0, 0.14, 0))

	-- Labels row
	local labelsRow = Instance.new("Frame")
	labelsRow.Name = "LabelsRow"
	labelsRow.Size = UDim2.new(1, 0, 0.05, 0)
	labelsRow.Position = UDim2.new(0, 0, 0.01, 0)
	labelsRow.BackgroundTransparency = 1
	labelsRow.Parent = content

	local toggleLabels = { "Hide", "Restrict", "Build" }
	local toggleColors = { TOGGLE_COLORS.Hide, TOGGLE_COLORS.Restrict, TOGGLE_COLORS.Build }

	for i, labelText in ipairs(toggleLabels) do
		local label = Instance.new("TextLabel")
		label.Name = labelText .. "Label"
		label.Size = UDim2.new(0.13, 0, 1, 0)
		label.Position = UDim2.new(CONFIG.TogglePositions[i], 0, 0, 0)
		label.AnchorPoint = Vector2.new(0.5, 0)
		label.BackgroundTransparency = 1
		label.Text = labelText
		label.TextColor3 = Colors.TextPrimary
		label.TextSize = 11
		label.Font = Enum.Font.GothamBold
		label.TextXAlignment = Enum.TextXAlignment.Center
		label.Parent = labelsRow

		local stroke = Helpers.addTextStroke(label, 2)
		stroke.Color = toggleColors[i]
	end

	-- Player list
	local playerList = Instance.new("ScrollingFrame")
	playerList.Name = "PlayerList"
	playerList.Size = UDim2.new(1, 0, 0.92, 0)
	playerList.Position = UDim2.new(0, 0, 0.08, 0)
	playerList.BackgroundColor3 = Colors.ElementBg
	playerList.BackgroundTransparency = Colors.ElementBgTransparency
	playerList.BorderSizePixel = 0
	playerList.ScrollBarThickness = 4
	playerList.ScrollBarImageColor3 = Color3.fromRGB(100, 100, 120)
	playerList.AutomaticCanvasSize = Enum.AutomaticSize.Y
	playerList.Parent = content

	Helpers.addCorner(playerList, Radius.MD)
	Helpers.addListLayout(playerList, 0.015)
	Helpers.addScalePadding(playerList, 0.015)

	-- Player row template
	createPlayerRowTemplate(playerList)

	-- Empty message
	local emptyMessage = Instance.new("TextLabel")
	emptyMessage.Name = "EmptyMessage"
	emptyMessage.Size = UDim2.new(1, 0, 0.15, 0)
	emptyMessage.BackgroundTransparency = 1
	emptyMessage.Text = "No other players in game"
	emptyMessage.TextColor3 = Colors.TextMuted
	emptyMessage.TextScaled = true
	emptyMessage.Font = Enum.Font.Gotham
	emptyMessage.Visible = false
	emptyMessage.Parent = playerList

	ChangeHistoryService:SetWaypoint("Built ManageMenu")

	print("[ManageMenuBuilder] Created responsive ManageMenu in StarterGui/DoneScreens")
	return manageMenu
end

-- ============================================================================
-- PLUGIN SETUP
-- ============================================================================
local toolbar = plugin:CreateToolbar("Menu Builders")
local buildButton = toolbar:CreateButton(
	"Build ManageMenu",
	"Create responsive ManageMenu in DoneScreens",
	"rbxassetid://6031280882"
)

buildButton.Click:Connect(function()
	buildManageMenu()
end)

print("[ManageMenuBuilder] Plugin loaded - Click 'Build ManageMenu' to generate")
