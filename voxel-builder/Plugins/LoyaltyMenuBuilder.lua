--[[
	LoyaltyMenuBuilder Plugin

	Creates a responsive LoyaltyMenu UI in StarterGui/DoneScreens folder.
	Features:
	- Scale-based sizing for responsive layout
	- Featured reward area
	- Social action buttons (Like, Join Group)
	- Configurable rewards and actions

	Usage:
	1. Open in Roblox Studio
	2. Click "Build LoyaltyMenu" in the plugin toolbar
	3. Menu appears in StarterGui/DoneScreens/LoyaltyMenu
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local StarterGui = game:GetService("StarterGui")

-- ============================================================================
-- EMBEDDED PLUGIN HELPERS (inlined for standalone plugin)
-- ============================================================================
local Helpers = {}

-- Menu Presets
Helpers.MenuPresets = {
	fullscreen = { width = 0.70, height = 0.80, aspect = 1.0 },
	large = { width = 0.50, height = 0.55, aspect = 1.1 },
	medium = { width = 0.35, height = 0.45, aspect = 1.05 },
	small = { width = 0.25, height = 0.30, aspect = 1.0 },
	bottomSheet = { width = 0.40, height = 0.40, aspect = 1.2 },
	sidePanel = { width = 0.25, height = 0.70, aspect = 0.5 },
}

-- Spacing
Helpers.Spacing = { XS = 4, SM = 8, MD = 12, LG = 16, XL = 24, XXL = 32 }

-- Border Radius
Helpers.Radius = { None = 0, SM = 4, MD = 8, LG = 12, XL = 16, XXL = 24, Full = 9999 }

-- Typography
Helpers.Typography = {
	FontFamily = {
		Default = Enum.Font.Gotham,
		Medium = Enum.Font.GothamMedium,
		Bold = Enum.Font.GothamBold,
		Black = Enum.Font.GothamBlack,
	},
}

-- Colors
Helpers.Colors = {
	Background = Color3.fromRGB(20, 20, 25),
	Panel = Color3.fromRGB(35, 35, 45),
	MainBg = Color3.fromRGB(0, 0, 0),
	MainBgTransparency = 0.65,
	ElementBg = Color3.fromRGB(0, 0, 0),
	ElementBgTransparency = 0.5,
	SlotBg = Color3.fromRGB(35, 35, 45),
	Primary = Color3.fromRGB(99, 102, 241),
	Success = Color3.fromRGB(34, 197, 94),
	Danger = Color3.fromRGB(239, 68, 68),
	TextPrimary = Color3.fromRGB(255, 255, 255),
	TextSecondary = Color3.fromRGB(180, 180, 190),
	TextMuted = Color3.fromRGB(120, 120, 135),
	StrokeBlack = Color3.fromRGB(0, 0, 0),
}

-- Header Gradients
Helpers.HeaderGradients = {
	Loyalty = { Color1 = Color3.fromRGB(220, 50, 100), Color2 = Color3.fromRGB(160, 30, 70) },
}

-- Assets
Helpers.Assets = {
	CloseButton = "rbxassetid://92829368191485",
	StarIcon = "rbxassetid://107365270394884",
}

-- Stroke Thicknesses
Helpers.Stroke = { Thin = 1, Default = 2, Medium = 3, Thick = 5, HeaderText = 2.5, TitleText = 3.5 }

-- Helper Functions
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
		gradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, color1),
			ColorSequenceKeypoint.new(1, color2),
		})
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
	mainBG.Position = UDim2.new(0, 0, 0, 0)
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
	header.Position = UDim2.new(0, 0, 0, 0)
	header.BackgroundTransparency = 1
	header.Parent = parent
	Helpers.addAspectRatio(header, aspectRatio or 10)

	local headerBG = Instance.new("Frame")
	headerBG.Name = "HeaderBG"
	headerBG.Size = UDim2.new(1, 0, 1, 0)
	headerBG.BackgroundColor3 = Color3.new(1, 1, 1)
	headerBG.Parent = header
	if gradientColors then
		Helpers.addGradient(headerBG, gradientColors.Color1, gradientColors.Color2)
	end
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
	titleTxt.Position = UDim2.new(0, 0, 0, 0)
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

-- Aliases for compatibility
local Colors = Helpers.Colors
local Radius = Helpers.Radius
local Assets = Helpers.Assets
local Gradients = Helpers.HeaderGradients

-- ============================================================================
-- CONFIGURATION - CUSTOMIZE YOUR LOYALTY REWARDS HERE
-- ============================================================================
local CONFIG = {
	MENU_TITLE = "Loyalty Rewards",
	MenuPreset = { width = 0.35, height = 0.55, aspect = 1.1 },

	-- Featured reward
	FEATURED_REWARD = {
		name = "OP Reward",
		description = "Complete tasks below to claim!",
		image = "",  -- "rbxassetid://xxx" for custom image
	},

	-- Social actions - customize rewards and button text
	ACTIONS = {
		{
			name = "LikeAction",
			title = "Like the Game",
			reward = "+50 Coins reward",
			buttonText = "Like",
			actionType = "like",
			order = 1,
		},
		{
			name = "GroupAction",
			title = "Join the Group",
			reward = "+100 Coins reward",
			buttonText = "Join",
			actionType = "group",
			groupId = 0,  -- Your Roblox group ID
			order = 2,
		},
	},
}

