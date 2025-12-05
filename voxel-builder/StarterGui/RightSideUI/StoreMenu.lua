--[[
	StoreMenu - Robux shop placeholder

	Based on UI design - shows purchasable items in a grid layout.
	Easy to customize with background images and custom assets.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UIFramework = require(ReplicatedStorage.UIFramework.UIFramework)
local MenuManager = UIFramework.MenuManager
local UI = UIFramework.UIComponents
local Toast = UIFramework.Toast

local StoreMenu = {}

-- UIState is passed during create()
local UIState = nil

-- ============================================================================
-- CONFIGURATION (Easy to customize)
-- ============================================================================
local CONFIG = {
	-- Menu dimensions
	MENU_WIDTH = 450,
	MENU_HEIGHT = 500,

	-- Custom assets (replace with your rbxassetid)
	BACKGROUND_IMAGE = "",  -- "rbxassetid://xxx" for custom background
	HEADER_IMAGE = "",      -- "rbxassetid://xxx" for header decoration

	-- Colors
	HEADER_COLOR = Color3.fromRGB(0, 180, 100),  -- Green
	ACCENT_COLOR = Color3.fromRGB(0, 200, 120),

	-- Placeholder items (replace with real products)
	ITEMS = {
		{ name = "100 Coins", price = 50, image = "" },
		{ name = "500 Coins", price = 200, image = "" },
		{ name = "VIP Pass", price = 500, image = "" },
		{ name = "Extra Slot", price = 150, image = "" },
		{ name = "Speed Boost", price = 75, image = "" },
		{ name = "Rare Block Pack", price = 300, image = "" },
	},
}

-- ============================================================================
-- CREATE
-- ============================================================================
function StoreMenu.create(uiState)
	UIState = uiState
	local Colors = UIState.Colors
	local ui = UIState.ui

	-- Main popup frame
	local menu = Instance.new("Frame")
	menu.Name = "StoreMenu"
	menu.Size = UDim2.new(0, CONFIG.MENU_WIDTH, 0, CONFIG.MENU_HEIGHT)
	menu.Position = UDim2.new(0.5, 0, 0.5, 0)
	menu.AnchorPoint = Vector2.new(0.5, 0.5)
	menu.BackgroundColor3 = Colors.Background
	menu.BackgroundTransparency = 0.05
	menu.Visible = false
	menu.Parent = ui.screenGui

	UIFramework.addCorner(menu, 12)
	UIFramework.addStroke(menu, Colors.SlotBorder, 2)

	ui.storeMenu = menu
	UIFramework.registerComponent("StoreMenu", menu)

	-- Optional background image
	if CONFIG.BACKGROUND_IMAGE ~= "" then
		UIFramework.createBackgroundImage(menu, CONFIG.BACKGROUND_IMAGE, 0.3)
	end

	-- Header (using UIFramework helper - replaces ~60 lines)
	UIFramework.createPopupHeader({
		title = "Store",
		icon = "$",
		headerColor = CONFIG.HEADER_COLOR,
		onClose = function() StoreMenu.close() end,
		parent = menu,
	})

	-- Content area with grid
	local content = Instance.new("ScrollingFrame")
	content.Name = "Content"
	content.Size = UDim2.new(1, -24, 1, -70)
	content.Position = UDim2.new(0, 12, 0, 58)
	content.BackgroundTransparency = 1
	content.ScrollBarThickness = 4
	content.ScrollBarImageColor3 = Colors.SlotBorder
	content.AutomaticCanvasSize = Enum.AutomaticSize.Y
	content.BorderSizePixel = 0
	content.Parent = menu

	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0, 130, 0, 140)
	grid.CellPadding = UDim2.new(0, 10, 0, 10)
	grid.HorizontalAlignment = Enum.HorizontalAlignment.Center
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = content

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 8)
	padding.PaddingBottom = UDim.new(0, 8)
	padding.Parent = content

	-- Create item cards
	for i, item in ipairs(CONFIG.ITEMS) do
		local card = Instance.new("Frame")
		card.Name = "Item_" .. i
		card.BackgroundColor3 = Colors.Panel
		card.LayoutOrder = i
		card.Parent = content

		UIFramework.addCorner(card, 8)

		-- Item image placeholder
		local imageArea = Instance.new("Frame")
		imageArea.Name = "ImageArea"
		imageArea.Size = UDim2.new(1, -16, 0, 70)
		imageArea.Position = UDim2.new(0, 8, 0, 8)
		imageArea.BackgroundColor3 = Colors.SlotBg
		imageArea.Parent = card
		UIFramework.addCorner(imageArea, 6)

		if item.image ~= "" then
			UIFramework.createImage({
				image = item.image,
				size = UDim2.new(1, 0, 1, 0),
				cornerRadius = 6,
				parent = imageArea,
			})
		else
			-- Placeholder icon
			local placeholderIcon = Instance.new("TextLabel")
			placeholderIcon.Size = UDim2.new(1, 0, 1, 0)
			placeholderIcon.BackgroundTransparency = 1
			placeholderIcon.Text = "?"
			placeholderIcon.TextColor3 = Colors.TextMuted
			placeholderIcon.TextScaled = true
			placeholderIcon.Font = Enum.Font.GothamBold
			placeholderIcon.Parent = imageArea
		end

		-- Item name
		UI.createLabel({
			name = "Name",
			text = item.name,
			size = UDim2.new(1, -16, 0, 18),
			position = UDim2.new(0, 8, 0, 82),
			color = Colors.TextPrimary,
			font = Enum.Font.GothamMedium,
			minSize = 10, maxSize = 12,
			truncate = true,
			parent = card,
		})

		-- Buy button
		local buyBtn = UI.createButton({
			name = "BuyBtn",
			size = UDim2.new(1, -16, 0, 28),
			position = UDim2.new(0, 8, 1, -36),
			bgColor = CONFIG.ACCENT_COLOR,
			text = "R$ " .. item.price,
			textColor = Color3.new(1, 1, 1),
			cornerRadius = 6, minSize = 10, maxSize = 14,
			parent = card,
		})

		buyBtn.MouseButton1Click:Connect(function()
			Toast.info("Store coming soon!", 2)
		end)
	end

	-- Prepare popup animations
	UIFramework.preparePopup(menu)

	-- Register with MenuManager
	MenuManager.registerMenu({
		id = "storeMenu",
		frame = menu,
		layer = MenuManager.Layer.FLOATING_POPUP,
		onOpen = function()
			UIState.state.storeMenuOpen = true
		end,
		onClose = function()
			UIState.state.storeMenuOpen = false
		end,
	})

	-- Use MenuManager API
	local api = MenuManager.createAPI("storeMenu")
	StoreMenu.open = api.open
	StoreMenu.close = api.close
	StoreMenu.toggle = api.toggle
	StoreMenu.isOpen = api.isOpen
end

return StoreMenu
