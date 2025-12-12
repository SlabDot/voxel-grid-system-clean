--[[
	PlaytimeRewardsHUDBuilder Plugin

	Creates the Playtime Rewards HUD button and popup menu in StarterGui/DoneScreens folder.

	TOPBAR POSITIONING: Button is placed in the Roblox topbar row, next to the
	Daily Rewards button. Uses a separate ScreenGui with ScreenInsets.None.

	Features:
	- Compact topbar-style button (44x32) matching Roblox UI aesthetic
	- 4x3 grid of playtime reward slots (12 total)
	- Timer display and lock overlay
	- Scale-based sizing for responsive layout

	Usage:
	1. Open in Roblox Studio
	2. Click "Build PlaytimeRewardsHUD" in the plugin toolbar
	3. UI appears in StarterGui/DoneScreens/PlaytimeRewardsHUD
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local StarterGui = game:GetService("StarterGui")

-- ============================================================================
-- EMBEDDED PLUGIN HELPERS
-- ============================================================================
local Helpers = {}
Helpers.Radius = { None = 0, SM = 4, MD = 8, LG = 12, XL = 16, Full = 9999 }
Helpers.Stroke = { Thin = 1, Default = 2, Medium = 3, Thick = 5, HeaderText = 2.5, TitleText = 3.5 }
Helpers.Colors = {
	Panel = Color3.fromRGB(35, 35, 45), MainBg = Color3.fromRGB(0, 0, 0), MainBgTransparency = 0.65,
	ElementBg = Color3.fromRGB(0, 0, 0), ElementBgTransparency = 0.5,
	TextPrimary = Color3.fromRGB(255, 255, 255), TextSecondary = Color3.fromRGB(180, 180, 190),
	TextMuted = Color3.fromRGB(120, 120, 135), StrokeBlack = Color3.fromRGB(0, 0, 0),
	TopbarBg = Color3.fromRGB(25, 25, 25),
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

function Helpers.addGridLayout(parent, cellSize, cellPadding)
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = cellSize or UDim2.new(0, 105, 0, 95)
	layout.CellPadding = cellPadding or UDim2.new(0, 10, 0, 10)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Top
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = parent
	return layout
end

local Colors = Helpers.Colors
local Radius = Helpers.Radius
local Stroke = Helpers.Stroke

-- ============================================================================
-- CONFIGURATION
-- ============================================================================
local CONFIG = {
	-- Topbar button (compact, next to Daily Rewards)
	TOPBAR_BTN_WIDTH = 52,
	TOPBAR_BTN_HEIGHT = 32,
	TOPBAR_OFFSET_X = 250, -- Right of Daily Rewards button (200 + 44 + 6)
	TOPBAR_OFFSET_Y = 6,

	-- Menu popup (2x bigger for better visibility)
	MENU_WIDTH = 620,
	MENU_HEIGHT = 480,

	-- Colors
	HEADER_COLOR1 = Color3.fromRGB(80, 160, 220),
	HEADER_COLOR2 = Color3.fromRGB(50, 110, 170),
	SLOT_BG = Color3.fromRGB(45, 50, 60),
	SLOT_BG_UNLOCKED = Color3.fromRGB(50, 80, 100),
	SLOT_BG_CLAIMED = Color3.fromRGB(40, 45, 50),
	CLAIM_BTN = Color3.fromRGB(80, 180, 80),

	-- Reward thresholds labels
	REWARD_TIMES = {
		"5m", "10m", "15m", "20m",
		"30m", "45m", "1h", "1.5h",
		"2h", "3h", "4h", "5h",
	},
}

-- ============================================================================
-- CREATE TOPBAR BUTTON (compact)
-- ============================================================================
local function createTopbarButton(parent)
	local button = Instance.new("TextButton")
	button.Name = "PlaytimeRewardsButton"
	button.Size = UDim2.new(0, CONFIG.TOPBAR_BTN_WIDTH, 0, CONFIG.TOPBAR_BTN_HEIGHT)
	button.Position = UDim2.new(0, CONFIG.TOPBAR_OFFSET_X, 0, CONFIG.TOPBAR_OFFSET_Y)
	button.BackgroundColor3 = Colors.TopbarBg
	button.Text = ""
	button.AutoButtonColor = false
	button.Parent = parent

	Helpers.addCorner(button, 8)

	-- Clock/time icon
	local icon = Instance.new("TextLabel")
	icon.Name = "Icon"
	icon.Size = UDim2.new(0, 18, 0, 18)
	icon.Position = UDim2.new(0, 4, 0.5, 0)
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.BackgroundTransparency = 1
	icon.Text = "⏱️"
	icon.TextScaled = true
	icon.Parent = button

	-- Timer display
	local timerLabel = Instance.new("TextLabel")
	timerLabel.Name = "TimerLabel"
	timerLabel.Size = UDim2.new(0, 28, 0, 16)
	timerLabel.Position = UDim2.new(1, -4, 0.5, 0)
	timerLabel.AnchorPoint = Vector2.new(1, 0.5)
	timerLabel.BackgroundTransparency = 1
	timerLabel.Text = "0:00"
	timerLabel.TextColor3 = Color3.fromRGB(150, 200, 255)
	timerLabel.TextScaled = true
	timerLabel.Font = Enum.Font.GothamBold
	timerLabel.Parent = button

	local timerConstraint = Instance.new("UITextSizeConstraint")
	timerConstraint.MaxTextSize = 11
	timerConstraint.Parent = timerLabel

	-- Notification dot
	local notifDot = Instance.new("Frame")
	notifDot.Name = "NotifDot"
	notifDot.Size = UDim2.new(0, 10, 0, 10)
	notifDot.Position = UDim2.new(1, -2, 0, -2)
	notifDot.AnchorPoint = Vector2.new(0.5, 0.5)
	notifDot.BackgroundColor3 = Color3.fromRGB(255, 70, 70)
	notifDot.Visible = false
	notifDot.Parent = button
	Helpers.addCorner(notifDot, 5)

	return button
end

-- ============================================================================
-- CREATE REWARD SLOT
-- ============================================================================
local function createRewardSlot(parent, index)
	local requiredTimeLabel = CONFIG.REWARD_TIMES[index] or (index * 5 .. "m")

	local slot = Instance.new("Frame")
	slot.Name = "Reward" .. index
	slot.BackgroundColor3 = CONFIG.SLOT_BG
	slot.LayoutOrder = index
	slot.Parent = parent

	Helpers.addCorner(slot, 8)
	Helpers.addStroke(slot, Colors.TextMuted, 1)

	-- Timer label at top
	local timerLabel = Instance.new("TextLabel")
	timerLabel.Name = "TimerLabel"
	timerLabel.Size = UDim2.new(1, 0, 0.18, 0)
	timerLabel.Position = UDim2.new(0, 0, 0, 2)
	timerLabel.BackgroundTransparency = 1
	timerLabel.Text = requiredTimeLabel
	timerLabel.TextColor3 = Color3.fromRGB(180, 200, 220)
	timerLabel.TextScaled = true
	timerLabel.Font = Enum.Font.GothamBold
	timerLabel.Parent = slot

	local timerConstraint = Instance.new("UITextSizeConstraint")
	timerConstraint.MaxTextSize = 12
	timerConstraint.Parent = timerLabel

	-- Preview area
	local previewArea = Instance.new("Frame")
	previewArea.Name = "PreviewArea"
	previewArea.Size = UDim2.new(0.70, 0, 0.38, 0)
	previewArea.Position = UDim2.new(0.5, 0, 0.22, 0)
	previewArea.AnchorPoint = Vector2.new(0.5, 0)
	previewArea.BackgroundColor3 = Color3.fromRGB(25, 30, 40)
	previewArea.BackgroundTransparency = 0.3
	previewArea.Parent = slot
	Helpers.addCorner(previewArea, 6)

	-- Reward icon
	local rewardIcon = Instance.new("TextLabel")
	rewardIcon.Name = "RewardIcon"
	rewardIcon.Size = UDim2.new(0.8, 0, 0.8, 0)
	rewardIcon.Position = UDim2.new(0.5, 0, 0.5, 0)
	rewardIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	rewardIcon.BackgroundTransparency = 1
	rewardIcon.Text = "💰"
	rewardIcon.TextScaled = true
	rewardIcon.Parent = previewArea

	-- Claim button
	local claimBtn = Instance.new("TextButton")
	claimBtn.Name = "ClaimButton"
	claimBtn.Size = UDim2.new(0.85, 0, 0.17, 0)
	claimBtn.Position = UDim2.new(0.5, 0, 0.64, 0)
	claimBtn.AnchorPoint = Vector2.new(0.5, 0)
	claimBtn.BackgroundColor3 = CONFIG.CLAIM_BTN
	claimBtn.Text = "Claim!"
	claimBtn.TextColor3 = Color3.new(1, 1, 1)
	claimBtn.TextScaled = true
	claimBtn.Font = Enum.Font.GothamBold
	claimBtn.AutoButtonColor = false
	claimBtn.Visible = false -- Hidden until unlocked
	claimBtn.Parent = slot

	Helpers.addCorner(claimBtn, 4)
	Helpers.addStroke(claimBtn, Colors.StrokeBlack, 1)

	local btnConstraint = Instance.new("UITextSizeConstraint")
	btnConstraint.MaxTextSize = 11
	btnConstraint.Parent = claimBtn

	-- Reward name
	local rewardName = Instance.new("TextLabel")
	rewardName.Name = "RewardName"
	rewardName.Size = UDim2.new(1, 0, 0.15, 0)
	rewardName.Position = UDim2.new(0, 0, 0.84, 0)
	rewardName.BackgroundTransparency = 1
	rewardName.Text = (index * 25) .. " Coins"
	rewardName.TextColor3 = Color3.fromRGB(180, 180, 180)
	rewardName.TextScaled = true
	rewardName.Font = Enum.Font.GothamMedium
	rewardName.Parent = slot

	local nameConstraint = Instance.new("UITextSizeConstraint")
	nameConstraint.MaxTextSize = 10
	nameConstraint.Parent = rewardName

	-- Checkmark (hidden)
	local checkmark = Instance.new("TextLabel")
	checkmark.Name = "Checkmark"
	checkmark.Size = UDim2.new(0.45, 0, 0.28, 0)
	checkmark.Position = UDim2.new(0.5, 0, 0.42, 0)
	checkmark.AnchorPoint = Vector2.new(0.5, 0.5)
	checkmark.BackgroundTransparency = 1
	checkmark.Text = "✓"
	checkmark.TextColor3 = Color3.fromRGB(100, 255, 100)
	checkmark.TextScaled = true
	checkmark.Font = Enum.Font.GothamBold
	checkmark.Visible = false
	checkmark.Parent = slot

	-- Locked overlay
	local lockedOverlay = Instance.new("Frame")
	lockedOverlay.Name = "LockedOverlay"
	lockedOverlay.Size = UDim2.new(1, 0, 1, 0)
	lockedOverlay.BackgroundColor3 = Color3.new(0, 0, 0)
	lockedOverlay.BackgroundTransparency = 0.5
	lockedOverlay.Visible = true
	lockedOverlay.Parent = slot
	Helpers.addCorner(lockedOverlay, 8)

	-- Lock icon
	local lockIcon = Instance.new("TextLabel")
	lockIcon.Name = "LockIcon"
	lockIcon.Size = UDim2.new(0.4, 0, 0.3, 0)
	lockIcon.Position = UDim2.new(0.5, 0, 0.5, 0)
	lockIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	lockIcon.BackgroundTransparency = 1
	lockIcon.Text = "🔒"
	lockIcon.TextScaled = true
	lockIcon.Parent = lockedOverlay

	return slot
end

-- ============================================================================
-- CREATE MENU
-- ============================================================================
local function createMenu(parent)
	local menu = Instance.new("Frame")
	menu.Name = "PlaytimeRewardsMenu"
	menu.Size = UDim2.new(0, CONFIG.MENU_WIDTH, 0, CONFIG.MENU_HEIGHT)
	menu.Position = UDim2.new(0.5, 0, 0.5, 0)
	menu.AnchorPoint = Vector2.new(0.5, 0.5)
	menu.BackgroundColor3 = Color3.fromRGB(25, 28, 38)
	menu.BackgroundTransparency = 0.05
	menu.Visible = false
	menu.Parent = parent

	Helpers.addCorner(menu, 14)
	Helpers.addStroke(menu, Color3.fromRGB(0, 0, 0), 3)

	-- Header (bigger)
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, 70)
	header.BackgroundColor3 = Color3.new(1, 1, 1)
	header.Parent = menu
	Helpers.addCorner(header, 14)
	Helpers.addStroke(header, Color3.fromRGB(0, 0, 0), 2)
	Helpers.addGradient(header, CONFIG.HEADER_COLOR1, CONFIG.HEADER_COLOR2)

	-- Bottom part of header
	local headerBottom = Instance.new("Frame")
	headerBottom.Name = "HeaderBottom"
	headerBottom.Size = UDim2.new(1, 0, 0, 24)
	headerBottom.Position = UDim2.new(0, 0, 1, -12)
	headerBottom.BackgroundColor3 = CONFIG.HEADER_COLOR2
	headerBottom.BorderSizePixel = 0
	headerBottom.Parent = header

	-- Header icon (bigger)
	local headerIcon = Instance.new("TextLabel")
	headerIcon.Name = "Icon"
	headerIcon.Size = UDim2.new(0, 48, 0, 48)
	headerIcon.Position = UDim2.new(0, 16, 0.5, 0)
	headerIcon.AnchorPoint = Vector2.new(0, 0.5)
	headerIcon.BackgroundTransparency = 1
	headerIcon.Text = "⏱️"
	headerIcon.TextScaled = true
	headerIcon.Parent = header

	-- Title (bigger)
	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Size = UDim2.new(0.5, 0, 0.65, 0)
	title.Position = UDim2.new(0, 72, 0.5, 0)
	title.AnchorPoint = Vector2.new(0, 0.5)
	title.BackgroundTransparency = 1
	title.Text = "Playtime Rewards"
	title.TextColor3 = Color3.new(1, 1, 1)
	title.TextScaled = true
	title.Font = Enum.Font.GothamBlack
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = header
	Helpers.addTextStroke(title, 2.5)

	-- Total playtime display (bigger)
	local playtimeLabel = Instance.new("TextLabel")
	playtimeLabel.Name = "PlaytimeLabel"
	playtimeLabel.Size = UDim2.new(0, 100, 0, 30)
	playtimeLabel.Position = UDim2.new(1, -56, 0.5, 0)
	playtimeLabel.AnchorPoint = Vector2.new(1, 0.5)
	playtimeLabel.BackgroundTransparency = 1
	playtimeLabel.Text = "0:00:00"
	playtimeLabel.TextColor3 = Color3.fromRGB(200, 230, 255)
	playtimeLabel.TextScaled = true
	playtimeLabel.Font = Enum.Font.GothamBold
	playtimeLabel.Parent = header
	Helpers.addTextStroke(playtimeLabel, 1.5)

	-- Close button (bigger)
	local closeBtn = Instance.new("TextButton")
	closeBtn.Name = "CloseButton"
	closeBtn.Size = UDim2.new(0, 40, 0, 40)
	closeBtn.Position = UDim2.new(1, -12, 0.5, 0)
	closeBtn.AnchorPoint = Vector2.new(1, 0.5)
	closeBtn.BackgroundColor3 = Color3.fromRGB(180, 50, 50)
	closeBtn.Text = "✕"
	closeBtn.TextColor3 = Color3.new(1, 1, 1)
	closeBtn.TextScaled = true
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.AutoButtonColor = false
	closeBtn.Parent = header

	Helpers.addCorner(closeBtn, 10)
	Helpers.addStroke(closeBtn, Color3.fromRGB(0, 0, 0), 2)

	-- Content area (adjusted for bigger header)
	local content = Instance.new("Frame")
	content.Name = "Content"
	content.Size = UDim2.new(1, -20, 1, -90)
	content.Position = UDim2.new(0.5, 0, 0, 80)
	content.AnchorPoint = Vector2.new(0.5, 0)
	content.BackgroundTransparency = 1
	content.Parent = menu

	-- Grid layout (bigger cells)
	Helpers.addGridLayout(content, UDim2.new(0, 138, 0, 120), UDim2.new(0, 10, 0, 10))

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 4)
	padding.Parent = content

	-- Create reward slots (12 total)
	for i = 1, 12 do
		createRewardSlot(content, i)
	end

	return menu
end

-- ============================================================================
-- BUILD PLAYTIME REWARDS HUD
-- ============================================================================
local function buildPlaytimeRewardsHUD()
	-- Get or create DoneScreens folder
	local doneScreens = StarterGui:FindFirstChild("DoneScreens")
	if not doneScreens then
		doneScreens = Instance.new("Folder")
		doneScreens.Name = "DoneScreens"
		doneScreens.Parent = StarterGui
	end

	-- Remove existing
	local existing = doneScreens:FindFirstChild("PlaytimeRewardsHUD")
	if existing then
		existing:Destroy()
	end

	-- Root folder
	local hudFolder = Instance.new("Folder")
	hudFolder.Name = "PlaytimeRewardsHUD"
	hudFolder.Parent = doneScreens

	-- Create topbar button
	createTopbarButton(hudFolder)

	-- Create menu
	createMenu(hudFolder)

	ChangeHistoryService:SetWaypoint("Built PlaytimeRewardsHUD")

	print("[PlaytimeRewardsHUDBuilder] Created PlaytimeRewardsHUD in StarterGui/DoneScreens")
	return hudFolder
end

-- ============================================================================
-- PLUGIN SETUP
-- ============================================================================
local toolbar = plugin:CreateToolbar("TopHUD Builders")
local buildButton = toolbar:CreateButton(
	"Build PlaytimeRewardsHUD",
	"Create Playtime Rewards HUD button and popup in DoneScreens",
	"rbxassetid://6031280882"
)

buildButton.Click:Connect(function()
	buildPlaytimeRewardsHUD()
end)

print("[PlaytimeRewardsHUDBuilder] Plugin loaded - Click 'Build PlaytimeRewardsHUD' to generate")
