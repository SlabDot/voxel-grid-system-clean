--[[
	LoyaltyMenu - Loyalty rewards placeholder

	Based on UI design - shows social actions and reward claiming.
	Easy to customize with background images and custom assets.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UIFramework = require(ReplicatedStorage.UIFramework.UIFramework)
local MenuManager = UIFramework.MenuManager
local UI = UIFramework.UIComponents
local Toast = UIFramework.Toast

local LoyaltyMenu = {}

-- UIState is passed during create()
local UIState = nil

-- ============================================================================
-- CONFIGURATION (Easy to customize)
-- ============================================================================
local CONFIG = {
	-- Menu dimensions
	MENU_WIDTH = 380,
	MENU_HEIGHT = 420,

	-- Custom assets (replace with your rbxassetid)
	BACKGROUND_IMAGE = "",  -- "rbxassetid://xxx" for custom background
	REWARD_IMAGE = "",      -- "rbxassetid://xxx" for featured reward

	-- Colors
	HEADER_COLOR = Color3.fromRGB(220, 50, 100),  -- Pink/Red
	ACCENT_COLOR = Color3.fromRGB(255, 100, 150),
	SUCCESS_COLOR = Color3.fromRGB(0, 200, 100),

	-- Social links (replace with your IDs)
	GROUP_ID = 0,  -- Your Roblox group ID
}

-- ============================================================================
-- CREATE
-- ============================================================================
function LoyaltyMenu.create(uiState)
	UIState = uiState
	local Colors = UIState.Colors
	local ui = UIState.ui

	-- Main popup frame
	local menu = Instance.new("Frame")
	menu.Name = "LoyaltyMenu"
	menu.Size = UDim2.new(0, CONFIG.MENU_WIDTH, 0, CONFIG.MENU_HEIGHT)
	menu.Position = UDim2.new(0.5, 0, 0.5, 0)
	menu.AnchorPoint = Vector2.new(0.5, 0.5)
	menu.BackgroundColor3 = Colors.Background
	menu.BackgroundTransparency = 0.05
	menu.Visible = false
	menu.Parent = ui.screenGui

	UIFramework.addCorner(menu, 12)
	UIFramework.addStroke(menu, Colors.SlotBorder, 2)

	ui.loyaltyMenu = menu
	UIFramework.registerComponent("LoyaltyMenu", menu)

	-- Optional background image
	if CONFIG.BACKGROUND_IMAGE ~= "" then
		UIFramework.createBackgroundImage(menu, CONFIG.BACKGROUND_IMAGE, 0.3)
	end

	-- Header (using UIFramework helper - replaces ~60 lines)
	UIFramework.createPopupHeader({
		title = "Loyalty Rewards",
		icon = "L",
		headerColor = CONFIG.HEADER_COLOR,
		onClose = function() LoyaltyMenu.close() end,
		parent = menu,
	})

	-- Featured reward area
	local rewardArea = Instance.new("Frame")
	rewardArea.Name = "RewardArea"
	rewardArea.Size = UDim2.new(1, -24, 0, 150)
	rewardArea.Position = UDim2.new(0, 12, 0, 60)
	rewardArea.BackgroundColor3 = Colors.Panel
	rewardArea.Parent = menu
	UIFramework.addCorner(rewardArea, 10)
	UIFramework.addStroke(rewardArea, CONFIG.ACCENT_COLOR, 2)

	-- Reward image placeholder
	local rewardImage = Instance.new("Frame")
	rewardImage.Name = "RewardImage"
	rewardImage.Size = UDim2.new(0, 100, 0, 100)
	rewardImage.Position = UDim2.new(0, 20, 0.5, 0)
	rewardImage.AnchorPoint = Vector2.new(0, 0.5)
	rewardImage.BackgroundColor3 = Colors.SlotBg
	rewardImage.Parent = rewardArea
	UIFramework.addCorner(rewardImage, 8)

	local rewardIcon = Instance.new("TextLabel")
	rewardIcon.Size = UDim2.new(1, 0, 1, 0)
	rewardIcon.BackgroundTransparency = 1
	rewardIcon.Text = "?"
	rewardIcon.TextColor3 = CONFIG.ACCENT_COLOR
	rewardIcon.TextScaled = true
	rewardIcon.Font = Enum.Font.GothamBold
	rewardIcon.Parent = rewardImage

	-- Reward info
	UI.createLabel({
		name = "RewardTitle",
		text = "OP Reward",
		size = UDim2.new(0.5, -20, 0, 24),
		position = UDim2.new(0, 135, 0, 25),
		color = Colors.TextPrimary,
		font = Enum.Font.GothamBold,
		minSize = 14, maxSize = 18,
		parent = rewardArea,
	})

	UI.createLabel({
		name = "RewardDesc",
		text = "Complete tasks below to claim!",
		size = UDim2.new(0.5, -20, 0, 18),
		position = UDim2.new(0, 135, 0, 52),
		color = Colors.TextMuted,
		font = Enum.Font.Gotham,
		minSize = 10, maxSize = 12,
		parent = rewardArea,
	})

	-- Claim button
	local claimBtn = UI.createButton({
		name = "ClaimBtn",
		size = UDim2.new(0, 120, 0, 36),
		position = UDim2.new(0, 135, 1, -50),
		bgColor = CONFIG.SUCCESS_COLOR,
		text = "Claim Reward",
		textColor = Color3.new(1, 1, 1),
		cornerRadius = 8, minSize = 11, maxSize = 14,
		parent = rewardArea,
	})

	claimBtn.MouseButton1Click:Connect(function()
		Toast.info("Loyalty rewards coming soon!", 2)
	end)

	-- Social action buttons
	local actionsArea = Instance.new("Frame")
	actionsArea.Name = "ActionsArea"
	actionsArea.Size = UDim2.new(1, -24, 0, 140)
	actionsArea.Position = UDim2.new(0, 12, 0, 225)
	actionsArea.BackgroundTransparency = 1
	actionsArea.Parent = menu

	local actionsLayout = Instance.new("UIListLayout")
	actionsLayout.Padding = UDim.new(0, 10)
	actionsLayout.Parent = actionsArea

	-- Like the game button
	local likeBtn = Instance.new("Frame")
	likeBtn.Name = "LikeAction"
	likeBtn.Size = UDim2.new(1, 0, 0, 60)
	likeBtn.BackgroundColor3 = Colors.Panel
	likeBtn.Parent = actionsArea
	UIFramework.addCorner(likeBtn, 8)

	UI.createLabel({
		name = "Title",
		text = "Like the Game",
		size = UDim2.new(0.6, 0, 0, 20),
		position = UDim2.new(0, 15, 0, 12),
		color = Colors.TextPrimary,
		font = Enum.Font.GothamBold,
		minSize = 12, maxSize = 14,
		parent = likeBtn,
	})

	UI.createLabel({
		name = "Desc",
		text = "+50 Coins reward",
		size = UDim2.new(0.6, 0, 0, 16),
		position = UDim2.new(0, 15, 0, 34),
		color = CONFIG.ACCENT_COLOR,
		font = Enum.Font.Gotham,
		minSize = 10, maxSize = 12,
		parent = likeBtn,
	})

	local likeActionBtn = UI.createButton({
		name = "ActionBtn",
		size = UDim2.new(0, 80, 0, 32),
		position = UDim2.new(1, -15, 0.5, 0),
		anchor = Vector2.new(1, 0.5),
		bgColor = CONFIG.SUCCESS_COLOR,
		text = "Like",
		textColor = Color3.new(1, 1, 1),
		cornerRadius = 6, minSize = 11, maxSize = 14,
		parent = likeBtn,
	})

	likeActionBtn.MouseButton1Click:Connect(function()
		Toast.info("Loyalty rewards coming soon!", 2)
	end)

	-- Join group button
	local groupBtn = Instance.new("Frame")
	groupBtn.Name = "GroupAction"
	groupBtn.Size = UDim2.new(1, 0, 0, 60)
	groupBtn.BackgroundColor3 = Colors.Panel
	groupBtn.Parent = actionsArea
	UIFramework.addCorner(groupBtn, 8)

	UI.createLabel({
		name = "Title",
		text = "Join the Group",
		size = UDim2.new(0.6, 0, 0, 20),
		position = UDim2.new(0, 15, 0, 12),
		color = Colors.TextPrimary,
		font = Enum.Font.GothamBold,
		minSize = 12, maxSize = 14,
		parent = groupBtn,
	})

	UI.createLabel({
		name = "Desc",
		text = "+100 Coins reward",
		size = UDim2.new(0.6, 0, 0, 16),
		position = UDim2.new(0, 15, 0, 34),
		color = CONFIG.ACCENT_COLOR,
		font = Enum.Font.Gotham,
		minSize = 10, maxSize = 12,
		parent = groupBtn,
	})

	local groupActionBtn = UI.createButton({
		name = "ActionBtn",
		size = UDim2.new(0, 80, 0, 32),
		position = UDim2.new(1, -15, 0.5, 0),
		anchor = Vector2.new(1, 0.5),
		bgColor = CONFIG.SUCCESS_COLOR,
		text = "Join",
		textColor = Color3.new(1, 1, 1),
		cornerRadius = 6, minSize = 11, maxSize = 14,
		parent = groupBtn,
	})

	groupActionBtn.MouseButton1Click:Connect(function()
		Toast.info("Loyalty rewards coming soon!", 2)
	end)

	-- Prepare popup animations
	UIFramework.preparePopup(menu)

	-- Register with MenuManager
	MenuManager.registerMenu({
		id = "loyaltyMenu",
		frame = menu,
		layer = MenuManager.Layer.FLOATING_POPUP,
		onOpen = function()
			UIState.state.loyaltyMenuOpen = true
		end,
		onClose = function()
			UIState.state.loyaltyMenuOpen = false
		end,
	})

	-- Use MenuManager API
	local api = MenuManager.createAPI("loyaltyMenu")
	LoyaltyMenu.open = api.open
	LoyaltyMenu.close = api.close
	LoyaltyMenu.toggle = api.toggle
	LoyaltyMenu.isOpen = api.isOpen
end

return LoyaltyMenu
