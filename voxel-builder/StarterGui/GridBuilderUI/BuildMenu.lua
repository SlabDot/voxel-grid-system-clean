--[[
	BuildMenu - Block selection menu with categories and grid

	Loads pre-built BuildMenu UI from DoneScreens folder and wires up logic.
	Features: category tabs, block grid with search, 3D previews.

	Framework Integration:
	- Uses SceneUI to load from DoneScreens/BuildMenu
	- Uses MenuManager for registration and lifecycle
	- Uses UIFramework for animations and effects

	Scene UI Structure (in StarterGui/DoneScreens/BuildMenu):
	- BuildMenu [Frame]
	  - Header [Frame]
	    - Title [TextLabel] - "Index"
	    - CloseButton [ImageButton]
	  - Categories [Frame]
	    - CategoriesTitle [TextLabel] - "Types"
	    - CatContainer [ScrollingFrame]
	      - Category_Template [TextButton] - Hidden template
	  - BlockGrid [Frame]
	    - GridTitle [TextLabel]
	    - SearchBox [TextBox]
	    - GridScroll [ScrollingFrame]
	      - Block_Template [Frame] - Hidden template
	  - Legend [TextLabel]
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UIFramework = require(ReplicatedStorage.UIFramework.UIFramework)
local SceneUI = UIFramework.SceneUI
local MenuManager = UIFramework.MenuManager
local Grid = UIFramework.Grid
local UI = UIFramework.UIComponents
local UIState = require(script.Parent.UIState)
local UIHelpers = require(script.Parent.UIHelpers)

local BuildMenu = {}
BuildMenu.onBlockSelected = nil  -- Set by init.lua

-- Internal state
local state = {
	frame = nil,          -- Cloned BuildMenu frame
	catContainer = nil,   -- Category scroll container
	catTemplate = nil,    -- Category button template
	gridScroll = nil,     -- Block grid scroll
	blockTemplate = nil,  -- Block card template
	gridTitle = nil,      -- Grid title label
	searchBox = nil,      -- Search text box
	categoryButtons = {}, -- Map of categoryId -> button
	blockCards = {},      -- Cache: templateName -> card (for reuse)
	activeCards = {},     -- Currently visible cards
}

-- Connections for cleanup
local connections = {}

-- ============================================================================
-- CONFIGURATION
-- ============================================================================
local CONFIG = {
	-- Scene UI name (in DoneScreens folder)
	SCENE_NAME = "BuildMenu",

	-- Grid positioning (24 columns x 48 rows)
	GRID = {
		colSpan = 20,       -- Width in grid columns (bigger)
		rowSpan = 34,       -- Height in grid rows (bigger)
		bottomOffset = 10,  -- Offset from bottom in rows
	},
}

-- ============================================================================
-- SELECTION HIGHLIGHT
-- ============================================================================
local function updateBlockCardSelection(card, isSelected)
	local stroke = card:FindFirstChild("SelectionStroke")
	if stroke then
		stroke.Transparency = isSelected and 0 or 1
	end
end

local function clearBlockSelection()
	local uiState = UIState.state
	if uiState.selectedBlockCard then
		updateBlockCardSelection(uiState.selectedBlockCard, false)
		uiState.selectedBlockCard = nil
	end
end

local function selectBlockCard(card)
	local uiState = UIState.state
	clearBlockSelection()
	uiState.selectedBlockCard = card
	updateBlockCardSelection(card, true)
end

-- ============================================================================
-- HELPERS
-- ============================================================================
local function collectBlocks(filterFn)
	local blocks = {}
	local blocksFolder = ReplicatedStorage:FindFirstChild("Blocks")
	if not blocksFolder then return blocks end

	for _, catFolder in ipairs(blocksFolder:GetChildren()) do
		if catFolder:IsA("Folder") then
			for _, obj in ipairs(catFolder:GetChildren()) do
				local info = {
					displayName = obj:GetAttribute("DisplayName") or obj.Name,
					price = obj:GetAttribute("Price") or 0,
					category = catFolder.Name,
				}
				if filterFn(obj, info, catFolder.Name) then
					table.insert(blocks, {template = obj, info = info})
				end
			end
		end
	end

	table.sort(blocks, function(a, b)
		return (a.info.displayName or "") < (b.info.displayName or "")
	end)
	return blocks
end

-- Create or get cached card for a block template
local function getOrCreateCard(data, index)
	local TweenService = game:GetService("TweenService")
	local templateName = data.template.Name
	local uiState = UIState.state

	-- Check cache first
	if state.blockCards[templateName] then
		local card = state.blockCards[templateName]
		card.LayoutOrder = index
		card.Visible = true
		card.Parent = state.gridScroll

		-- Cancel any running tweens by creating instant tween to reset state
		local instantTween = TweenService:Create(card, TweenInfo.new(0), {
			BackgroundTransparency = 0
		})
		instantTween:Play()

		-- Reset ClickArea (ensure no gray effect)
		local clickArea = card:FindFirstChild("ClickArea", true)
		if clickArea then
			clickArea.BackgroundTransparency = 1
			clickArea.AutoButtonColor = false
		end

		return card
	end

	-- Re-find template if needed
	if not state.blockTemplate or not state.blockTemplate.Parent then
		state.blockTemplate = state.gridScroll:FindFirstChild("Block_Template")
	end

	if not state.blockTemplate then
		warn("[BuildMenu] Block_Template not found")
		return nil
	end

	-- Create new card
	local card = state.blockTemplate:Clone()
	if not card then return nil end

	card.Name = "Block_" .. templateName
	card.Visible = true
	card.LayoutOrder = index
	card.BackgroundTransparency = 0
	card.Parent = state.gridScroll

	-- Update block name
	local nameLabel = card:FindFirstChild("BlockName", true)
	if nameLabel then
		nameLabel.Text = data.info.displayName
	end

	-- Update price
	local priceLabel = card:FindFirstChild("PriceLabel", true)
	if priceLabel then
		priceLabel.Text = data.info.price > 0 and "$" .. data.info.price or ""
	end

	-- Update interactable icon
	local interactableIcon = card:FindFirstChild("InteractableIcon", true)
	if interactableIcon then
		local isInteractable = data.template:GetAttribute("Interactable")
		interactableIcon.Visible = isInteractable or false
	end

	-- Create 3D preview (only once per card)
	local previewArea = card:FindFirstChild("PreviewArea")
	if previewArea then
		UIHelpers.create3DPreview(data.template, previewArea, UDim2.new(1, 0, 1, 0))
	end

	-- Wire click area (only once per card)
	local clickArea = card:FindFirstChild("ClickArea", true)
	if clickArea then
		-- Disable Roblox's automatic button darkening effect
		clickArea.AutoButtonColor = false

		clickArea.MouseButton1Click:Connect(function()
			selectBlockCard(card)
			BuildMenu.selectBlock(data.template)
		end)

		clickArea.MouseEnter:Connect(function()
			UIFramework.smoothTween(card, { BackgroundTransparency = 0.2 }):Play()
		end)
		clickArea.MouseLeave:Connect(function()
			UIFramework.smoothTween(card, { BackgroundTransparency = 0 }):Play()
		end)
	end

	-- Cache the card
	state.blockCards[templateName] = card
	return card
end

local function displayBlocks(blocks)
	local Colors = UIState.Colors
	local uiState = UIState.state

	-- Clear selection reference
	uiState.selectedBlockCard = nil

	if not state.gridScroll then return end

	-- Hide all currently active cards (don't destroy - just hide for reuse)
	for _, card in pairs(state.activeCards) do
		card.Visible = false
		card.Parent = nil  -- Remove from layout but keep in cache
	end
	state.activeCards = {}

	-- Show cards for current blocks
	for i, data in ipairs(blocks) do
		local card = getOrCreateCard(data, i)
		if card then
			state.activeCards[data.template.Name] = card

			-- Update selection highlight
			if uiState.selectedBlock and uiState.selectedBlock.Name == data.template.Name then
				uiState.selectedBlockCard = card
				updateBlockCardSelection(card, true)
			else
				updateBlockCardSelection(card, false)
			end
		end
	end
end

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
			BuildMenu.close()
		end)

		connections.closeEnter = closeButton.MouseEnter:Connect(function()
			UIFramework.smoothTween(closeButton, { ImageTransparency = 0.3 }, 0.15):Play()
		end)
		connections.closeLeave = closeButton.MouseLeave:Connect(function()
			UIFramework.smoothTween(closeButton, { ImageTransparency = 0 }, 0.15):Play()
		end)
	end

	-- Get category container and template
	local categories = state.frame:FindFirstChild("Categories", true)
	if categories then
		state.catContainer = categories:FindFirstChild("CatContainer", true)
		if state.catContainer then
			state.catTemplate = state.catContainer:FindFirstChild("Category_Template")
		end
	end

	-- Get grid elements
	local blockGrid = state.frame:FindFirstChild("BlockGrid", true)
	if blockGrid then
		state.gridTitle = blockGrid:FindFirstChild("GridTitle", true)
		state.searchBox = blockGrid:FindFirstChild("SearchBox", true)
		state.gridScroll = blockGrid:FindFirstChild("GridScroll", true)

		if state.gridScroll then
			state.blockTemplate = state.gridScroll:FindFirstChild("Block_Template")
		end
	end

	-- Wire search box
	if state.searchBox then
		connections.searchBox = state.searchBox:GetPropertyChangedSignal("Text"):Connect(function()
			BuildMenu.performSearch(state.searchBox.Text)
		end)
	end
end

-- ============================================================================
-- POPULATE CATEGORIES
-- ============================================================================
function BuildMenu.populateCategories()
	if not state.catContainer then return end

	local Colors = UIState.Colors
	local BuildingConfig = UIState.BuildingConfig
	local uiState = UIState.state

	-- Re-find template if lost
	if not state.catTemplate or not state.catTemplate.Parent then
		state.catTemplate = state.catContainer:FindFirstChild("Category_Template")
	end

	if not state.catTemplate then
		warn("[BuildMenu] Category_Template not found - please run BuildMenuBuilder plugin")
		return
	end

	-- Collect existing to destroy
	local toDestroy = {}
	for _, child in ipairs(state.catContainer:GetChildren()) do
		if child:IsA("TextButton") and child.Name ~= "Category_Template" then
			table.insert(toDestroy, child)
		end
	end

	for _, item in ipairs(toDestroy) do
		item:Destroy()
	end

	state.categoryButtons = {}

	if not BuildingConfig then return end

	for _, cat in ipairs(BuildingConfig.getSortedCategories()) do
		local isSelected = uiState.selectedCategory == cat.id

		local btn = state.catTemplate:Clone()
		if not btn then continue end

		btn.Name = cat.id
		btn.Visible = true
		btn.Text = cat.name
		btn.BackgroundColor3 = cat.color
		btn.TextColor3 = isSelected and Colors.Background or Colors.TextPrimary
		btn.BackgroundTransparency = isSelected and 0 or 0.7
		btn.LayoutOrder = cat.order
		btn.Parent = state.catContainer

		state.categoryButtons[cat.id] = btn

		btn.MouseButton1Click:Connect(function()
			BuildMenu.selectCategory(cat.id)
		end)

		btn.MouseEnter:Connect(function()
			if uiState.selectedCategory ~= cat.id then
				UIFramework.smoothTween(btn, { BackgroundTransparency = 0.4 }):Play()
			end
		end)

		btn.MouseLeave:Connect(function()
			if uiState.selectedCategory ~= cat.id then
				UIFramework.smoothTween(btn, { BackgroundTransparency = 0.7 }):Play()
			end
		end)
	end
end

-- Reset all active card visual states (fixes transparency after close animation)
function BuildMenu.resetCardVisuals()
	for _, card in pairs(state.activeCards) do
		if card and card.Parent then
			-- Reset card background (close animation sets it to 1)
			card.BackgroundTransparency = 0

			-- Reset ClickArea
			local clickArea = card:FindFirstChild("ClickArea", true)
			if clickArea then
				clickArea.BackgroundTransparency = 1
				clickArea.AutoButtonColor = false
			end

			-- Reset PreviewArea and ViewportFrame (3D preview)
			local previewArea = card:FindFirstChild("PreviewArea", true)
			if previewArea then
				previewArea.BackgroundTransparency = 1
				-- Reset ViewportFrame inside (close animation sets ImageTransparency to 1)
				local viewport = previewArea:FindFirstChildOfClass("ViewportFrame")
				if viewport then
					viewport.ImageTransparency = 0
				end
			end

			-- Reset text labels
			local nameLabel = card:FindFirstChild("BlockName", true)
			if nameLabel then
				nameLabel.TextTransparency = 0
			end

			local priceLabel = card:FindFirstChild("PriceLabel", true)
			if priceLabel then
				priceLabel.TextTransparency = 0
			end

			-- Reset interactable icon
			local interactableIcon = card:FindFirstChild("InteractableIcon", true)
			if interactableIcon then
				interactableIcon.TextTransparency = 0
			end

			-- Reset UIStrokes (close animation sets them to transparent)
			-- BUT skip SelectionStroke - it should stay hidden unless selected
			for _, child in ipairs(card:GetDescendants()) do
				if child:IsA("UIStroke") and child.Name ~= "SelectionStroke" then
					child.Transparency = 0
				end
			end

			-- Reset SelectionStroke to hidden (will be shown only for selected card)
			local selectionStroke = card:FindFirstChild("SelectionStroke")
			if selectionStroke then
				selectionStroke.Transparency = 1
			end
		end
	end
end

-- Refresh category button styles (call on reopen to fix visual state)
function BuildMenu.refreshCategoryStyles()
	local TweenService = game:GetService("TweenService")
	local Colors = UIState.Colors
	local uiState = UIState.state

	for catId, btn in pairs(state.categoryButtons) do
		local isSelected = uiState.selectedCategory == catId

		-- Cancel any running tweens on this button by creating instant tween
		local instantTween = TweenService:Create(btn, TweenInfo.new(0), {
			BackgroundTransparency = isSelected and 0 or 0.7,
			TextTransparency = 0  -- Reset text transparency (close animation sets it to 1)
		})
		instantTween:Play()

		-- Set colors directly (no tween needed for color)
		btn.TextColor3 = isSelected and Colors.Background or Colors.TextPrimary
	end
end

-- ============================================================================
-- CREATE
-- ============================================================================
function BuildMenu.create()
	local Colors = UIState.Colors
	local ui = UIState.ui
	local uiState = UIState.state

	-- Check if scene UI exists
	if not SceneUI.exists(CONFIG.SCENE_NAME) then
		warn("[BuildMenu] Scene UI '" .. CONFIG.SCENE_NAME .. "' not found in DoneScreens folder")
		warn("[BuildMenu] Please run BuildMenuBuilder plugin to generate the UI")
		return
	end

	-- Clone the scene UI
	state.frame = SceneUI.cloneAndHideOriginal(CONFIG.SCENE_NAME, ui.screenGui)
	if not state.frame then
		warn("[BuildMenu] Failed to clone BuildMenu")
		return
	end

	-- Apply Grid positioning (bottom centered)
	local viewportSize = UIFramework.getViewportSize()
	local gridLayout = UIHelpers.getGridLayout()

	-- Use gridLayout for sizing if available
	local colSpan = gridLayout.buildMenu and gridLayout.buildMenu.colSpan or CONFIG.GRID.colSpan
	local rowSpan = gridLayout.buildMenu and gridLayout.buildMenu.rowSpan or CONFIG.GRID.rowSpan

	local menuWidth = (colSpan / 24) * viewportSize.X
	local menuHeight = (rowSpan / 48) * viewportSize.Y

	state.frame.Size = UDim2.new(0, menuWidth, 0, menuHeight)
	state.frame.AnchorPoint = Vector2.new(0.5, 1)

	-- Store reference
	ui.buildMenu = state.frame
	UIFramework.registerComponent("BuildMenu", state.frame)

	-- Wire up all UI elements
	wireUIElements()

	-- Populate categories
	BuildMenu.populateCategories()

	-- Prepare popup animations
	UIFramework.preparePopup(state.frame)

	-- Listen for viewport changes (responsive)
	UIFramework.onViewportChanged("BuildMenu", function()
		BuildMenu.updateLayout()
	end)

	task.defer(function()
		BuildMenu.updatePosition()
		BuildMenu.updateGridLayout()
	end)

	-- Register with MenuManager
	MenuManager.registerMenu({
		id = "buildMenu",
		frame = state.frame,
		layer = MenuManager.Layer.SIDE_MENU,
		onOpen = function()
			uiState.buildMenuOpen = true
			BuildMenu.updatePosition()

			if UIFramework.SoundManager then
				UIFramework.SoundManager.playPopupOpen()
			end

			-- Refresh category button styles (fixes stale visual state on reopen)
			BuildMenu.refreshCategoryStyles()

			-- Auto-switch to selected block's category if one is selected
			if uiState.selectedBlock then
				local blockCategory = uiState.selectedBlock.Parent and uiState.selectedBlock.Parent.Name
				if blockCategory and blockCategory ~= uiState.selectedCategory then
					BuildMenu.selectCategory(blockCategory)
				else
					BuildMenu.populateBlockGrid()
				end
			else
				BuildMenu.populateBlockGrid()
			end

			-- Reset card visual states AFTER animation completes
			-- The close animation sets all BackgroundTransparency to 1,
			-- but dynamic cards aren't in the animation cache so we need to fix them
			task.delay(0.25, function()
				if uiState.buildMenuOpen then
					BuildMenu.resetCardVisuals()
					-- Re-apply selection to selected card
					if uiState.selectedBlockCard and uiState.selectedBlockCard.Parent then
						local stroke = uiState.selectedBlockCard:FindFirstChild("SelectionStroke")
						if stroke then
							stroke.Transparency = 0
						end
					end
					-- Also refresh category styles again after animation
					BuildMenu.refreshCategoryStyles()
					-- Restore scroll bar thickness (hidden on close)
					if state.catContainer then
						state.catContainer.ScrollBarThickness = 3
					end
					if state.gridScroll then
						state.gridScroll.ScrollBarThickness = 4
					end
				end
			end)
		end,
		onClose = function()
			uiState.buildMenuOpen = false

			if UIFramework.SoundManager then
				UIFramework.SoundManager.playPopupClose()
			end

			-- Don't clear selectedBlock - keep it for reopening and Copy feature
			uiState.selectedBlockCard = nil

			-- Clear search
			if state.searchBox then
				state.searchBox.Text = ""
			end

			-- Hide scroll bars immediately (close animation might not hide them fast enough)
			if state.catContainer then
				state.catContainer.ScrollBarThickness = 0
			end
			if state.gridScroll then
				state.gridScroll.ScrollBarThickness = 0
			end

			-- Don't clean up viewport connections - cards are cached for reuse
		end,
	})

	-- Use MenuManager API
	local api = MenuManager.createAPI("buildMenu")
	BuildMenu.open = api.open
	BuildMenu.close = api.close
	BuildMenu.toggle = api.toggle
	BuildMenu.isOpen = api.isOpen

	print("[BuildMenu] Initialized with scene UI and framework integration")
end

-- ============================================================================
-- LAYOUT
-- ============================================================================
function BuildMenu.updatePosition()
	if not state.frame then return end

	local gl = UIHelpers.getGridLayout()
	local viewportSize = UIFramework.getViewportSize()

	-- Get actual bottom stack height (toolbar + action buttons + gaps)
	local bottomStackHeight = UIHelpers.getBottomStackHeight(true)

	-- Calculate menu size based on grid
	local colSpan = gl.buildMenu and gl.buildMenu.colSpan or CONFIG.GRID.colSpan
	local rowSpan = gl.buildMenu and gl.buildMenu.rowSpan or CONFIG.GRID.rowSpan

	local menuWidth = (colSpan / 24) * viewportSize.X
	local menuHeight = (rowSpan / 48) * viewportSize.Y

	-- Position above the bottom stack with elementSpacing gap
	local elementSpacing = (gl.actionButtons and gl.actionButtons.elementSpacing) or 12
	local menuBottom = bottomStackHeight + elementSpacing

	state.frame.Size = UDim2.new(0, menuWidth, 0, menuHeight)
	state.frame.Position = UDim2.new(0.5, 0, 1, -menuBottom)
end

function BuildMenu.updateLayout()
	BuildMenu.updatePosition()
	BuildMenu.updateGridLayout()
end

function BuildMenu.updateGridLayout()
	if not state.gridScroll then return end

	local gridLayout = state.gridScroll:FindFirstChildOfClass("UIGridLayout")
	if not gridLayout then return end

	local blockGrid = state.frame:FindFirstChild("BlockGrid", true)
	if not blockGrid then return end

	local panelWidth = blockGrid.AbsoluteSize.X - 16
	local panelHeight = blockGrid.AbsoluteSize.Y

	-- Calculate cell size based on panel size, not screen size
	-- Target: 3-5 columns depending on width, with consistent padding
	local padding = 8
	local targetColumns = math.max(2, math.min(5, math.floor(panelWidth / 90)))

	-- Calculate cell width to fit target columns
	local cellWidth = math.floor((panelWidth - padding * (targetColumns - 1)) / targetColumns)

	-- Clamp cell size to reasonable bounds (relative to panel, not screen)
	local minCell = 70
	local maxCell = 130
	cellWidth = math.clamp(cellWidth, minCell, maxCell)

	-- Recalculate columns based on actual cell width
	local actualColumns = math.floor((panelWidth + padding) / (cellWidth + padding))
	if actualColumns < 2 then actualColumns = 2 end

	-- Final cell width to fill space evenly
	cellWidth = math.floor((panelWidth - padding * (actualColumns - 1)) / actualColumns)

	gridLayout.CellSize = UDim2.new(0, cellWidth, 0, cellWidth * 1.2)
	gridLayout.CellPadding = UDim2.new(0, padding, 0, padding)
end

-- ============================================================================
-- ACTIONS
-- ============================================================================
function BuildMenu.selectCategory(categoryId)
	local Colors = UIState.Colors
	local uiState = UIState.state

	if state.searchBox then state.searchBox.Text = "" end
	uiState.searchQuery = nil

	local prevBtn = state.categoryButtons[uiState.selectedCategory]
	if prevBtn then
		UIFramework.smoothTween(prevBtn, { BackgroundTransparency = 0.7 }):Play()
		prevBtn.TextColor3 = Colors.TextPrimary
	end

	uiState.selectedCategory = categoryId
	local btn = state.categoryButtons[categoryId]
	if btn then
		UIFramework.smoothTween(btn, { BackgroundTransparency = 0 }):Play()
		btn.TextColor3 = Colors.Background
	end

	BuildMenu.populateBlockGrid()
end

function BuildMenu.selectBlock(template)
	UIState.state.selectedBlock = template
	if BuildMenu.onBlockSelected then BuildMenu.onBlockSelected(template) end
	BuildMenu.close()
end

function BuildMenu.getSelectedBlock()
	return UIState.state.selectedBlock
end

function BuildMenu.populateBlockGrid()
	local uiState = UIState.state
	local blocks = collectBlocks(function(_, _, cat) return cat == uiState.selectedCategory end)
	displayBlocks(blocks)

	if state.gridTitle then
		state.gridTitle.Text = uiState.selectedCategory .. "!"
	end
end

function BuildMenu.performSearch(query)
	local uiState = UIState.state
	query = string.lower(query:match("^%s*(.-)%s*$") or "")

	if query == "" then
		uiState.searchQuery = nil
		BuildMenu.populateBlockGrid()
		return
	end

	uiState.searchQuery = query
	local blocks = collectBlocks(function(obj, info)
		local n1, n2 = string.lower(info.displayName), string.lower(obj.Name)
		return n1:find(query, 1, true) or n2:find(query, 1, true)
	end)
	displayBlocks(blocks)

	if state.gridTitle then
		state.gridTitle.Text = "Results: " .. #blocks
	end
end

-- ============================================================================
-- CLEANUP
-- ============================================================================
function BuildMenu.cleanup()
	for name, conn in pairs(connections) do
		if conn and typeof(conn) == "RBXScriptConnection" then
			conn:Disconnect()
		end
	end
	connections = {}

	-- Clean up cached cards and their viewport connections
	UIFramework.Preview3D.cleanupConnections(UIState.state.viewportConnections)
	for _, card in pairs(state.blockCards) do
		card:Destroy()
	end
	state.blockCards = {}
	state.activeCards = {}
end

return BuildMenu