-- Menu-specific colors
local AccentColor = Color3.fromRGB(255, 100, 150)

-- ============================================================================
-- HELPER: CREATE ACTION ROW
-- ============================================================================
local function createActionRow(parent, data)
	local row = Instance.new("Frame")
	row.Name = data.name
	row.Size = UDim2.new(1, 0, 0.22, 0)
	row.BackgroundColor3 = Colors.ElementBg
	row.BackgroundTransparency = Colors.ElementBgTransparency
	row.LayoutOrder = data.order or 1
	row.Parent = parent

	Helpers.addCorner(row, Radius.MD)

	-- Title
	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Size = UDim2.new(0.55, 0, 0.35, 0)
	title.Position = UDim2.new(0.04, 0, 0.15, 0)
	title.BackgroundTransparency = 1
	title.Text = data.title
	title.TextColor3 = Colors.TextPrimary
	title.TextScaled = true
	title.Font = Enum.Font.GothamBold
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = row

	Helpers.addTextStroke(title, 1.5)

	-- Reward description
	local reward = Instance.new("TextLabel")
	reward.Name = "Reward"
	reward.Size = UDim2.new(0.55, 0, 0.28, 0)
	reward.Position = UDim2.new(0.04, 0, 0.55, 0)
	reward.BackgroundTransparency = 1
	reward.Text = data.reward
	reward.TextColor3 = AccentColor
	reward.TextScaled = true
	reward.Font = Enum.Font.Gotham
	reward.TextXAlignment = Enum.TextXAlignment.Left
	reward.Parent = row

	Helpers.addTextStroke(reward, 1)

	-- Action button
	local actionBtn = Instance.new("TextButton")
	actionBtn.Name = "ActionBtn"
	actionBtn.Size = UDim2.new(0.25, 0, 0.50, 0)
	actionBtn.Position = UDim2.new(0.95, 0, 0.5, 0)
	actionBtn.AnchorPoint = Vector2.new(1, 0.5)
	actionBtn.BackgroundColor3 = Colors.Success
	actionBtn.Text = data.buttonText
	actionBtn.TextColor3 = Colors.TextPrimary
	actionBtn.TextScaled = true
	actionBtn.Font = Enum.Font.GothamBold
	actionBtn.Parent = row

	-- Store action attributes for runtime
	if data.actionType then
		actionBtn:SetAttribute("ActionType", data.actionType)
	end
	if data.groupId and data.groupId > 0 then
		actionBtn:SetAttribute("GroupId", data.groupId)
	end

	Helpers.addCorner(actionBtn, Radius.SM)
	Helpers.addTextStroke(actionBtn, 1.5)

	return row
end

