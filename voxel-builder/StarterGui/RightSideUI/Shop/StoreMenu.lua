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
		-- Direct MarketplaceService prompt
		local success, err = pcall(function()
			MarketplaceService:PromptProductPurchase(Players.LocalPlayer, productId)
		end)
		if not success then
			Toast.error("Purchase error", 2)
			warn("[StoreMenu] Purchase error:", err)
		end
	elseif productStringId and PromptRobuxPurchase then
		-- Use server remote (for products without real IDs yet)
		local success, message = PromptRobuxPurchase:InvokeServer(productStringId)
		if not success then
			Toast.error(message or "Purchase failed", 2)
		end
	else
		Toast.info("Store coming soon!", 2)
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
					-- Get attributes (set by builder plugin or config-based)
					local productId = buyBtn:GetAttribute("ProductId")
					local productStringId = buyBtn:GetAttribute("ProductStringId")
					local currencyItemId = buyBtn:GetAttribute("CurrencyItemId")
					local isRobux = buyBtn:GetAttribute("IsRobux") ~= false -- Default to Robux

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
							else
								-- Robux purchase
								purchaseRobuxProduct(productId, productStringId)
							end
						end)
					end
				end
			end
		end
	end
end

-- ============================================================================
-- POPULATE ITEMS FROM CONFIG
-- ============================================================================
local function populateItemsFromConfig()
	if not state.content then return end

	-- This function updates existing item cards with data from RewardsConfig
	-- Items should have Name attributes matching the product/item IDs

	-- Update Robux product items
	for _, product in ipairs(RewardsConfig.robuxProducts) do
		local itemFrame = state.content:FindFirstChild("Item_" .. product.id)
		if itemFrame then
			-- Update labels
			local nameLabel = itemFrame:FindFirstChild("ItemName", true) or itemFrame:FindFirstChild("Name", true)
			local descLabel = itemFrame:FindFirstChild("Description", true) or itemFrame:FindFirstChild("Desc", true)
			local priceLabel = itemFrame:FindFirstChild("Price", true)
			local buyBtn = itemFrame:FindFirstChild("BuyBtn")

			if nameLabel then nameLabel.Text = product.name end
			if descLabel then descLabel.Text = product.description or "" end
			if priceLabel then priceLabel.Text = "R$" .. (product.robux or 0) end

			if buyBtn then
				buyBtn:SetAttribute("ProductId", product.productId)
				buyBtn:SetAttribute("ProductStringId", product.id)
				buyBtn:SetAttribute("IsRobux", true)
			end
		end
	end

	-- Update currency item items
	for _, item in ipairs(RewardsConfig.currencyItems) do
		local itemFrame = state.content:FindFirstChild("Item_" .. item.id)
		if itemFrame then
			local nameLabel = itemFrame:FindFirstChild("ItemName", true) or itemFrame:FindFirstChild("Name", true)
			local descLabel = itemFrame:FindFirstChild("Description", true) or itemFrame:FindFirstChild("Desc", true)
			local priceLabel = itemFrame:FindFirstChild("Price", true)
			local buyBtn = itemFrame:FindFirstChild("BuyBtn")

			if nameLabel then nameLabel.Text = item.name end
			if descLabel then descLabel.Text = item.description or "" end

			-- Format price (coins or diamonds)
			if priceLabel then
				if item.diamonds and item.diamonds > 0 then
					priceLabel.Text = item.diamonds .. " gems"
				elseif item.coins and item.coins > 0 then
					priceLabel.Text = item.coins .. " coins"
				end
			end

			if buyBtn then
				buyBtn:SetAttribute("CurrencyItemId", item.id)
				buyBtn:SetAttribute("IsRobux", false)
			end
		end
	end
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

	-- Check if scene UI exists
	if not SceneUI.exists(CONFIG.SCENE_NAME) then
		warn("[StoreMenu] Scene UI '" .. CONFIG.SCENE_NAME .. "' not found in DoneScreens folder")
		warn("[StoreMenu] Please run the StoreMenuBuilder plugin to generate the UI")
		return
	end

	-- Clone the scene UI
	state.frame = SceneUI.cloneAndHideOriginal(CONFIG.SCENE_NAME, ui.screenGui)
	if not state.frame then
		warn("[StoreMenu] Failed to clone StoreMenu")
		return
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

	-- Populate items from config (updates labels/attributes)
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
