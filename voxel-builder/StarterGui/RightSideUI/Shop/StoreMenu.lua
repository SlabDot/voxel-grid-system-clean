--[[
	StoreMenu - Robux shop with scene-based UI

	Loads pre-built StoreMenu UI from DoneScreens folder and wires up logic.
	Updates existing item cards with purchase functionality.

	Framework Integration:
	- Uses SceneUI to load pre-built UI from DoneScreens
	- Uses Grid system for positioning (centered popup)
	- Uses UIFramework animations and sound effects
	- Uses Focus Mode for immersive overlay + zoom

	Scene UI Structure (in StarterGui/DoneScreens/StoreMenu):
	- StoreMenu [Frame]
	  - Header [Frame]
	    - Title [TextLabel]
	    - CloseButton [ImageButton]
	  - Content [ScrollingFrame]
	    - Item_1, Item_2, etc. [Frame] - Item cards (wired at runtime)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")

local UIFramework = require(ReplicatedStorage.UIFramework.UIFramework)
local SceneUI = UIFramework.SceneUI
local MenuManager = UIFramework.MenuManager
local Toast = UIFramework.Toast
local Grid = UIFramework.Grid

-- Load rewards config
local RewardsConfig = require(ReplicatedStorage:WaitForChild("BuildingConfig"):WaitForChild("RewardsConfig"))

-- Remotes (set during create)
local Remotes = nil
local PromptRobuxPurchase = nil
local BuyCurrencyItem = nil

local StoreMenu = {}

-- UIState is passed during create()
local UIState = nil

-- Internal state
local state = {
	frame = nil,         -- Cloned StoreMenu frame
	focusMode = nil,     -- Focus mode (background + zoom) from UIFramework
	content = nil,       -- ScrollingFrame for items
}

-- Connections for cleanup
local connections = {}

-- ============================================================================
-- CONFIGURATION
-- ============================================================================
local CONFIG = {
	-- Scene UI name (in DoneScreens folder)
	SCENE_NAME = "StoreMenu",

	-- Grid positioning (24 columns x 48 rows)
	GRID = {
		colSpan = 10,       -- Width in grid columns
		rowSpan = 28,       -- Height in grid rows
		topOffset = 8,      -- Offset from top in rows
	},
}

-- ============================================================================
-- PURCHASE HELPERS
-- ============================================================================
local function purchaseRobuxProduct(productId, productStringId)
	if productId and productId > 0 then
		-- Direct MarketplaceService prompt (real Robux purchase)
		local success, err = pcall(function()
			MarketplaceService:PromptProductPurchase(Players.LocalPlayer, productId)
		end)
		if not success then
			Toast.error("Purchase error", 2)
			warn("[StoreMenu] Purchase error:", err)
		end
	elseif productStringId then
		-- Use server remote (fake purchase for testing, or real when configured)
		if PromptRobuxPurchase then
			local success, message = PromptRobuxPurchase:InvokeServer(productStringId)
			if success then
				Toast.success(message or "Purchase successful!", 2)
			else
				Toast.error(message or "Purchase failed", 2)
			end
		else
			Toast.error("Server not ready", 2)
		end
	else
		Toast.info("Item not configured", 2)
	end
end

local function purchaseCurrencyItem(itemId)
	if not BuyCurrencyItem then
		Toast.error("Server not ready")
		return
	end

	local success, message = BuyCurrencyItem:InvokeServer(itemId)
	if success then
		Toast.success(message or "Purchase successful!")
	else
		Toast.error(message or "Purchase failed")
	end
end

-- ============================================================================
-- WIRE UI ELEMENTS
-- ============================================================================
local function wireUIElements()
	if not state.frame then return end

	-- Wire close button
	local closeButton = SceneUI.findByPath(state.frame, "Header.CloseButton")
	if closeButton then
		connections.closeClick = closeButton.MouseButton1Click:Connect(function()
			if UIFramework.SoundManager then
				UIFramework.SoundManager.playButtonClick()
			end
			StoreMenu.close()
		end)

		connections.closeEnter = closeButton.MouseEnter:Connect(function()
			UIFramework.smoothTween(closeButton, { ImageTransparency = 0.3 }, 0.15):Play()
		end)
		connections.closeLeave = closeButton.MouseLeave:Connect(function()
			UIFramework.smoothTween(closeButton, { ImageTransparency = 0 }, 0.15):Play()
		end)
	end

	-- Get content reference
	state.content = state.frame:FindFirstChild("Content", true)

	-- Wire all item cards
	if state.content then
		for _, item in ipairs(state.content:GetChildren()) do
			if item:IsA("Frame") and item.Name:match("^Item_") then
				local buyBtn = item:FindFirstChild("BuyBtn")
				if buyBtn and buyBtn:IsA("GuiButton") then
					-- Extract product ID from frame name (e.g., "Item_coins_500" -> "coins_500")
					local itemIdFromName = item.Name:match("^Item_(.+)$")

					-- Get attributes (set by builder plugin or config-based)
					local productId = buyBtn:GetAttribute("ProductId")
					local productStringId = buyBtn:GetAttribute("ProductStringId") or itemIdFromName
					local currencyItemId = buyBtn:GetAttribute("CurrencyItemId")

					if not buyBtn:GetAttribute("Wired") then
						buyBtn:SetAttribute("Wired", true)

						-- Hover effects
						buyBtn.MouseEnter:Connect(function()
							UIFramework.smoothTween(buyBtn, { BackgroundColor3 = Color3.fromRGB(0, 220, 140) }, 0.15):Play()
						end)
						buyBtn.MouseLeave:Connect(function()
							UIFramework.smoothTween(buyBtn, { BackgroundColor3 = Color3.fromRGB(0, 200, 120) }, 0.15):Play()
						end)

						-- Purchase logic
						buyBtn.MouseButton1Click:Connect(function()
							if UIFramework.SoundManager then
								UIFramework.SoundManager.playButtonClick()
							end

							if currencyItemId then
								-- In-game currency purchase
								purchaseCurrencyItem(currencyItemId)
							elseif productStringId then
								-- Robux purchase (uses fake purchase for now)
								purchaseRobuxProduct(productId, productStringId)
							else
								Toast.info("Item not configured", 2)
							end
						end)
					end
				end
			end
		end
	end
end

-- ============================================================================
-- ITEM TEMPLATE (cloned from scene UI or created as fallback)
-- ============================================================================
local itemTemplate = nil

local function getItemTemplate()
	if itemTemplate then return itemTemplate end

	-- Try to find an existing item in the content to use as template
	if state.content then
		for _, child in ipairs(state.content:GetChildren()) do
			if child:IsA("Frame") and child:FindFirstChild("BuyBtn") then
				itemTemplate = child:Clone()
				itemTemplate.Name = "ItemTemplate"
				print("[StoreMenu] Using existing item as template:", child.Name)
				return itemTemplate
			end
		end
	end

	-- Fallback: create a basic template
	print("[StoreMenu] Creating fallback item template")
	local card = Instance.new("Frame")
	card.Name = "ItemTemplate"
	card.Size = UDim2.new(1, -16, 0, 80)
	card.BackgroundColor3 = Color3.fromRGB(45, 45, 55)
	card.BorderSizePixel = 0

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = card

	local icon = Instance.new("TextLabel")
	icon.Name = "Icon"
	icon.Size = UDim2.new(0, 50, 0, 50)
	icon.Position = UDim2.new(0, 12, 0.5, 0)
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.BackgroundTransparency = 1
	icon.Text = "💰"
	icon.TextSize = 28
	icon.Font = Enum.Font.GothamBold
	icon.TextColor3 = Color3.fromRGB(255, 255, 255)
	icon.Parent = card

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "ItemName"
	nameLabel.Size = UDim2.new(0, 150, 0, 24)
	nameLabel.Position = UDim2.new(0, 70, 0, 12)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Text = "Item Name"
	nameLabel.TextSize = 14
	nameLabel.Font = Enum.Font.GothamBold
	nameLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	nameLabel.Parent = card

	local descLabel = Instance.new("TextLabel")
	descLabel.Name = "Description"
	descLabel.Size = UDim2.new(0, 150, 0, 20)
	descLabel.Position = UDim2.new(0, 70, 0, 36)
	descLabel.BackgroundTransparency = 1
	descLabel.Text = "Description"
	descLabel.TextSize = 11
	descLabel.Font = Enum.Font.Gotham
	descLabel.TextColor3 = Color3.fromRGB(180, 180, 180)
	descLabel.TextXAlignment = Enum.TextXAlignment.Left
	descLabel.TextTruncate = Enum.TextTruncate.AtEnd
	descLabel.Parent = card

	local buyBtn = Instance.new("TextButton")
	buyBtn.Name = "BuyBtn"
	buyBtn.Size = UDim2.new(0, 80, 0, 36)
	buyBtn.Position = UDim2.new(1, -92, 0.5, 0)
	buyBtn.AnchorPoint = Vector2.new(0, 0.5)
	buyBtn.BackgroundColor3 = Color3.fromRGB(0, 200, 120)
	buyBtn.BorderSizePixel = 0
	buyBtn.Font = Enum.Font.GothamBold
	buyBtn.TextSize = 12
	buyBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	buyBtn.Parent = card

	local btnCorner = Instance.new("UICorner")
	btnCorner.CornerRadius = UDim.new(0, 6)
	btnCorner.Parent = buyBtn

	itemTemplate = card
	return itemTemplate
end

-- ============================================================================
-- CREATE ITEM CARD (clone from template)
-- ============================================================================
local function createItemCard(config, isRobux)
	local template = getItemTemplate()
	local card = template:Clone()
	card.Name = "Item_" .. config.id

	-- Find and update elements (search recursively)
	local icon = card:FindFirstChild("Icon", true)
	local nameLabel = card:FindFirstChild("ItemName", true) or card:FindFirstChild("Name", true)
	local descLabel = card:FindFirstChild("Description", true) or card:FindFirstChild("Desc", true)
	local buyBtn = card:FindFirstChild("BuyBtn", true)

	-- Update icon
	if icon then
		if icon:IsA("TextLabel") then
			icon.Text = config.icon or "💰"
		elseif icon:IsA("ImageLabel") then
			-- Could set image here if needed
		end
	end

	-- Update name
	if nameLabel then
		nameLabel.Text = config.name or config.id
	end

	-- Update description
	if descLabel then
		descLabel.Text = config.description or ""
	end

	-- Update buy button
	if buyBtn then
		if isRobux then
			buyBtn.Text = "R$" .. (config.robux or 0)
			buyBtn:SetAttribute("ProductId", config.productId or 0)
			buyBtn:SetAttribute("ProductStringId", config.id)
			buyBtn:SetAttribute("IsRobux", true)
		else
			-- Currency item
			if config.diamonds and config.diamonds > 0 then
				buyBtn.Text = config.diamonds .. " 💎"
			elseif config.coins and config.coins > 0 then
				buyBtn.Text = config.coins .. " 🪙"
			else
				buyBtn.Text = "FREE"
			end
			buyBtn:SetAttribute("CurrencyItemId", config.id)
			buyBtn:SetAttribute("IsRobux", false)
		end
	end

	return card
end

-- ============================================================================
-- POPULATE ITEMS FROM CONFIG
-- ============================================================================
local function populateItemsFromConfig()
	if not state.content then return end

	-- Clear existing items (except UIListLayout and other non-item children)
	for _, child in ipairs(state.content:GetChildren()) do
		if child:IsA("Frame") and child.Name:match("^Item_") then
			child:Destroy()
		end
	end

	-- Add UIListLayout if not present
	if not state.content:FindFirstChildOfClass("UIListLayout") then
		local layout = Instance.new("UIListLayout")
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Padding = UDim.new(0, 8)
		layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		layout.Parent = state.content
	end

	-- Add UIPadding if not present
	if not state.content:FindFirstChildOfClass("UIPadding") then
		local padding = Instance.new("UIPadding")
		padding.PaddingTop = UDim.new(0, 8)
		padding.PaddingBottom = UDim.new(0, 8)
		padding.PaddingLeft = UDim.new(0, 8)
		padding.PaddingRight = UDim.new(0, 8)
		padding.Parent = state.content
	end

	-- Create Robux product items
	local layoutOrder = 0
	for _, product in ipairs(RewardsConfig.robuxProducts) do
		local card = createItemCard(product, true)
		card.LayoutOrder = layoutOrder
		card.Parent = state.content
		layoutOrder = layoutOrder + 1
	end

	-- Create currency item items
	for _, item in ipairs(RewardsConfig.currencyItems) do
		local card = createItemCard(item, false)
		card.LayoutOrder = layoutOrder
		card.Parent = state.content
		layoutOrder = layoutOrder + 1
	end

	-- Update canvas size
	local layout = state.content:FindFirstChildOfClass("UIListLayout")
	if layout then
		state.content.CanvasSize = UDim2.new(0, 0, 0, layout.AbsoluteContentSize.Y + 20)
	end

	print("[StoreMenu] Created", layoutOrder, "items from RewardsConfig")
end

-- ============================================================================
-- APPLY FRAMEWORK STYLING
-- ============================================================================
local function applyFrameworkStyling()
	if not state.frame then return end

	-- Position and size using grid system
	local position, size = Grid.gridTopCentered(CONFIG.GRID.colSpan, CONFIG.GRID.rowSpan, CONFIG.GRID.topOffset)
	state.frame.Position = position
	state.frame.Size = size
	state.frame.AnchorPoint = Vector2.new(0.5, 0)
end

-- ============================================================================
-- UPDATE LAYOUT (Responsive)
-- ============================================================================
local function updateLayout()
	if not state.frame then return end

	local position, size = Grid.gridTopCentered(CONFIG.GRID.colSpan, CONFIG.GRID.rowSpan, CONFIG.GRID.topOffset)
	state.frame.Position = position
	state.frame.Size = size
end

-- ============================================================================
-- CREATE FALLBACK UI (if scene UI doesn't exist)
-- ============================================================================
local function createFallbackUI(parent)
	local frame = Instance.new("Frame")
	frame.Name = "StoreMenu"
	frame.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
	frame.BorderSizePixel = 0
	frame.Visible = false
	frame.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = frame

	-- Header
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, 50)
	header.BackgroundColor3 = Color3.fromRGB(40, 40, 55)
	header.BorderSizePixel = 0
	header.Parent = frame

	local headerCorner = Instance.new("UICorner")
	headerCorner.CornerRadius = UDim.new(0, 12)
	headerCorner.Parent = header

	-- Title
	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Size = UDim2.new(1, -60, 1, 0)
	title.Position = UDim2.new(0, 16, 0, 0)
	title.BackgroundTransparency = 1
	title.Text = "🛒 Store"
	title.TextSize = 20
	title.Font = Enum.Font.GothamBold
	title.TextColor3 = Color3.fromRGB(255, 255, 255)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = header

	-- Close button
	local closeBtn = Instance.new("ImageButton")
	closeBtn.Name = "CloseButton"
	closeBtn.Size = UDim2.new(0, 30, 0, 30)
	closeBtn.Position = UDim2.new(1, -40, 0.5, 0)
	closeBtn.AnchorPoint = Vector2.new(0, 0.5)
	closeBtn.BackgroundTransparency = 1
	closeBtn.Image = "rbxassetid://7072725342"
	closeBtn.ImageColor3 = Color3.fromRGB(255, 255, 255)
	closeBtn.Parent = header

	-- Content scroll frame
	local content = Instance.new("ScrollingFrame")
	content.Name = "Content"
	content.Size = UDim2.new(1, -16, 1, -66)
	content.Position = UDim2.new(0, 8, 0, 58)
	content.BackgroundTransparency = 1
	content.BorderSizePixel = 0
	content.ScrollBarThickness = 4
	content.ScrollBarImageColor3 = Color3.fromRGB(100, 100, 100)
	content.CanvasSize = UDim2.new(0, 0, 0, 0)
	content.AutomaticCanvasSize = Enum.AutomaticSize.Y
	content.Parent = frame

	return frame
end

-- ============================================================================
-- CREATE
-- ============================================================================
function StoreMenu.create(uiState)
	UIState = uiState
	local ui = UIState.ui

	-- Setup remotes
	Remotes = ReplicatedStorage:WaitForChild("Remotes", 5)
	if Remotes then
		PromptRobuxPurchase = Remotes:FindFirstChild("PromptRobuxPurchase")
		BuyCurrencyItem = Remotes:FindFirstChild("BuyCurrencyItem")
	end

	-- Try to use scene UI, fallback to creating our own
	if SceneUI.exists(CONFIG.SCENE_NAME) then
		state.frame = SceneUI.cloneAndHideOriginal(CONFIG.SCENE_NAME, ui.screenGui)
	end

	-- Create fallback UI if scene doesn't exist or failed to clone
	if not state.frame then
		print("[StoreMenu] Creating fallback UI (no scene found)")
		state.frame = createFallbackUI(ui.screenGui)
	end

	-- Create focus mode
	state.focusMode = UIFramework.createFocusMode(state.frame, ui.screenGui)

	-- Store reference
	ui.storeMenu = state.frame
	UIFramework.registerComponent("StoreMenu", state.frame)

	-- Apply framework styling
	applyFrameworkStyling()

	-- Get content reference for populating items
	state.content = state.frame:FindFirstChild("Content", true)

	-- Populate items from config (creates items dynamically)
	populateItemsFromConfig()

	-- Wire up all UI elements (after populating so attributes are set)
	wireUIElements()

	-- Prepare popup animations
	UIFramework.preparePopup(state.frame)

	-- Listen for viewport changes
	UIFramework.onViewportChanged("StoreMenu", function()
		updateLayout()
	end)

	-- Register with MenuManager
	MenuManager.registerMenu({
		id = "storeMenu",
		frame = state.frame,
		layer = MenuManager.Layer.FLOATING_POPUP,
		onOpen = function()
			UIState.state.storeMenuOpen = true

			if UIFramework.SoundManager then
				UIFramework.SoundManager.playPopupOpen()
			end

			if state.focusMode then
				state.focusMode.show()
			end
		end,
		onClose = function()
			UIState.state.storeMenuOpen = false

			if UIFramework.SoundManager then
				UIFramework.SoundManager.playPopupClose()
			end

			if state.focusMode then
				state.focusMode.hide()
			end
		end,
	})

	-- Use MenuManager API
	local api = MenuManager.createAPI("storeMenu")
	StoreMenu.open = api.open
	StoreMenu.close = api.close
	StoreMenu.toggle = api.toggle
	StoreMenu.isOpen = api.isOpen

	print("[StoreMenu] Initialized with scene UI and framework integration")
end

-- ============================================================================
-- CLEANUP
-- ============================================================================
function StoreMenu.cleanup()
	for name, conn in pairs(connections) do
		if conn and typeof(conn) == "RBXScriptConnection" then
			conn:Disconnect()
		end
	end
	connections = {}

	UIFramework.offViewportChanged("StoreMenu")

	if state.focusMode then
		state.focusMode.destroy()
		state.focusMode = nil
	end
end

return StoreMenu
