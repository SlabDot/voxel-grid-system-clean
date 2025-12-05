--[[
	AssetsMenu - Inventory/assets placeholder

	Based on UI design - shows owned items with preview and equip.
	Easy to customize with background images and custom assets.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UIFramework = require(ReplicatedStorage.UIFramework.UIFramework)
local MenuManager = UIFramework.MenuManager
local UI = UIFramework.UIComponents
local Toast = UIFramework.Toast

local AssetsMenu = {}

-- UIState is passed during create()
local UIState = nil

-- ============================================================================
-- CONFIGURATION (Easy to customize)
-- ============================================================================
local CONFIG = {
	-- Menu dimensions
	MENU_WIDTH = 500,
	MENU_HEIGHT = 450,

	-- Custom assets (replace with your rbxassetid)
	BACKGROUND_IMAGE = "",  -- "rbxassetid://xxx" for custom background

	-- Colors
	HEADER_COLOR = Color3.fromRGB(100, 80, 180),  -- Purple
	ACCENT_COLOR = Color3.fromRGB(140, 120, 220),
	EQUIP_COLOR = Color3.fromRGB(0, 200, 100),

	-- Placeholder items (replace with actual inventory)
	ITEMS = {
		{ name = "Rare Pickaxe", type = "Tool", rarity = "Rare", equipped = false, image = "" },
		{ name = "Golden Helmet", type = "Hat", rarity = "Legendary", equipped = true, image = "" },
		{ name = "Speed Boots", type = "Accessory", rarity = "Epic", equipped = false, image = "" },
		{ name = "Builder's Gloves", type = "Accessory", rarity = "Common", equipped = false, image = "" },
		{ name = "Diamond Sword", type = "Tool", rarity = "Legendary", equipped = false, image = "" },
		{ name = "Mining Bag", type = "Accessory", rarity = "Rare", equipped = false, image = "" },
	},

	RARITY_COLORS = {
		Common = Color3.fromRGB(180, 180, 180),
		Rare = Color3.fromRGB(50, 150, 255),
		Epic = Color3.fromRGB(180, 50, 255),
		Legendary = Color3.fromRGB(255, 200, 50),
	},
}

-- Currently selected item
local selectedIndex = nil

-- ============================================================================
-- CREATE
-- ============================================================================
function AssetsMenu.create(uiState)
	UIState = uiState
	local Colors = UIState.Colors
	local ui = UIState.ui

	-- Main popup frame
	local menu = Instance.new("Frame")
	menu.Name = "AssetsMenu"
	menu.Size = UDim2.new(0, CONFIG.MENU_WIDTH, 0, CONFIG.MENU_HEIGHT)
	menu.Position = UDim2.new(0.5, 0, 0.5, 0)
	menu.AnchorPoint = Vector2.new(0.5, 0.5)
	menu.BackgroundColor3 = Colors.Background
	menu.BackgroundTransparency = 0.05
	menu.Visible = false
	menu.Parent = ui.screenGui

	UIFramework.addCorner(menu, 12)
	UIFramework.addStroke(menu, Colors.SlotBorder, 2)

	ui.assetsMenu = menu
	UIFramework.registerComponent("AssetsMenu", menu)

	-- Optional background image
	if CONFIG.BACKGROUND_IMAGE ~= "" then
		UIFramework.createBackgroundImage(menu, CONFIG.BACKGROUND_IMAGE, 0.3)
	end

	-- Header (using UIFramework helper - replaces ~60 lines)
	UIFramework.createPopupHeader({
		title = "Inventory",
		icon = "A",
		headerColor = CONFIG.HEADER_COLOR,
		onClose = function() AssetsMenu.close() end,
		parent = menu,
	})

	-- Two-panel layout: grid left, preview right
	-- Item grid (left side)
	local gridArea = Instance.new("ScrollingFrame")
	gridArea.Name = "GridArea"
	gridArea.Size = UDim2.new(0.55, -18, 1, -70)
	gridArea.Position = UDim2.new(0, 12, 0, 58)
	gridArea.BackgroundColor3 = Colors.Panel
	gridArea.BackgroundTransparency = 0.5
	gridArea.ScrollBarThickness = 4
	gridArea.ScrollBarImageColor3 = Colors.SlotBorder
	gridArea.AutomaticCanvasSize = Enum.AutomaticSize.Y
	gridArea.BorderSizePixel = 0
	gridArea.Parent = menu
	UIFramework.addCorner(gridArea, 8)

	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0, 80, 0, 80)
	grid.CellPadding = UDim2.new(0, 6, 0, 6)
	grid.HorizontalAlignment = Enum.HorizontalAlignment.Left
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = gridArea

	local gridPadding = Instance.new("UIPadding")
	gridPadding.PaddingTop = UDim.new(0, 6)
	gridPadding.PaddingBottom = UDim.new(0, 6)
	gridPadding.PaddingLeft = UDim.new(0, 6)
	gridPadding.PaddingRight = UDim.new(0, 6)
	gridPadding.Parent = gridArea

	-- Preview panel (right side)
	local previewArea = Instance.new("Frame")
	previewArea.Name = "PreviewArea"
	previewArea.Size = UDim2.new(0.45, -18, 1, -70)
	previewArea.Position = UDim2.new(0.55, 6, 0, 58)
	previewArea.BackgroundColor3 = Colors.Panel
	previewArea.BackgroundTransparency = 0.5
	previewArea.Parent = menu
	UIFramework.addCorner(previewArea, 8)

	-- Preview image
	local previewImage = Instance.new("Frame")
	previewImage.Name = "PreviewImage"
	previewImage.Size = UDim2.new(1, -20, 0, 150)
	previewImage.Position = UDim2.new(0, 10, 0, 10)
	previewImage.BackgroundColor3 = Colors.SlotBg
	previewImage.Parent = previewArea
	UIFramework.addCorner(previewImage, 8)

	local previewIcon = Instance.new("TextLabel")
	previewIcon.Name = "Icon"
	previewIcon.Size = UDim2.new(1, 0, 1, 0)
	previewIcon.BackgroundTransparency = 1
	previewIcon.Text = "?"
	previewIcon.TextColor3 = Colors.TextMuted
	previewIcon.TextScaled = true
	previewIcon.Font = Enum.Font.GothamBold
	previewIcon.Parent = previewImage

	-- Preview info
	local previewName = UI.createLabel({
		name = "PreviewName",
		text = "Select an item",
		size = UDim2.new(1, -20, 0, 24),
		position = UDim2.new(0, 10, 0, 170),
		color = Colors.TextPrimary,
		font = Enum.Font.GothamBold,
		minSize = 14, maxSize = 18,
		parent = previewArea,
	})
	ui.assetPreviewName = previewName

	local previewType = UI.createLabel({
		name = "PreviewType",
		text = "",
		size = UDim2.new(1, -20, 0, 18),
		position = UDim2.new(0, 10, 0, 198),
		color = Colors.TextMuted,
		font = Enum.Font.Gotham,
		minSize = 10, maxSize = 12,
		parent = previewArea,
	})
	ui.assetPreviewType = previewType

	local previewRarity = UI.createLabel({
		name = "PreviewRarity",
		text = "",
		size = UDim2.new(1, -20, 0, 18),
		position = UDim2.new(0, 10, 0, 220),
		color = Colors.TextMuted,
		font = Enum.Font.GothamMedium,
		minSize = 10, maxSize = 12,
		parent = previewArea,
	})
	ui.assetPreviewRarity = previewRarity

	-- Equip button
	local equipBtn = UI.createButton({
		name = "EquipBtn",
		size = UDim2.new(1, -20, 0, 40),
		position = UDim2.new(0, 10, 1, -55),
		bgColor = CONFIG.EQUIP_COLOR,
		text = "Equip",
		textColor = Color3.new(1, 1, 1),
		cornerRadius = 8, minSize = 13, maxSize = 16,
		parent = previewArea,
	})
	equipBtn.Visible = false
	ui.assetEquipBtn = equipBtn

	equipBtn.MouseButton1Click:Connect(function()
		if selectedIndex then
			Toast.info("Inventory coming soon!", 2)
		end
	end)

	-- Create item cards
	ui.assetItemCards = {}
	for i, item in ipairs(CONFIG.ITEMS) do
		local card = Instance.new("Frame")
		card.Name = "Item_" .. i
		card.BackgroundColor3 = Colors.SlotBg
		card.LayoutOrder = i
		card.Parent = gridArea

		UIFramework.addCorner(card, 6)

		-- Rarity border
		local rarityColor = CONFIG.RARITY_COLORS[item.rarity] or CONFIG.RARITY_COLORS.Common
		UIFramework.addStroke(card, rarityColor, 2)

		-- Item icon placeholder
		local iconArea = Instance.new("Frame")
		iconArea.Size = UDim2.new(1, -12, 0, 50)
		iconArea.Position = UDim2.new(0, 6, 0, 6)
		iconArea.BackgroundColor3 = Colors.Panel
		iconArea.Parent = card
		UIFramework.addCorner(iconArea, 4)

		local itemIcon = Instance.new("TextLabel")
		itemIcon.Size = UDim2.new(1, 0, 1, 0)
		itemIcon.BackgroundTransparency = 1
		itemIcon.Text = item.name:sub(1, 1)
		itemIcon.TextColor3 = rarityColor
		itemIcon.TextScaled = true
		itemIcon.Font = Enum.Font.GothamBold
		itemIcon.Parent = iconArea

		-- Equipped indicator
		if item.equipped then
			local equippedBadge = Instance.new("Frame")
			equippedBadge.Size = UDim2.new(0, 16, 0, 16)
			equippedBadge.Position = UDim2.new(1, -4, 0, 4)
			equippedBadge.AnchorPoint = Vector2.new(1, 0)
			equippedBadge.BackgroundColor3 = CONFIG.EQUIP_COLOR
			equippedBadge.Parent = card
			UIFramework.addCorner(equippedBadge, 8)
		end

		-- Click area
		local clickArea = Instance.new("TextButton")
		clickArea.Size = UDim2.new(1, 0, 1, 0)
		clickArea.BackgroundTransparency = 1
		clickArea.Text = ""
		clickArea.Parent = card

		clickArea.MouseButton1Click:Connect(function()
			AssetsMenu.selectItem(i)
		end)

		-- Hover effects
		clickArea.MouseEnter:Connect(function()
			UIFramework.smoothTween(card, { BackgroundColor3 = Colors.SlotHover }):Play()
		end)
		clickArea.MouseLeave:Connect(function()
			UIFramework.smoothTween(card, { BackgroundColor3 = Colors.SlotBg }):Play()
		end)

		ui.assetItemCards[i] = card
	end

	-- Prepare popup animations
	UIFramework.preparePopup(menu)

	-- Register with MenuManager
	MenuManager.registerMenu({
		id = "assetsMenu",
		frame = menu,
		layer = MenuManager.Layer.FLOATING_POPUP,
		onOpen = function()
			UIState.state.assetsMenuOpen = true
		end,
		onClose = function()
			UIState.state.assetsMenuOpen = false
			selectedIndex = nil
		end,
	})

	-- Use MenuManager API
	local api = MenuManager.createAPI("assetsMenu")
	AssetsMenu.open = api.open
	AssetsMenu.close = api.close
	AssetsMenu.toggle = api.toggle
	AssetsMenu.isOpen = api.isOpen
end

-- Select and preview an item
function AssetsMenu.selectItem(index)
	local ui = UIState.ui
	selectedIndex = index
	local item = CONFIG.ITEMS[index]

	if not item then return end

	-- Update preview
	if ui.assetPreviewName then
		ui.assetPreviewName.Text = item.name
	end
	if ui.assetPreviewType then
		ui.assetPreviewType.Text = "Type: " .. item.type
	end
	if ui.assetPreviewRarity then
		local rarityColor = CONFIG.RARITY_COLORS[item.rarity] or CONFIG.RARITY_COLORS.Common
		ui.assetPreviewRarity.Text = item.rarity
		ui.assetPreviewRarity.TextColor3 = rarityColor
	end

	-- Show/update equip button
	if ui.assetEquipBtn then
		ui.assetEquipBtn.Visible = true
		ui.assetEquipBtn.Text = item.equipped and "Unequip" or "Equip"
	end
end

return AssetsMenu
