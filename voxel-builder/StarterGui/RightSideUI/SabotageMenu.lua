--[[
	SabotageMenu - Sabotage/pranks menu with scene-based UI

	Loads pre-built SabotageMenu UI from DoneScreens folder and wires up logic.
	Features: sabotage item list with prices, cooldowns, and purchase actions.

	Framework Integration:
	- Uses SceneUI to load from DoneScreens/SabotageMenu
	- Uses MenuManager for registration and lifecycle
	- Uses UIFramework for animations and effects
	- Uses Focus Mode for immersive overlay

	Scene UI Structure (in StarterGui/DoneScreens/SabotageMenu):
	- SabotageMenu [Frame]
	  - Header [Frame]
	    - Title [TextLabel] - "Sabotage"
	    - CloseButton [ImageButton]
	  - Content [ScrollingFrame]
	    - Item_Template [Frame] - Hidden template
	    - Item_1, Item_2, etc. [Frame] - Cloned at runtime
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UIFramework = require(ReplicatedStorage.UIFramework.UIFramework)
local SceneUI = UIFramework.SceneUI
local MenuManager = UIFramework.MenuManager
local Toast = UIFramework.Toast
local Grid = UIFramework.Grid

local SabotageMenu = {}

-- UIState is passed during create()
local UIState = nil

-- Internal state
local state = {
	frame = nil,          -- Cloned SabotageMenu frame
	focusMode = nil,      -- Focus mode overlay
	content = nil,        -- ScrollingFrame for items
	template = nil,       -- Item card template
	cooldowns = {},       -- Cooldown tracking {[itemName] = timestamp}
}

-- Connections for cleanup
local connections = {}

-- ============================================================================
-- CONFIGURATION
-- ============================================================================
local CONFIG = {
	-- Scene UI name (in DoneScreens folder)
	SCENE_NAME = "SabotageMenu",

	-- Grid positioning (24 columns x 48 rows)
	GRID = {
		colSpan = 10,       -- Width in grid columns
		rowSpan = 26,       -- Height in grid rows
		topOffset = 8,      -- Offset from top in rows
	},

	-- Sabotage items (replace with actual data)
	ITEMS = {
		{
			name = "Lightning Strike",
			description = "Zap a random player!",
			icon = "⚡",
			price = 25,
			cooldown = 60,
			effectType = "instant"
		},
		{
			name = "Block Shuffle",
			description = "Shuffle blocks on a plot",
			icon = "🔀",
			price = 50,
			cooldown = 120,
			effectType = "plot"
		},
		{
			name = "Speed Drain",
			description = "Slow down a player",
			icon = "🐌",
			price = 30,
			cooldown = 90,
			effectType = "player"
		},
		{
			name = "Gravity Flip",
			description = "Flip someone's gravity",
			icon = "↕",
			price = 75,
			cooldown = 180,
			effectType = "player"
		},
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
			SabotageMenu.close()
		end)

		connections.closeEnter = closeButton.MouseEnter:Connect(function()
			UIFramework.smoothTween(closeButton, { ImageTransparency = 0.3 }, 0.15):Play()
		end)
		connections.closeLeave = closeButton.MouseLeave:Connect(function()
			UIFramework.smoothTween(closeButton, { ImageTransparency = 0 }, 0.15):Play()
		end)
	end

	-- Get content area and template
	state.content = state.frame:FindFirstChild("Content", true)
	if state.content then
		state.template = state.content:FindFirstChild("Item_Template")
	end
end

-- ============================================================================
-- COOLDOWN MANAGEMENT
-- ============================================================================
-- Check if item is on cooldown
local function isOnCooldown(itemName)
	local lastUsed = state.cooldowns[itemName]
	if not lastUsed then return false end

	local elapsed = tick() - lastUsed
	local item = nil
	for _, i in ipairs(CONFIG.ITEMS) do
		if i.name == itemName then
			item = i
			break
		end
	end

	if not item then return false end

	return elapsed < item.cooldown
end

-- Get remaining cooldown time
local function getRemainingCooldown(itemName)
	local lastUsed = state.cooldowns[itemName]
	if not lastUsed then return 0 end

	local item = nil
	for _, i in ipairs(CONFIG.ITEMS) do
		if i.name == itemName then
			item = i
			break
		end
	end

	if not item then return 0 end

	local elapsed = tick() - lastUsed
	local remaining = item.cooldown - elapsed

	return math.max(0, remaining)
end

-- ============================================================================
-- ITEM MANAGEMENT
-- ============================================================================
-- Populate items from template
function SabotageMenu.populateItems()
	-- Re-find content and template if needed (defensive)
	if not state.content and state.frame then
		state.content = state.frame:FindFirstChild("Content", true)
	end

	if not state.content then
		warn("[SabotageMenu] Content not found")
		return
	end

	-- Re-find template if it was lost
	if not state.template or not state.template.Parent then
		state.template = state.content:FindFirstChild("Item_Template")
	end

	if not state.template then
		warn("[SabotageMenu] Item_Template not found - please run SabotageMenuBuilder plugin")
		return
	end

	local Colors = UIState.Colors

	-- Collect items to destroy (don't modify while iterating)
	local toDestroy = {}
	for _, child in ipairs(state.content:GetChildren()) do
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
			warn("[SabotageMenu] Failed to clone template for item " .. i)
			continue
		end

		card.Name = "Item_" .. i
		card.Visible = true
		card.LayoutOrder = i
		card.BackgroundTransparency = 0.5  -- Reset transparency (template may be faded)
		card.Parent = state.content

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
			iconText.Text = itemData.icon or "!"
		end

		-- Update name
		local nameLabel = card:FindFirstChild("Name", true)
		if nameLabel then
			nameLabel.Text = itemData.name
		end

		-- Update description
		local descLabel = card:FindFirstChild("Description", true)
		if descLabel then
			descLabel.Text = itemData.description
		end

		-- Update cooldown
		local cooldownLabel = card:FindFirstChild("Cooldown", true)
		if cooldownLabel then
			cooldownLabel.Text = "Cooldown: " .. itemData.cooldown .. "s"
		end

		-- Update use button
		local useBtn = card:FindFirstChild("UseBtn", true)
		if useBtn then
			useBtn.Text = "R$ " .. itemData.price

			-- Wire button
			useBtn.MouseButton1Click:Connect(function()
				SabotageMenu.useSabotage(itemData)
			end)

			useBtn.MouseEnter:Connect(function()
				UIFramework.smoothTween(useBtn, { BackgroundTransparency = 0.2 }):Play()
			end)
			useBtn.MouseLeave:Connect(function()
				UIFramework.smoothTween(useBtn, { BackgroundTransparency = 0 }):Play()
			end)
		end
	end
end

-- Use a sabotage item
function SabotageMenu.useSabotage(itemData)
	-- Check cooldown
	if isOnCooldown(itemData.name) then
		local remaining = math.ceil(getRemainingCooldown(itemData.name))
		Toast.warning("Cooldown: " .. remaining .. "s remaining", 2)
		return
	end

	-- TODO: Add currency check here
	-- TODO: Add server call here to actually use the sabotage

	-- For now, just show a placeholder message
	Toast.info("Using " .. itemData.name .. "!", 2)

	-- Set cooldown
	state.cooldowns[itemData.name] = tick()

	-- Play sound
	if UIFramework.SoundManager then
		UIFramework.SoundManager.playButtonClick()
	end
end

-- ============================================================================
-- CREATE
-- ============================================================================
function SabotageMenu.create(uiState)
	UIState = uiState
	local ui = UIState.ui

	-- Check if scene UI exists
	if not SceneUI.exists(CONFIG.SCENE_NAME) then
		warn("[SabotageMenu] Scene UI '" .. CONFIG.SCENE_NAME .. "' not found in DoneScreens folder")
		warn("[SabotageMenu] Please run SabotageMenuBuilder plugin to generate the UI")
		return
	end

	-- Clone the scene UI
	state.frame = SceneUI.cloneAndHideOriginal(CONFIG.SCENE_NAME, ui.screenGui)
	if not state.frame then
		warn("[SabotageMenu] Failed to clone SabotageMenu")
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
	ui.sabotageMenu = state.frame
	UIFramework.registerComponent("SabotageMenu", state.frame)

	-- Wire up all UI elements
	wireUIElements()

	-- Populate items
	SabotageMenu.populateItems()

	-- Prepare popup animations
	UIFramework.preparePopup(state.frame)

	-- Listen for viewport changes (responsive)
	UIFramework.onViewportChanged("SabotageMenu", function()
		local newPos, newSize = Grid.gridTopCentered(CONFIG.GRID.colSpan, CONFIG.GRID.rowSpan, CONFIG.GRID.topOffset)
		state.frame.Position = newPos
		state.frame.Size = newSize
	end)

	-- Register with MenuManager
	MenuManager.registerMenu({
		id = "sabotageMenu",
		frame = state.frame,
		layer = MenuManager.Layer.FLOATING_POPUP,
		onOpen = function()
			UIState.state.sabotageMenuOpen = true

			if UIFramework.SoundManager then
				UIFramework.SoundManager.playPopupOpen()
			end

			if state.focusMode then
				state.focusMode.show()
			end

			-- Refresh items on open
			SabotageMenu.populateItems()
		end,
		onClose = function()
			UIState.state.sabotageMenuOpen = false

			if UIFramework.SoundManager then
				UIFramework.SoundManager.playPopupClose()
			end

			if state.focusMode then
				state.focusMode.hide()
			end
		end,
	})

	-- Use MenuManager API
	local api = MenuManager.createAPI("sabotageMenu")
	SabotageMenu.open = api.open
	SabotageMenu.close = api.close
	SabotageMenu.toggle = api.toggle
	SabotageMenu.isOpen = api.isOpen

	print("[SabotageMenu] Initialized with scene UI and framework integration")
end

-- ============================================================================
-- CLEANUP
-- ============================================================================
function SabotageMenu.cleanup()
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

return SabotageMenu
