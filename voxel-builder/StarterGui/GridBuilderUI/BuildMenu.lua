--[[
	BuildMenu - Block selection menu with categories and grid
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UIFramework = require(ReplicatedStorage.UIFramework.UIFramework)
local MenuManager = UIFramework.MenuManager
local UI = UIFramework.UIComponents
local UIState = require(script.Parent.UIState)
local UIHelpers = require(script.Parent.UIHelpers)

local BuildMenu = {}
BuildMenu.onBlockSelected = nil  -- Set by init.lua

-- Connection tracking for cleanup
local connections = {}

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
	local state = UIState.state
	if state.selectedBlockCard then
		updateBlockCardSelection(state.selectedBlockCard, false)
		state.selectedBlockCard = nil
	end
end

local function selectBlockCard(card)
	local state = UIState.state
	-- Clear previous selection
	clearBlockSelection()
	-- Set new selection
	state.selectedBlockCard = card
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

local function displayBlocks(blocks)
	local ui, Colors, state = UIState.ui, UIState.Colors, UIState.state
	-- Clear card reference (cards will be destroyed anyway)
	state.selectedBlockCard = nil

	for _, child in ipairs(ui.blockGridScroll:GetChildren()) do
		if child:IsA("Frame") then child:Destroy() end
	end

	for _, data in ipairs(blocks) do
		local card = UI.createBlockCard({
			template = data.template,
			info = data.info,
			parent = ui.blockGridScroll,
			colors = Colors,
			on3DPreview = UIHelpers.create3DPreview,
			onSelect = function(template, cardRef)
				selectBlockCard(cardRef)
				BuildMenu.selectBlock(template)
			end,
		})

		-- Auto-highlight if this is the currently selected block
		if state.selectedBlock and state.selectedBlock.Name == data.template.Name then
			state.selectedBlockCard = card
			updateBlockCardSelection(card, true)
		end
	end
end

-- ============================================================================
-- CREATE
-- ============================================================================
function BuildMenu.create()
	local Colors, ui, state = UIState.Colors, UIState.ui, UIState.state
	local BuildingConfig = UIState.BuildingConfig
	local gridLayout = UIHelpers.getGridLayout()
	local viewportSize = UIFramework.getViewportSize()

	-- Calculate initial size (position will be set by updatePosition)
	local menuWidth = (gridLayout.buildMenu.colSpan / 24) * viewportSize.X
	local menuHeight = (gridLayout.buildMenu.rowSpan / 48) * viewportSize.Y

	local menu = UI.createPanel({
		name = "BuildMenu",
		size = UDim2.new(0, menuWidth, 0, menuHeight),
		position = UDim2.new(0.5, 0, 1, 0),  -- Will be updated by updatePosition
		bgColor = Colors.Background, transparency = 0.05,
		cornerRadius = 14, stroke = true, strokeColor = Colors.SlotBorder, strokeWidth = 2,
		parent = ui.screenGui,
	})
	menu.AnchorPoint = Vector2.new(0.5, 1)
	menu.Visible = false
	ui.buildMenu = menu

	UIFramework.registerComponent("BuildMenu", menu)

	-- Left panel (Categories)
	local leftPanel = UI.createPanel({
		name = "Categories",
		size = UDim2.new(0.22, 0, 0.88, 0),
		position = UDim2.new(0.015, 0, 0.015, 0),
		bgColor = Colors.Panel, transparency = 0.5, cornerRadius = 10,
		parent = menu,
	})

	UI.createLabel({
		text = "Types", size = UDim2.new(1, 0, 0.08, 0),
		color = Colors.TextPrimary, font = Enum.Font.GothamBold,
		minSize = 10, maxSize = 16, parent = leftPanel,
	})

	local catContainer = Instance.new("ScrollingFrame")
	catContainer.Name = "CatContainer"
	catContainer.Size = UDim2.new(0.92, 0, 0.88, 0)
	catContainer.Position = UDim2.new(0.04, 0, 0.10, 0)
	catContainer.BackgroundTransparency = 1
	catContainer.ScrollBarThickness = 3
	catContainer.AutomaticCanvasSize = Enum.AutomaticSize.Y
	catContainer.Parent = leftPanel
	ui.categoryContainer = catContainer

	local catLayout = Instance.new("UIListLayout")
	catLayout.Padding = UDim.new(0.02, 0)
	catLayout.Parent = catContainer

	-- Category buttons
	if BuildingConfig then
		ui.categoryButtons = {}
		for _, cat in ipairs(BuildingConfig.getSortedCategories()) do
			local isSelected = state.selectedCategory == cat.id
			local btn = UI.createButton({
				name = cat.id,
				size = UDim2.new(1, 0, 0, 28),
				bgColor = cat.color,
				text = cat.name,
				textColor = isSelected and Colors.Background or Colors.TextPrimary,
				cornerRadius = 6, minSize = 9, maxSize = 13,
				parent = catContainer,
			})
			btn.BackgroundTransparency = isSelected and 0 or 0.7
			btn.LayoutOrder = cat.order
			ui.categoryButtons[cat.id] = btn

			btn.MouseButton1Click:Connect(function() BuildMenu.selectCategory(cat.id) end)
			btn.MouseEnter:Connect(function()
				if state.selectedCategory ~= cat.id then
					UIFramework.smoothTween(btn, {BackgroundTransparency = 0.4}):Play()
				end
			end)
			btn.MouseLeave:Connect(function()
				if state.selectedCategory ~= cat.id then
					UIFramework.smoothTween(btn, {BackgroundTransparency = 0.7}):Play()
				end
			end)
		end
	end

	-- Right panel (Block Grid)
	local rightPanel = UI.createPanel({
		name = "BlockGrid",
		size = UDim2.new(0.745, 0, 0.88, 0),
		position = UDim2.new(0.245, 0, 0.015, 0),
		bgColor = Colors.Panel, transparency = 0.5, cornerRadius = 10,
		parent = menu,
	})
	ui.rightPanel = rightPanel

	ui.gridTitle = UI.createLabel({
		name = "GridTitle",
		size = UDim2.new(0.5, 0, 0.07, 0),
		position = UDim2.new(0.02, 0, 0.01, 0),
		text = state.selectedCategory .. "!",
		color = Colors.TextPrimary, font = Enum.Font.GothamBold,
		minSize = 12, maxSize = 18, parent = rightPanel,
	})

	-- Search box
	local searchBox = Instance.new("TextBox")
	searchBox.Name = "SearchBox"
	searchBox.Size = UDim2.new(0.35, 0, 0.06, 0)
	searchBox.Position = UDim2.new(0.98, 0, 0.015, 0)
	searchBox.AnchorPoint = Vector2.new(1, 0)
	searchBox.BackgroundColor3 = Colors.SlotBg
	searchBox.Text = ""
	searchBox.PlaceholderText = "Search..."
	searchBox.PlaceholderColor3 = Colors.TextMuted
	searchBox.TextColor3 = Colors.TextPrimary
	searchBox.TextScaled = true
	searchBox.Font = Enum.Font.GothamMedium
	searchBox.Parent = rightPanel
	UIFramework.addCorner(searchBox, 6)
	UIFramework.addStroke(searchBox, Colors.SlotBorder, 1)
	ui.searchBox = searchBox

	local searchConstraint = Instance.new("UITextSizeConstraint")
	searchConstraint.MinTextSize, searchConstraint.MaxTextSize = 9, 12
	searchConstraint.Parent = searchBox

	-- Track search box connection for cleanup
	if connections.searchBox then connections.searchBox:Disconnect() end
	connections.searchBox = searchBox:GetPropertyChangedSignal("Text"):Connect(function()
		BuildMenu.performSearch(searchBox.Text)
	end)

	-- Block grid
	local gridScroll, gridLayoutObj = UI.createScrollGrid({
		name = "GridScroll",
		size = UDim2.new(0.96, 0, 0.88, 0),
		position = UDim2.new(0.02, 0, 0.09, 0),
		scrollBarColor = Colors.SlotBorder,
		parent = rightPanel,
	})
	ui.blockGridScroll = gridScroll
	ui.blockGridLayout = gridLayoutObj

	-- Legend
	UI.createLabel({
		name = "Legend",
		size = UDim2.new(0.35, 0, 0.04, 0),
		position = UDim2.new(0.99, 0, 0.88, 0),
		anchor = Vector2.new(1, 0),
		text = "● Interactable  ▲ Price Exp.",
		color = Colors.TextMuted, font = Enum.Font.Gotham,
		alignX = Enum.TextXAlignment.Right,
		minSize = 7, maxSize = 10, parent = menu,
	})

	-- Initialize
	BuildMenu.populateBlockGrid()
	UIFramework.preparePopup(menu)

	UIFramework.onViewportChanged("BuildMenu", function()
		BuildMenu.updateLayout()
	end)

	task.defer(function()
		BuildMenu.updatePosition()
		BuildMenu.updateGridLayout()
	end)

	-- Register menu
	MenuManager.registerMenu({
		id = "buildMenu", frame = menu,
		layer = MenuManager.Layer.SIDE_MENU,
		onOpen = function()
			state.buildMenuOpen = true
			BuildMenu.updatePosition()

			-- Auto-switch to selected block's category if one is selected
			if state.selectedBlock then
				local blockCategory = state.selectedBlock.Parent and state.selectedBlock.Parent.Name
				if blockCategory and blockCategory ~= state.selectedCategory then
					BuildMenu.selectCategory(blockCategory)
				else
					-- Refresh to show the highlight
					BuildMenu.populateBlockGrid()
				end
			end
		end,
		onClose = function()
			state.buildMenuOpen = false
			-- Don't clear selectedBlock - keep it for reopening and Copy feature
			-- Just clear the card reference since the UI will be gone
			state.selectedBlockCard = nil

			-- Clean up connections
			for name, conn in pairs(connections) do
				if conn then conn:Disconnect() end
			end
			connections = {}

			-- Clean up viewport connections (3D previews)
			UIFramework.Preview3D.cleanupConnections(state.viewportConnections)
		end,
	})

	local api = MenuManager.createAPI("buildMenu")
	BuildMenu.open, BuildMenu.close, BuildMenu.toggle, BuildMenu.isOpen = api.open, api.close, api.toggle, api.isOpen
end

-- ============================================================================
-- LAYOUT
-- ============================================================================
local GRID_COLS = 24
local GRID_ROWS = 48

function BuildMenu.updatePosition()
	local ui = UIState.ui
	if not ui.buildMenu then return end

	local gl = UIHelpers.getGridLayout()
	local viewportSize = UIFramework.getViewportSize()

	-- Get actual bottom stack height (toolbar + action buttons + gaps)
	local bottomStackHeight = UIHelpers.getBottomStackHeight(true)

	-- Calculate menu size based on grid
	local menuWidth = (gl.buildMenu.colSpan / GRID_COLS) * viewportSize.X
	local menuHeight = (gl.buildMenu.rowSpan / GRID_ROWS) * viewportSize.Y

	-- Position above the bottom stack with elementSpacing gap
	local elementSpacing = gl.actionButtons.elementSpacing or 12
	local menuBottom = bottomStackHeight + elementSpacing

	ui.buildMenu.Size = UDim2.new(0, menuWidth, 0, menuHeight)
	ui.buildMenu.Position = UDim2.new(0.5, 0, 1, -menuBottom)
end

function BuildMenu.updateLayout()
	BuildMenu.updatePosition()
	BuildMenu.updateGridLayout()
end

function BuildMenu.updateGridLayout()
	local ui = UIState.ui
	if not ui.blockGridLayout or not ui.rightPanel then return end

	local panelWidth = ui.rightPanel.AbsoluteSize.X - 16
	local viewportSize = UIFramework.getViewportSize()
	local dpiScale = math.clamp(viewportSize.Y / 1080, 1, 2.5)
	local padding = math.floor(8 * dpiScale)
	local minCell, maxCell = math.floor(70 * dpiScale), math.floor(140 * dpiScale)

	local columns, cellWidth = 4, 0
	while columns >= 2 do
		cellWidth = (panelWidth - padding * (columns - 1)) / columns
		if cellWidth >= minCell then break end
		columns = columns - 1
	end
	cellWidth = math.clamp(cellWidth, minCell, maxCell)

	ui.blockGridLayout.CellSize = UDim2.new(0, cellWidth, 0, cellWidth * 1.2)
	ui.blockGridLayout.CellPadding = UDim2.new(0, padding, 0, padding)
end

-- ============================================================================
-- ACTIONS
-- ============================================================================
function BuildMenu.selectCategory(categoryId)
	local Colors, ui, state = UIState.Colors, UIState.ui, UIState.state
	if ui.searchBox then ui.searchBox.Text = "" end
	state.searchQuery = nil

	local prevBtn = ui.categoryButtons and ui.categoryButtons[state.selectedCategory]
	if prevBtn then
		UIFramework.smoothTween(prevBtn, {BackgroundTransparency = 0.7}):Play()
		prevBtn.TextColor3 = Colors.TextPrimary
	end

	state.selectedCategory = categoryId
	local btn = ui.categoryButtons and ui.categoryButtons[categoryId]
	if btn then
		UIFramework.smoothTween(btn, {BackgroundTransparency = 0}):Play()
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
	local state, ui = UIState.state, UIState.ui
	local blocks = collectBlocks(function(_, _, cat) return cat == state.selectedCategory end)
	displayBlocks(blocks)
	ui.gridTitle.Text = state.selectedCategory .. "!"
end

function BuildMenu.performSearch(query)
	local state, ui = UIState.state, UIState.ui
	query = string.lower(query:match("^%s*(.-)%s*$") or "")

	if query == "" then
		state.searchQuery = nil
		BuildMenu.populateBlockGrid()
		return
	end

	state.searchQuery = query
	local blocks = collectBlocks(function(obj, info)
		local n1, n2 = string.lower(info.displayName), string.lower(obj.Name)
		return n1:find(query, 1, true) or n2:find(query, 1, true)
	end)
	displayBlocks(blocks)
	ui.gridTitle.Text = "Results: " .. #blocks
end

return BuildMenu
