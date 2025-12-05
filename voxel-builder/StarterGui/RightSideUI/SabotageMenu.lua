--[[
	SabotageMenu - Sabotage/pranks placeholder

	Based on UI design - shows sabotage options with timers and prices.
	Easy to customize with background images and custom assets.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UIFramework = require(ReplicatedStorage.UIFramework.UIFramework)
local MenuManager = UIFramework.MenuManager
local UI = UIFramework.UIComponents
local Toast = UIFramework.Toast

local SabotageMenu = {}

-- UIState is passed during create()
local UIState = nil

-- ============================================================================
-- CONFIGURATION (Easy to customize)
-- ============================================================================
local CONFIG = {
	-- Menu dimensions
	MENU_WIDTH = 420,
	MENU_HEIGHT = 480,

	-- Custom assets (replace with your rbxassetid)
	BACKGROUND_IMAGE = "",  -- "rbxassetid://xxx" for custom background

	-- Colors
	HEADER_COLOR = Color3.fromRGB(200, 50, 50),  -- Red
	ACCENT_COLOR = Color3.fromRGB(255, 80, 80),

	-- Placeholder items
	ITEMS = {
		{ name = "Lightning Strike", description = "Zap a random player!", price = 25, cooldown = 60, image = "" },
		{ name = "Block Shuffle", description = "Shuffle blocks on a plot", price = 50, cooldown = 120, image = "" },
		{ name = "Speed Drain", description = "Slow down a player", price = 30, cooldown = 90, image = "" },
		{ name = "Gravity Flip", description = "Flip someone's gravity", price = 75, cooldown = 180, image = "" },
	},
}

-- ============================================================================
-- CREATE
-- ============================================================================
function SabotageMenu.create(uiState)
	UIState = uiState
	local Colors = UIState.Colors
	local ui = UIState.ui

	-- Main popup frame
	local menu = Instance.new("Frame")
	menu.Name = "SabotageMenu"
	menu.Size = UDim2.new(0, CONFIG.MENU_WIDTH, 0, CONFIG.MENU_HEIGHT)
	menu.Position = UDim2.new(0.5, 0, 0.5, 0)
	menu.AnchorPoint = Vector2.new(0.5, 0.5)
	menu.BackgroundColor3 = Colors.Background
	menu.BackgroundTransparency = 0.05
	menu.Visible = false
	menu.Parent = ui.screenGui

	UIFramework.addCorner(menu, 12)
	UIFramework.addStroke(menu, Colors.SlotBorder, 2)

	ui.sabotageMenu = menu
	UIFramework.registerComponent("SabotageMenu", menu)

	-- Optional background image
	if CONFIG.BACKGROUND_IMAGE ~= "" then
		UIFramework.createBackgroundImage(menu, CONFIG.BACKGROUND_IMAGE, 0.3)
	end

	-- Header (using UIFramework helper - replaces ~60 lines)
	UIFramework.createPopupHeader({
		title = "Sabotage",
		icon = "!",
		headerColor = CONFIG.HEADER_COLOR,
		onClose = function() SabotageMenu.close() end,
		parent = menu,
	})

	-- Content area (using UIFramework helper - replaces ~20 lines)
	local content = UIFramework.createScrollContainer({
		name = "Content",
		size = UDim2.new(1, -24, 1, -70),
		position = UDim2.new(0, 12, 0, 58),
		bgTransparency = 1,
		scrollBarColor = Colors.SlotBorder,
		itemPadding = 10,
		paddingTop = 8,
		paddingBottom = 8,
		paddingLeft = 0,
		paddingRight = 0,
		parent = menu,
	})

	-- Create sabotage item cards
	for i, item in ipairs(CONFIG.ITEMS) do
		local card = Instance.new("Frame")
		card.Name = "Item_" .. i
		card.Size = UDim2.new(1, 0, 0, 90)
		card.BackgroundColor3 = Colors.Panel
		card.LayoutOrder = i
		card.Parent = content

		UIFramework.addCorner(card, 8)

		-- Image area
		local imageArea = Instance.new("Frame")
		imageArea.Name = "ImageArea"
		imageArea.Size = UDim2.new(0, 70, 0, 70)
		imageArea.Position = UDim2.new(0, 10, 0.5, 0)
		imageArea.AnchorPoint = Vector2.new(0, 0.5)
		imageArea.BackgroundColor3 = Colors.SlotBg
		imageArea.Parent = card
		UIFramework.addCorner(imageArea, 6)

		local placeholderIcon = Instance.new("TextLabel")
		placeholderIcon.Size = UDim2.new(1, 0, 1, 0)
		placeholderIcon.BackgroundTransparency = 1
		placeholderIcon.Text = "!"
		placeholderIcon.TextColor3 = CONFIG.ACCENT_COLOR
		placeholderIcon.TextScaled = true
		placeholderIcon.Font = Enum.Font.GothamBold
		placeholderIcon.Parent = imageArea

		-- Item name
		UI.createLabel({
			name = "Name",
			text = item.name,
			size = UDim2.new(0.5, 0, 0, 20),
			position = UDim2.new(0, 90, 0, 12),
			color = Colors.TextPrimary,
			font = Enum.Font.GothamBold,
			minSize = 11, maxSize = 14,
			parent = card,
		})

		-- Description
		UI.createLabel({
			name = "Description",
			text = item.description,
			size = UDim2.new(0.5, 0, 0, 16),
			position = UDim2.new(0, 90, 0, 34),
			color = Colors.TextMuted,
			font = Enum.Font.Gotham,
			minSize = 9, maxSize = 11,
			parent = card,
		})

		-- Cooldown
		UI.createLabel({
			name = "Cooldown",
			text = "Cooldown: " .. item.cooldown .. "s",
			size = UDim2.new(0.5, 0, 0, 14),
			position = UDim2.new(0, 90, 0, 54),
			color = Colors.TextMuted,
			font = Enum.Font.Gotham,
			minSize = 8, maxSize = 10,
			parent = card,
		})

		-- Use button
		local useBtn = UI.createButton({
			name = "UseBtn",
			size = UDim2.new(0, 80, 0, 32),
			position = UDim2.new(1, -10, 0.5, 0),
			anchor = Vector2.new(1, 0.5),
			bgColor = CONFIG.ACCENT_COLOR,
			text = "R$ " .. item.price,
			textColor = Color3.new(1, 1, 1),
			cornerRadius = 6, minSize = 10, maxSize = 14,
			parent = card,
		})

		useBtn.MouseButton1Click:Connect(function()
			Toast.info("Sabotage coming soon!", 2)
		end)
	end

	-- Prepare popup animations
	UIFramework.preparePopup(menu)

	-- Register with MenuManager
	MenuManager.registerMenu({
		id = "sabotageMenu",
		frame = menu,
		layer = MenuManager.Layer.FLOATING_POPUP,
		onOpen = function()
			UIState.state.sabotageMenuOpen = true
		end,
		onClose = function()
			UIState.state.sabotageMenuOpen = false
		end,
	})

	-- Use MenuManager API
	local api = MenuManager.createAPI("sabotageMenu")
	SabotageMenu.open = api.open
	SabotageMenu.close = api.close
	SabotageMenu.toggle = api.toggle
	SabotageMenu.isOpen = api.isOpen
end

return SabotageMenu