-- ============================================================================
-- BUILD LOYALTY MENU
-- ============================================================================
local function buildLoyaltyMenu()
	-- Get or create DoneScreens folder
	local doneScreens = StarterGui:FindFirstChild("DoneScreens")
	if not doneScreens then
		doneScreens = Instance.new("Folder")
		doneScreens.Name = "DoneScreens"
		doneScreens.Parent = StarterGui
	end

	-- Remove existing
	local existing = doneScreens:FindFirstChild("LoyaltyMenu")
	if existing then
		existing:Destroy()
	end

	-- Root frame
	local loyaltyMenu = Helpers.createMenuRoot(doneScreens, "LoyaltyMenu", CONFIG.MenuPreset)

	-- Main background
	Helpers.createMainBG(loyaltyMenu, 1.20)

	-- Header
	Helpers.createHeader(loyaltyMenu, CONFIG.MENU_TITLE, Gradients.Loyalty, Assets.StarIcon, 9)

	-- Content
	local content = Helpers.createContent(loyaltyMenu, UDim2.new(0.94, 0, 1.05, 0), UDim2.new(0.03, 0, 0.14, 0))

	-- Featured reward area
	local rewardArea = Instance.new("Frame")
	rewardArea.Name = "RewardArea"
	rewardArea.Size = UDim2.new(1, 0, 0.40, 0)
	rewardArea.Position = UDim2.new(0, 0, 0, 0)
	rewardArea.BackgroundColor3 = Colors.ElementBg
	rewardArea.BackgroundTransparency = Colors.ElementBgTransparency
	rewardArea.Parent = content

	Helpers.addCorner(rewardArea, Radius.LG)
	Helpers.addStroke(rewardArea, AccentColor, 2)

	-- Reward image placeholder
	local rewardImage = Instance.new("Frame")
	rewardImage.Name = "RewardImage"
	rewardImage.Size = UDim2.new(0.28, 0, 0.70, 0)
	rewardImage.Position = UDim2.new(0.05, 0, 0.5, 0)
	rewardImage.AnchorPoint = Vector2.new(0, 0.5)
	rewardImage.BackgroundColor3 = Colors.Panel
	rewardImage.Parent = rewardArea

	Helpers.addCorner(rewardImage, Radius.MD)
	Helpers.addAspectRatio(rewardImage, 1)

	-- Reward image or placeholder
	if CONFIG.FEATURED_REWARD.image and CONFIG.FEATURED_REWARD.image ~= "" then
		local rewardImageLabel = Instance.new("ImageLabel")
		rewardImageLabel.Name = "RewardImage"
		rewardImageLabel.Size = UDim2.new(1, 0, 1, 0)
		rewardImageLabel.BackgroundTransparency = 1
		rewardImageLabel.Image = CONFIG.FEATURED_REWARD.image
		rewardImageLabel.ScaleType = Enum.ScaleType.Fit
		rewardImageLabel.Parent = rewardImage
	else
		local rewardIcon = Instance.new("TextLabel")
		rewardIcon.Name = "Icon"
		rewardIcon.Size = UDim2.new(1, 0, 1, 0)
		rewardIcon.BackgroundTransparency = 1
		rewardIcon.Text = "?"
		rewardIcon.TextColor3 = AccentColor
		rewardIcon.TextScaled = true
		rewardIcon.Font = Enum.Font.GothamBold
		rewardIcon.Parent = rewardImage
	end

	-- Reward info
	local rewardTitle = Instance.new("TextLabel")
	rewardTitle.Name = "RewardTitle"
	rewardTitle.Size = UDim2.new(0.55, 0, 0.22, 0)
	rewardTitle.Position = UDim2.new(0.38, 0, 0.12, 0)
	rewardTitle.BackgroundTransparency = 1
	rewardTitle.Text = CONFIG.FEATURED_REWARD.name
	rewardTitle.TextColor3 = Colors.TextPrimary
	rewardTitle.TextScaled = true
	rewardTitle.Font = Enum.Font.GothamBold
	rewardTitle.TextXAlignment = Enum.TextXAlignment.Left
	rewardTitle.Parent = rewardArea

	Helpers.addTextStroke(rewardTitle, 2)

	local rewardDesc = Instance.new("TextLabel")
	rewardDesc.Name = "RewardDesc"
	rewardDesc.Size = UDim2.new(0.55, 0, 0.18, 0)
	rewardDesc.Position = UDim2.new(0.38, 0, 0.38, 0)
	rewardDesc.BackgroundTransparency = 1
	rewardDesc.Text = CONFIG.FEATURED_REWARD.description
	rewardDesc.TextColor3 = Colors.TextMuted
	rewardDesc.TextScaled = true
	rewardDesc.Font = Enum.Font.Gotham
	rewardDesc.TextXAlignment = Enum.TextXAlignment.Left
	rewardDesc.Parent = rewardArea

	Helpers.addTextStroke(rewardDesc, 1)

	-- Claim button
	local claimBtn = Instance.new("TextButton")
	claimBtn.Name = "ClaimBtn"
	claimBtn.Size = UDim2.new(0.35, 0, 0.25, 0)
	claimBtn.Position = UDim2.new(0.38, 0, 0.90, 0)
	claimBtn.AnchorPoint = Vector2.new(0, 1)
	claimBtn.BackgroundColor3 = Colors.Success
	claimBtn.Text = "Claim Reward"
	claimBtn.TextColor3 = Colors.TextPrimary
	claimBtn.TextScaled = true
	claimBtn.Font = Enum.Font.GothamBold
	claimBtn.Parent = rewardArea

	Helpers.addCorner(claimBtn, Radius.MD)
	Helpers.addTextStroke(claimBtn, 1.5)

	-- Actions area
	local actionsArea = Instance.new("Frame")
	actionsArea.Name = "ActionsArea"
	actionsArea.Size = UDim2.new(1, 0, 0.55, 0)
	actionsArea.Position = UDim2.new(0, 0, 0.43, 0)
	actionsArea.BackgroundTransparency = 1
	actionsArea.Parent = content

	Helpers.addListLayout(actionsArea, 0.03)

	-- Create actions from config
	for _, actionData in ipairs(CONFIG.ACTIONS) do
		createActionRow(actionsArea, actionData)
	end

	ChangeHistoryService:SetWaypoint("Built LoyaltyMenu")

	print("[LoyaltyMenuBuilder] Created responsive LoyaltyMenu in StarterGui/DoneScreens")
	return loyaltyMenu
end

-- ============================================================================
-- PLUGIN SETUP
-- ============================================================================
local toolbar = plugin:CreateToolbar("Menu Builders")
local buildButton = toolbar:CreateButton(
	"Build LoyaltyMenu",
	"Create responsive LoyaltyMenu in DoneScreens",
	"rbxassetid://6031280882"
)

buildButton.Click:Connect(function()
	buildLoyaltyMenu()
end)

print("[LoyaltyMenuBuilder] Plugin loaded - Click 'Build LoyaltyMenu' to generate")
