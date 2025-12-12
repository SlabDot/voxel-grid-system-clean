--[[
	DailyRewardsHUDBuilder Plugin

	Creates the Daily Rewards HUD button and popup menu in StarterGui/DoneScreens folder.

	TOPBAR POSITIONING: Button is placed in the Roblox topbar row, next to the
	Roblox menu/chat icons. Uses a separate ScreenGui with ScreenInsets.None.

	Features:
	- Compact topbar-style button (44x32) matching Roblox UI aesthetic
	- 7-day rewards popup with improved visual design
	- Day 7 is larger with gold/premium styling
	- Scale-based sizing for responsive layout

	Usage:
	1. Open in Roblox Studio
	2. Click "Build DailyRewardsHUD" in the plugin toolbar
	3. UI appears in StarterGui/DoneScreens/DailyRewardsHUD
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local StarterGui = game:GetService("StarterGui")

-- ============================================================================
-- EMBEDDED PLUGIN HELPERS
-- ============================================================================
local Helpers = {}
Helpers.Radius = { None = 0, SM = 4, MD = 8, LG = 12, XL = 16, Full = 9999 }
Helpers.Stroke = { Thin = 1, Default = 2, Medium = 3, Thick = 5, HeaderText = 2.5, TitleText = 3.5 }
Helpers.Typography = { FontFamily = { Default = Enum.Font.Gotham, Medium = Enum.Font.GothamMedium, Bold = Enum.Font.GothamBold, Black = Enum.Font.GothamBlack } }
Helpers.Colors = {
	Panel = Color3.fromRGB(35, 35, 45), MainBg = Color3.fromRGB(0, 0, 0), MainBgTransparency = 0.65,
	ElementBg = Color3.fromRGB(0, 0, 0), ElementBgTransparency = 0.5,
	TextPrimary = Color3.fromRGB(255, 255, 255), TextSecondary = Color3.fromRGB(180, 180, 190),
	TextMuted = Color3.fromRGB(120, 120, 135), StrokeBlack = Color3.fromRGB(0, 0, 0),
	TopbarBg = Color3.fromRGB(25, 25, 25), -- Match Roblox topbar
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

function Helpers.addListLayout(parent, padding, direction)
	local layout = Instance.new("UIListLayout")
	layout.Padding = padding or UDim.new(0, 8)
	layout.FillDirection = direction or Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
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
	-- Topbar button (compact, next to Roblox icons)
	TOPBAR_BTN_WIDTH = 44,
	TOPBAR_BTN_HEIGHT = 32,
	TOPBAR_OFFSET_X = 200, -- Right of Roblox menu icons
	TOPBAR_OFFSET_Y = 6,   -- Centered in topbar row

	-- Menu popup (2x bigger for better visibility)
	MENU_WIDTH = 720,
	MENU_HEIGHT = 340,

	-- Colors
	HEADER_COLOR1 = Color3.fromRGB(140, 80, 200),
	HEADER_COLOR2 = Color3.fromRGB(90, 50, 140),
	DAY_BG = Color3.fromRGB(45, 95, 160),
	DAY_BG_HOVER = Color3.fromRGB(55, 110, 180),
	DAY_BG_CLAIMED = Color3.fromRGB(60, 60, 70),
	DAY7_BG = Color3.fromRGB(220, 160, 40),
	DAY7_BG_HOVER = Color3.fromRGB(240, 180, 50),
	CLAIM_BTN = Color3.fromRGB(80, 180, 80),
	CLAIM_BTN_HOVER = Color3.fromRGB(100, 200, 100),
	CURRENT_DAY_GLOW = Color3.fromRGB(255, 220, 100),
}

-- ============================================================================
-- CREATE TOPBAR BUTTON (compact)
-- ============================================================================
local function createTopbarButton(parent)
	-- Container to match Roblox topbar pill style
	local button = Instance.new("TextButton")
	button.Name = "DailyRewardsButton"
	button.Size = UDim2.new(0, CONFIG.TOPBAR_BTN_WIDTH, 0, CONFIG.TOPBAR_BTN_HEIGHT)
	button.Position = UDim2.new(0, CONFIG.TOPBAR_OFFSET_X, 0, CONFIG.TOPBAR_OFFSET_Y)
	button.BackgroundColor3 = Colors.TopbarBg
	button.Text = ""
	button.AutoButtonColor = false
	button.Parent = parent

	Helpers.addCorner(button, 8)

	-- Calendar/gift icon
	local icon = Instance.new("TextLabel")
	icon.Name = "Icon"
	icon.Size = UDim2.new(0, 20, 0, 20)
	icon.Position = UDim2.new(0, 4, 0.5, 0)
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.BackgroundTransparency = 1
	icon.Text = "📅"
	icon.TextScaled = true
	icon.Parent = button

	-- Day number badge
	local dayBadge = Instance.new("Frame")
	dayBadge.Name = "DayBadge"
	dayBadge.Size = UDim2.new(0, 18, 0, 18)
	dayBadge.Position = UDim2.new(1, -4, 0.5, 0)
	dayBadge.AnchorPoint = Vector2.new(1, 0.5)
	dayBadge.BackgroundColor3 = CONFIG.HEADER_COLOR1
	dayBadge.Parent = button
	Helpers.addCorner(dayBadge, 4)

	local dayText = Instance.new("TextLabel")
	dayText.Name = "DayText"
	dayText.Size = UDim2.new(1, 0, 1, 0)
	dayText.BackgroundTransparency = 1
	dayText.Text = "1"
	dayText.TextColor3 = Color3.new(1, 1, 1)
	dayText.TextScaled = true
	dayText.Font = Enum.Font.GothamBold
	dayText.Parent = dayBadge

	-- Notification dot
	local notifDot = Instance.new("Frame")
	notifDot.Name = "NotifDot"
	notifDot.Size = UDim2.new(0, 10, 0, 10)
	notifDot.Position = UDim2.new(1, -2, 0, -2)
	notifDot.AnchorPoint = Vector2.new(0.5, 0.5)
	notifDot.BackgroundColor3 = Color3.fromRGB(255, 70, 70)
	notifDot.Visible = true
	notifDot.Parent = button
	Helpers.addCorner(notifDot, 5)

	return button
end

-- ============================================================================
-- CREATE DAY SLOT (2x bigger for better visibility)
-- ============================================================================
local function createDaySlot(parent, dayNum, isDay7)
	local slotWidth = isDay7 and 120 or 85
	local slotHeight = isDay7 and 200 or 175

	local slot = Instance.new("Frame")
	slot.Name = "Day" .. dayNum
	slot.Size = UDim2.new(0, slotWidth, 0, slotHeight)
	slot.BackgroundColor3 = isDay7 and CONFIG.DAY7_BG or CONFIG.DAY_BG
	slot.LayoutOrder = dayNum
	slot.Parent = parent

	Helpers.addCorner(slot, 10)
	Helpers.addStroke(slot, Color3.fromRGB(0, 0, 0), 2)

	-- Inner glow/highlight at top
	local topHighlight = Instance.new("Frame")
	topHighlight.Name = "TopHighlight"
	topHighlight.Size = UDim2.new(1, -4, 0, 3)
	topHighlight.Position = UDim2.new(0, 2, 0, 2)
	topHighlight.BackgroundColor3 = Color3.new(1, 1, 1)
	topHighlight.BackgroundTransparency = 0.7
	topHighlight.Parent = slot
	Helpers.addCorner(topHighlight, 2)

	-- Day label with better styling
	local dayLabel = Instance.new("TextLabel")
	dayLabel.Name = "DayLabel"
	dayLabel.Size = UDim2.new(1, 0, 0.16, 0)
	dayLabel.Position = UDim2.new(0, 0, 0.02, 0)
	dayLabel.BackgroundTransparency = 1
	dayLabel.Text = "Day " .. dayNum
	dayLabel.TextColor3 = Color3.new(1, 1, 1)
	dayLabel.TextScaled = true
	dayLabel.Font = Enum.Font.GothamBold
	dayLabel.Parent = slot
	Helpers.addTextStroke(dayLabel, 1.5)

	-- Preview area with subtle background
	local previewArea = Instance.new("Frame")
	previewArea.Name = "PreviewArea"
	previewArea.Size = UDim2.new(0.78, 0, 0.38, 0)
	previewArea.Position = UDim2.new(0.5, 0, 0.20, 0)
	previewArea.AnchorPoint = Vector2.new(0.5, 0)
	previewArea.BackgroundColor3 = Color3.fromRGB(20, 20, 30)
	previewArea.BackgroundTransparency = 0.3
	previewArea.Parent = slot
	Helpers.addCorner(previewArea, 8)
	Helpers.addStroke(previewArea, Color3.fromRGB(0, 0, 0), 1)

	-- Reward icon placeholder
	local rewardIcon = Instance.new("TextLabel")
	rewardIcon.Name = "RewardIcon"
	rewardIcon.Size = UDim2.new(0.8, 0, 0.8, 0)
	rewardIcon.Position = UDim2.new(0.5, 0, 0.5, 0)
	rewardIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	rewardIcon.BackgroundTransparency = 1
	rewardIcon.Text = isDay7 and "🎁" or "💎"
	rewardIcon.TextScaled = true
	rewardIcon.Parent = previewArea

	-- Claim button with gradient
	local claimBtn = Instance.new("TextButton")
	claimBtn.Name = "ClaimButton"
	claimBtn.Size = UDim2.new(0.85, 0, 0.18, 0)
	claimBtn.Position = UDim2.new(0.5, 0, 0.60, 0)
	claimBtn.AnchorPoint = Vector2.new(0.5, 0)
	claimBtn.BackgroundColor3 = CONFIG.CLAIM_BTN
	claimBtn.Text = "Claim!"
	claimBtn.TextColor3 = Color3.new(1, 1, 1)
	claimBtn.TextScaled = true
	claimBtn.Font = Enum.Font.GothamBold
	claimBtn.AutoButtonColor = false
	claimBtn.Parent = slot

	Helpers.addCorner(claimBtn, 6)
	Helpers.addStroke(claimBtn, Color3.fromRGB(0, 0, 0), 1)

	local btnConstraint = Instance.new("UITextSizeConstraint")
	btnConstraint.MaxTextSize = 13
	btnConstraint.Parent = claimBtn

	-- Reward amount label
	local rewardAmount = Instance.new("TextLabel")
	rewardAmount.Name = "RewardAmount"
	rewardAmount.Size = UDim2.new(1, 0, 0.14, 0)
	rewardAmount.Position = UDim2.new(0, 0, 0.80, 0)
	rewardAmount.BackgroundTransparency = 1
	rewardAmount.Text = isDay7 and "500 💎" or ((dayNum * 10) .. " 💰")
	rewardAmount.TextColor3 = Color3.new(1, 1, 1)
	rewardAmount.TextScaled = true
	rewardAmount.Font = Enum.Font.GothamMedium
	rewardAmount.Parent = slot
	Helpers.addTextStroke(rewardAmount, 1)

	local amountConstraint = Instance.new("UITextSizeConstraint")
	amountConstraint.MaxTextSize = 11
	amountConstraint.Parent = rewardAmount

	-- Checkmark (hidden by default)
	local checkmark = Instance.new("TextLabel")
	checkmark.Name = "Checkmark"
	checkmark.Size = UDim2.new(0.5, 0, 0.3, 0)
	checkmark.Position = UDim2.new(0.5, 0, 0.38, 0)
	checkmark.AnchorPoint = Vector2.new(0.5, 0.5)
	checkmark.BackgroundTransparency = 1
	checkmark.Text = "✓"
	checkmark.TextColor3 = Color3.fromRGB(100, 255, 100)
	checkmark.TextScaled = true
	checkmark.Font = Enum.Font.GothamBold
	checkmark.Visible = false
	checkmark.Parent = slot

	-- Selection glow (for current day)
	local selectionGlow = Instance.new("UIStroke")
	selectionGlow.Name = "SelectionGlow"
	selectionGlow.Color = CONFIG.CURRENT_DAY_GLOW
	selectionGlow.Thickness = 3
	selectionGlow.Transparency = 1 -- Hidden by default
	selectionGlow.Parent = slot

	return slot
end

-- ============================================================================
-- CREATE MENU (Improved Design)
-- ============================================================================
local function createMenu(parent)
	local menu = Instance.new("Frame")
	menu.Name = "DailyRewardsMenu"
	menu.Size = UDim2.new(0, CONFIG.MENU_WIDTH, 0, CONFIG.MENU_HEIGHT)
	menu.Position = UDim2.new(0.5, 0, 0.5, 0)
	menu.AnchorPoint = Vector2.new(0.5, 0.5)
	menu.BackgroundColor3 = Color3.fromRGB(25, 25, 35)
	menu.BackgroundTransparency = 0.05
	menu.Visible = false
	menu.Parent = parent

	Helpers.addCorner(menu, 14)
	Helpers.addStroke(menu, Color3.fromRGB(0, 0, 0), 3)

	-- Outer glow effect
	local outerGlow = Instance.new("ImageLabel")
	outerGlow.Name = "OuterGlow"
	outerGlow.Size = UDim2.new(1, 30, 1, 30)
	outerGlow.Position = UDim2.new(0.5, 0, 0.5, 0)
	outerGlow.AnchorPoint = Vector2.new(0.5, 0.5)
	outerGlow.BackgroundTransparency = 1
	outerGlow.ImageColor3 = CONFIG.HEADER_COLOR1
	outerGlow.ImageTransparency = 0.85
	outerGlow.ZIndex = -1
	outerGlow.Parent = menu

	-- Header with gradient (bigger)
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, 70)
	header.BackgroundColor3 = Color3.new(1, 1, 1)
	header.Parent = menu
	Helpers.addCorner(header, 14)
	Helpers.addStroke(header, Color3.fromRGB(0, 0, 0), 2)
	Helpers.addGradient(header, CONFIG.HEADER_COLOR1, CONFIG.HEADER_COLOR2)

	-- Bottom part of header to square off corners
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
	headerIcon.Text = "📅"
	headerIcon.TextScaled = true
	headerIcon.Parent = header

	-- Title (bigger)
	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Size = UDim2.new(0.5, 0, 0.65, 0)
	title.Position = UDim2.new(0, 72, 0.5, 0)
	title.AnchorPoint = Vector2.new(0, 0.5)
	title.BackgroundTransparency = 1
	title.Text = "Daily Rewards"
	title.TextColor3 = Color3.new(1, 1, 1)
	title.TextScaled = true
	title.Font = Enum.Font.GothamBlack
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = header
	Helpers.addTextStroke(title, 2.5)

	-- Streak counter (bigger)
	local streakLabel = Instance.new("TextLabel")
	streakLabel.Name = "StreakLabel"
	streakLabel.Size = UDim2.new(0, 120, 0, 32)
	streakLabel.Position = UDim2.new(1, -56, 0.5, 0)
	streakLabel.AnchorPoint = Vector2.new(1, 0.5)
	streakLabel.BackgroundTransparency = 1
	streakLabel.Text = "🔥 1 Day"
	streakLabel.TextColor3 = Color3.fromRGB(255, 200, 100)
	streakLabel.TextScaled = true
	streakLabel.Font = Enum.Font.GothamBold
	streakLabel.Parent = header
	Helpers.addTextStroke(streakLabel, 1.5)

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
	content.Size = UDim2.new(1, -24, 1, -90)
	content.Position = UDim2.new(0.5, 0, 0, 80)
	content.AnchorPoint = Vector2.new(0.5, 0)
	content.BackgroundTransparency = 1
	content.Parent = menu

	-- Days container
	local daysContainer = Instance.new("Frame")
	daysContainer.Name = "DaysContainer"
	daysContainer.Size = UDim2.new(1, 0, 1, 0)
	daysContainer.BackgroundTransparency = 1
	daysContainer.Parent = content

	Helpers.addListLayout(daysContainer, UDim.new(0, 8), Enum.FillDirection.Horizontal)

	-- Day slots (1-7)
	for i = 1, 7 do
		createDaySlot(daysContainer, i, i == 7)
	end

	return menu
end

-- ============================================================================
-- BUILD DAILY REWARDS HUD
-- ============================================================================
local function buildDailyRewardsHUD()
	-- Get or create DoneScreens folder
	local doneScreens = StarterGui:FindFirstChild("DoneScreens")
	if not doneScreens then
		doneScreens = Instance.new("Folder")
		doneScreens.Name = "DoneScreens"
		doneScreens.Parent = StarterGui
	end

	-- Remove existing
	local existing = doneScreens:FindFirstChild("DailyRewardsHUD")
	if existing then
		existing:Destroy()
	end

	-- Root folder
	local hudFolder = Instance.new("Folder")
	hudFolder.Name = "DailyRewardsHUD"
	hudFolder.Parent = doneScreens

	-- Create topbar button
	createTopbarButton(hudFolder)

	-- Create menu
	createMenu(hudFolder)

	ChangeHistoryService:SetWaypoint("Built DailyRewardsHUD")

	print("[DailyRewardsHUDBuilder] Created DailyRewardsHUD in StarterGui/DoneScreens")
	return hudFolder
end

-- ============================================================================
-- PLUGIN SETUP
-- ============================================================================
local toolbar = plugin:CreateToolbar("TopHUD Builders")
local buildButton = toolbar:CreateButton(
	"Build DailyRewardsHUD",
	"Create Daily Rewards HUD button and popup in DoneScreens",
	"rbxassetid://6031280882"
)

buildButton.Click:Connect(function()
	buildDailyRewardsHUD()
end)

print("[DailyRewardsHUDBuilder] Plugin loaded - Click 'Build DailyRewardsHUD' to generate")
