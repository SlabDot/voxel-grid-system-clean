--[[
	AssetsMenu - Inventory/assets menu with scene-based UI

	Loads pre-built AssetsMenu UI from DoneScreens folder and wires up logic.
	Features: item grid, preview panel, equip/unequip actions.

	Framework Integration:
	- Uses SceneUI to load from DoneScreens/AssetsMenu
	- Uses MenuManager for registration and lifecycle
	- Uses UIFramework for animations and effects
	- Uses Focus Mode for immersive overlay

	Scene UI Structure (in StarterGui/DoneScreens/AssetsMenu):
	- AssetsMenu [Frame]
	  - Header [Frame]
	    - Title [TextLabel] - "Inventory"
	    - CloseButton [ImageButton]
	  - Content [Frame]
	    - GridArea [ScrollingFrame] - Item cards
	      - Item_Template [Frame] - Hidden template
	      - Item_1, Item_2, etc. [Frame] - Cloned at runtime
	    - PreviewArea [Frame] - Item preview
	      - PreviewImage [Frame]
	      - PreviewName [TextLabel]
	      - PreviewType [TextLabel]
	      - PreviewRarity [TextLabel]
	      - EquipBtn [TextButton]
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UIFramework = require(ReplicatedStorage.UIFramework.UIFramework)
local SceneUI = UIFramework.SceneUI
local MenuManager = UIFramework.MenuManager
local Toast = UIFramework.Toast
local Grid = UIFramework.Grid

local AssetsMenu = {}

-- UIState is passed during create()
local UIState = nil

-- Internal state
local state = {
	frame = nil,          -- Cloned AssetsMenu frame
	focusMode = nil,      -- Focus mode overlay
	gridArea = nil,       -- ScrollingFrame for items
	template = nil,       -- Item card template
	selectedIndex = nil,  -- Currently selected item index
}

-- Connections for cleanup
local connections = {}

-- ============================================================================
-- CONFIGURATION
-- ============================================================================
local CONFIG = {
	-- Scene UI name (in DoneScreens folder)
	SCENE_NAME = "AssetsMenu",

	-- Grid positioning (24 columns x 48 rows)
	GRID = {
		colSpan = 12,       -- Width in grid columns (wider for inventory)
		rowSpan = 30,       -- Height in grid rows
		topOffset = 6,      -- Offset from top in rows
	},

	-- Sample inventory items (replace with actual data)
	ITEMS = {
		{ name = "Rare Pickaxe", type = "Tool", rarity = "Rare", equipped = false, category = "Tools" },
		{ name = "Golden Helmet", type = "Hat", rarity = "Legendary", equipped = true, category = "Hats" },
		{ name = "Speed Boots", type = "Accessory", rarity = "Epic", equipped = false, category = "Accessories" },
		{ name = "Builder's Gloves", type = "Accessory", rarity = "Common", equipped = false, category = "Accessories" },
		{ name = "Diamond Sword", type = "Tool", rarity = "Legendary", equipped = false, category = "Tools" },
		{ name = "Mining Bag", type = "Accessory", rarity = "Rare", equipped = false, category = "Accessories" },
	},

	RARITY_COLORS = {
		Common = Color3.fromRGB(180, 180, 180),
		Rare = Color3.fromRGB(50, 150, 255),
		Epic = Color3.fromRGB(180, 50, 255),
		Legendary = Color3.fromRGB(255, 200, 50),
	},
}

-- ============================================================================
-- WIRE UI ELEMENTS
-- ============================================================================
local function wireUIElements()
	if not state.frame then return end

	local Colors = UIState.Colors

	-- Wire close button
	local closeButton = SceneUI.findByPath(state.frame, "Header.CloseButton")
	if closeButton then
		connections.closeClick = closeButton.MouseButton1Click:Connect(function()
			if UIFramework.SoundManager then
				UIFramework.SoundManager.playButtonClick()
			end
			AssetsMenu.close()
		end)

		connections.closeEnter = closeButton.MouseEnter:Connect(function()
			UIFramework.smoothTween(closeButton, { ImageTransparency = 0.3 }, 0.15):Play()
		end)
		connections.closeLeave = closeButton.MouseLeave:Connect(function()
			UIFramework.smoothTween(closeButton, { ImageTransparency = 0 }, 0.15):Play()
		end)
	end

	-- Get grid area and template
	state.gridArea = state.frame:FindFirstChild("GridArea", true)
	if state.gridArea then
		state.template = state.gridArea:FindFirstChild("Item_Template")
	end

	-- Wire equip button
	local equipBtn = state.frame:FindFirstChild("EquipBtn", true)
	if equipBtn then
		connections.equipClick = equipBtn.MouseButton1Click:Connect(function()
			if state.selectedIndex then
				AssetsMenu.toggleEquip(state.selectedIndex)
			end
		end)
	end
end

-- ============================================================================
-- ITEM MANAGEMENT
-- ============================================================================
-- Populate items from template
function AssetsMenu.populateItems()
	-- Re-find gridArea if needed (defensive)
	if not state.gridArea and state.frame then
		state.gridArea = state.frame:FindFirstChild("GridArea", true)
	end

	if not state.gridArea then
		warn("[AssetsMenu] GridArea not found")
		return
	end

	-- Re-find template if it was lost
	if not state.template or not state.template.Parent then
		state.template = state.gridArea:FindFirstChild("Item_Template")
	end

	if not state.template then
		warn("[AssetsMenu] Item_Template not found - please run AssetsMenuBuilder plugin")
		return
	end

	local Colors = UIState.Colors

	-- Collect items to destroy (don't modify while iterating)
	local toDestroy = {}
	for _, child in ipairs(state.gridArea:GetChildren()) do
		if child:IsA("Frame") and child.Name ~= "Item_Template" and child.Name:match("^Item_%d+$") then
			table.insert(toDestroy, child)
		end
	end

	-- Destroy collected items
	for _, item in ipairs(toDestroy) do
		item:Destroy()
	end

	-- Create items from template
	for i, itemData in ipairs(CONFIG.ITEMS) do
		local card = state.template:Clone()
		if not card then
			warn("[AssetsMenu] Failed to clone template for item " .. i)
			continue
		end

		card.Name = "Item_" .. i
		card.Visible = true
		card.LayoutOrder = i
		card.BackgroundTransparency = 0.5  -- Reset transparency (template may be faded)
		card.Parent = state.gridArea

		-- Reset all child transparencies (may have been affected by popup close animation)
		for _, descendant in ipairs(card:GetDescendants()) do
			if descendant:IsA("TextLabel") or descendant:IsA("TextButton") then
				descendant.TextTransparency = 0
				if descendant:IsA("TextButton") then
					descendant.BackgroundTransparency = 0
				end
			elseif descendant:IsA("Frame") then
				descendant.BackgroundTransparency = 0
			elseif descendant:IsA("ImageLabel") or descendant:IsA("ImageButton") then
				descendant.ImageTransparency = 0
			elseif descendant:IsA("UIStroke") then
				descendant.Transparency = 0
			end
		end

		-- Update icon
		local iconText = card:FindFirstChild("IconText", true)
		if iconText then
			iconText.Text = itemData.name:sub(1, 1)
			local rarityColor = CONFIG.RARITY_COLORS[itemData.rarity] or CONFIG.RARITY_COLORS.Common
			iconText.TextColor3 = rarityColor
		end

		-- Update border color
		local stroke = card:FindFirstChildOfClass("UIStroke")
		if stroke then
			local rarityColor = CONFIG.RARITY_COLORS[itemData.rarity] or CONFIG.RARITY_COLORS.Common
			stroke.Color = rarityColor
		end

		-- Show/hide equipped badge
		local equippedBadge = card:FindFirstChild("EquippedBadge", true)
		if equippedBadge then
			equippedBadge.Visible = itemData.equipped or false
		end

		-- Wire click area
		local clickArea = card:FindFirstChild("ClickArea")
		if clickArea then
			clickArea.MouseButton1Click:Connect(function()
				AssetsMenu.selectItem(i)
			end)

			clickArea.MouseEnter:Connect(function()
				UIFramework.smoothTween(card, { BackgroundTransparency = 0.3 }):Play()
			end)
			clickArea.MouseLeave:Connect(function()
				UIFramework.smoothTween(card, { BackgroundTransparency = 0.5 }):Play()
			end)
		end
	end
end

-- Select and preview an item
function AssetsMenu.selectItem(index)
	state.selectedIndex = index
	local item = CONFIG.ITEMS[index]

	if not item then return end

	-- Update preview name
	local previewName = state.frame:FindFirstChild("PreviewName", true)
	if previewName then
		previewName.Text = item.name
	end

	-- Update preview type
	local previewType = state.frame:FindFirstChild("PreviewType", true)
	if previewType then
		previewType.Text = "Type: " .. item.type
	end

	-- Update preview rarity
	local previewRarity = state.frame:FindFirstChild("PreviewRarity", true)
	if previewRarity then
		local rarityColor = CONFIG.RARITY_COLORS[item.rarity] or CONFIG.RARITY_COLORS.Common
		previewRarity.Text = item.rarity
		previewRarity.TextColor3 = rarityColor
	end

	-- Show/update equip button
	local equipBtn = state.frame:FindFirstChild("EquipBtn", true)
	if equipBtn then
		equipBtn.Visible = true
		equipBtn.Text = item.equipped and "Unequip" or "Equip"
	end

	if UIFramework.SoundManager then
		UIFramework.SoundManager.playButtonClick()
	end
end

-- Toggle equip status
function AssetsMenu.toggleEquip(index)
	local item = CONFIG.ITEMS[index]
	if not item then return end

	item.equipped = not item.equipped

	-- Refresh the grid to update equipped badge
	AssetsMenu.populateItems()

	-- Update preview
	AssetsMenu.selectItem(index)

	Toast.info(item.equipped and "Equipped!" or "Unequipped!", 1.5)
end

-- ============================================================================
-- CREATE
-- ============================================================================
function AssetsMenu.create(uiState)
	UIState = uiState
	local ui = UIState.ui

	-- Check if scene UI exists
	if not SceneUI.exists(CONFIG.SCENE_NAME) then
		warn("[AssetsMenu] Scene UI '" .. CONFIG.SCENE_NAME .. "' not found in DoneScreens folder")
		warn("[AssetsMenu] Please run AssetsMenuBuilder plugin to generate the UI")
		return
	end

	-- Clone the scene UI
	state.frame = SceneUI.cloneAndHideOriginal(CONFIG.SCENE_NAME, ui.screenGui)
	if not state.frame then
		warn("[AssetsMenu] Failed to clone AssetsMenu")
		return
	end

	-- Apply Grid positioning
	local position, size = Grid.gridTopCentered(CONFIG.GRID.colSpan, CONFIG.GRID.rowSpan, CONFIG.GRID.topOffset)
	state.frame.Position = position
	state.frame.Size = size
	state.frame.AnchorPoint = Vector2.new(0.5, 0)

	-- Create focus mode
	state.focusMode = UIFramework.createFocusMode(state.frame, ui.screenGui)

	-- Store reference
	ui.assetsMenu = state.frame
	UIFramework.registerComponent("AssetsMenu", state.frame)

	-- Wire up all UI elements
	wireUIElements()

	-- Populate items
	AssetsMenu.populateItems()

	-- Prepare popup animations
	UIFramework.preparePopup(state.frame)

	-- Listen for viewport changes (responsive)
	UIFramework.onViewportChanged("AssetsMenu", function()
		local newPos, newSize = Grid.gridTopCentered(CONFIG.GRID.colSpan, CONFIG.GRID.rowSpan, CONFIG.GRID.topOffset)
		state.frame.Position = newPos
		state.frame.Size = newSize
	end)

	-- Register with MenuManager
	MenuManager.registerMenu({
		id = "assetsMenu",
		frame = state.frame,
		layer = MenuManager.Layer.FLOATING_POPUP,
		onOpen = function()
			UIState.state.assetsMenuOpen = true

			if UIFramework.SoundManager then
				UIFramework.SoundManager.playPopupOpen()
			end

			if state.focusMode then
				state.focusMode.show()
			end

			-- Refresh items on open
			AssetsMenu.populateItems()
		end,
		onClose = function()
			UIState.state.assetsMenuOpen = false

			if UIFramework.SoundManager then
				UIFramework.SoundManager.playPopupClose()
			end

			if state.focusMode then
				state.focusMode.hide()
			end

			-- Reset selection
			state.selectedIndex = nil
		end,
	})

	-- Use MenuManager API
	local api = MenuManager.createAPI("assetsMenu")
	AssetsMenu.open = api.open
	AssetsMenu.close = api.close
	AssetsMenu.toggle = api.toggle
	AssetsMenu.isOpen = api.isOpen

	print("[AssetsMenu] Initialized with scene UI and framework integration")
end

-- ============================================================================
-- CLEANUP
-- ============================================================================
function AssetsMenu.cleanup()
	for name, conn in pairs(connections) do
		if conn and typeof(conn) == "RBXScriptConnection" then
			conn:Disconnect()
		end
	end
	connections = {}

	if state.focusMode then
		state.focusMode.destroy()
		state.focusMode = nil
	end
end

return AssetsMenu
