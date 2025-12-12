--[[
	MainToolbar - Tool selection buttons at bottom of screen

	Features:
	- Fixed-size circular buttons with consistent spacing
	- Tool name inside the circle (below icon)
	- Number badge for keyboard shortcuts
	- Bubble selection animations
	- Slots 1-3: Build tools (Build/Delete/Config)
	- Slots 4-9: Equipped items from inventory
]]

local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UIFramework = require(ReplicatedStorage.UIFramework.UIFramework)
local UIState = require(script.Parent.UIState)
local UIHelpers = require(script.Parent.UIHelpers)

-- Load ItemsConfig for rarity colors
local ItemsConfig = nil
local function getItemsConfig()
	if not ItemsConfig then
		ItemsConfig = require(ReplicatedStorage:WaitForChild("BuildingConfig"):WaitForChild("ItemsConfig"))
	end
	return ItemsConfig
end

local MainToolbar = {}

MainToolbar.onToolSelected = nil  -- Set by init.lua
MainToolbar.onItemUsed = nil      -- Callback when item in slots 4-9 is used

local isAnimating = false
local toolSlots = {}

-- Remotes for inventory
local Remotes = nil
local GetInventory = nil
local InventoryChanged = nil
local UseItem = nil

-- ============================================================================
-- CONSTANTS
-- ============================================================================
local GRID_ROWS = 48          -- Total grid rows
local BUTTON_GAP = 8          -- Gap between buttons in pixels

-- Helper to get current button size from grid
local function getButtonSize()
	local gridLayout = UIHelpers.getGridLayout()
	local viewportSize = UIFramework.getViewportSize()
	return math.floor((gridLayout.toolbar.rowSpan / GRID_ROWS) * viewportSize.Y)
end

-- ============================================================================
-- CREATE
-- ============================================================================
function MainToolbar.create()
	local Colors = UIState.Colors
	local ui = UIState.ui

	-- Main container - auto-sizes to fit buttons
	local toolbar = Instance.new("Frame")
	toolbar.Name = "MainToolbar"
	toolbar.BackgroundTransparency = 1
	toolbar.AnchorPoint = Vector2.new(0.5, 1)
	toolbar.Parent = ui.screenGui
	ui.mainToolbar = toolbar

	UIFramework.registerComponent("MainToolbar", toolbar)

	-- Horizontal layout with fixed pixel padding
	local layout = Instance.new("UIListLayout")
	layout.Name = "Layout"
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, BUTTON_GAP)
	layout.Parent = toolbar
	ui.toolbarLayout = layout

	-- Initialize with default tools + empty item slots
	MainToolbar.initializeToolsWithItems(Colors)

	-- Listen for viewport changes
	UIFramework.onViewportChanged("MainToolbar", function()
		MainToolbar.updateLayout()
	end)

	-- Setup inventory remotes
	task.spawn(function()
		Remotes = ReplicatedStorage:WaitForChild("Remotes", 10)
		if Remotes then
			GetInventory = Remotes:FindFirstChild("GetInventory")
			InventoryChanged = Remotes:FindFirstChild("InventoryChanged")
			UseItem = Remotes:FindFirstChild("UseItem")

			-- Listen for inventory changes
			if InventoryChanged then
				InventoryChanged.OnClientEvent:Connect(function(inventory)
					MainToolbar.updateItemSlots(inventory)
				end)
			end

			-- Load initial inventory
			if GetInventory then
				local inventory = GetInventory:InvokeServer()
				if inventory then
					MainToolbar.updateItemSlots(inventory)
				end
			end
		end
	end)

	-- Initial layout
	task.defer(MainToolbar.updateLayout)
end

-- ============================================================================
-- INITIALIZE TOOLS WITH ITEM SLOTS
-- ============================================================================
function MainToolbar.initializeToolsWithItems(Colors)
	local tools = UIFramework.getDefaultTools(Colors)

	-- Add empty item slots for positions 4-9
	for i = 4, 9 do
		table.insert(tools, {
			id = "item_slot_" .. i,
			name = "Empty",
			icon = "",
			color = Color3.fromRGB(80, 80, 90),
			key = tostring(i),
			isItemSlot = true,
			slotIndex = i,
		})
	end

	MainToolbar.setTools(tools)
end

-- ============================================================================
-- SET TOOLS
-- ============================================================================
function MainToolbar.setTools(tools)
	local ui = UIState.ui
	if not ui.mainToolbar then return end

	-- Clear existing slots
	for _, slotData in ipairs(toolSlots) do
		if slotData.button then
			slotData.button:Destroy()
		end
	end
	toolSlots = {}

	-- Create new slots
	for i, tool in ipairs(tools) do
		MainToolbar.createSlot(tool, i)
	end

	MainToolbar.updateLayout()
end

-- ============================================================================
-- CREATE SLOT
-- ============================================================================
function MainToolbar.createSlot(tool, index)
	local Colors = UIState.Colors
	local ui = UIState.ui
	local buttonSize = getButtonSize()

	-- Circular button (main element, no container needed)
	local button = Instance.new("TextButton")
	button.Name = tool.id .. "Button"
	button.Size = UDim2.new(0, buttonSize, 0, buttonSize)
	button.BackgroundColor3 = Colors.Panel
	button.BorderSizePixel = 0
	button.AutoButtonColor = false
	button.Text = ""
	button.LayoutOrder = index
	button.ClipsDescendants = false  -- Allow badge to show outside
	button.Parent = ui.mainToolbar

	-- Keep it circular
	UIFramework.addCorner(button, buttonSize / 2)

	-- UIScale for bubble animation (scales everything inside)
	local uiScale = Instance.new("UIScale")
	uiScale.Name = "ButtonScale"
	uiScale.Scale = 1
	uiScale.Parent = button

	-- Stroke
	local btnStroke = UIFramework.addStroke(button, Colors.SlotBorder, 2)

	-- Number badge (TOP-LEFT inside circle, scales with button)
	local badge = Instance.new("TextLabel")
	badge.Name = "Badge"
	badge.Size = UDim2.new(0.32, 0, 0.32, 0)
	badge.Position = UDim2.new(0.08, 0, 0.08, 0)
	badge.AnchorPoint = Vector2.new(0, 0)
	badge.BackgroundColor3 = tool.color
	badge.Text = tool.key or tostring(index)
	badge.TextColor3 = Colors.Background
	badge.TextScaled = true
	badge.Font = Enum.Font.GothamBold
	badge.ZIndex = 2
	badge.Parent = button
	UIFramework.addCorner(badge, 100)  -- Fully circular

	local badgeConstraint = Instance.new("UITextSizeConstraint")
	badgeConstraint.MinTextSize = 8
	badgeConstraint.MaxTextSize = 20
	badgeConstraint.Parent = badge

	-- Icon (upper center of circle)
	local iconLabel
	if string.sub(tool.icon or "", 1, 4) == "rbxasset" then
		iconLabel = Instance.new("ImageLabel")
		iconLabel.Name = "Icon"
		iconLabel.Size = UDim2.new(0.5, 0, 0.5, 0)
		iconLabel.Position = UDim2.new(0.5, 0, 0.38, 0)
		iconLabel.AnchorPoint = Vector2.new(0.5, 0.5)
		iconLabel.BackgroundTransparency = 1
		iconLabel.Image = tool.icon
		iconLabel.ImageColor3 = tool.color
		iconLabel.ScaleType = Enum.ScaleType.Fit
		iconLabel.Parent = button
	else
		iconLabel = Instance.new("TextLabel")
		iconLabel.Name = "Icon"
		iconLabel.Size = UDim2.new(0.6, 0, 0.45, 0)
		iconLabel.Position = UDim2.new(0.5, 0, 0.35, 0)
		iconLabel.AnchorPoint = Vector2.new(0.5, 0.5)
		iconLabel.BackgroundTransparency = 1
		iconLabel.Text = tool.icon or "?"
		iconLabel.TextColor3 = tool.color
		iconLabel.TextScaled = true
		iconLabel.Font = Enum.Font.GothamBlack
		iconLabel.Parent = button

		local iconConstraint = Instance.new("UITextSizeConstraint")
		iconConstraint.MinTextSize = 14
		iconConstraint.MaxTextSize = 36
		iconConstraint.Parent = iconLabel
	end

	-- Tool name label (INSIDE circle, bottom portion)
	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "NameLabel"
	nameLabel.Size = UDim2.new(0.85, 0, 0.28, 0)
	nameLabel.Position = UDim2.new(0.5, 0, 0.78, 0)
	nameLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Text = tool.name
	nameLabel.TextColor3 = Colors.TextSecondary
	nameLabel.TextScaled = true
	nameLabel.TextXAlignment = Enum.TextXAlignment.Center
	nameLabel.Font = Enum.Font.GothamBold
	nameLabel.Parent = button

	local nameConstraint = Instance.new("UITextSizeConstraint")
	nameConstraint.MinTextSize = 8
	nameConstraint.MaxTextSize = 16
	nameConstraint.Parent = nameLabel

	-- Store references
	local slotData = {
		tool = tool,
		button = button,
		stroke = btnStroke,
		scale = uiScale,
		icon = iconLabel,
		nameLabel = nameLabel,
		badge = badge,
	}
	table.insert(toolSlots, slotData)

	ui[tool.id .. "Button"] = button
	ui[tool.id .. "Stroke"] = btnStroke
	ui[tool.id .. "Scale"] = uiScale

	-- Hover effects
	button.MouseEnter:Connect(function()
		if UIState.state.currentTool ~= tool.id and not isAnimating then
			local info = TweenInfo.new(0.1, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
			TweenService:Create(uiScale, info, {Scale = 1.1}):Play()
			TweenService:Create(button, info, {BackgroundColor3 = Colors.SlotHover}):Play()
		end
	end)

	button.MouseLeave:Connect(function()
		if UIState.state.currentTool ~= tool.id and not isAnimating then
			local info = TweenInfo.new(0.1, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
			TweenService:Create(uiScale, info, {Scale = 1}):Play()
			TweenService:Create(button, info, {BackgroundColor3 = Colors.Panel}):Play()
		end
	end)

	-- Click handler - different behavior for item slots
	button.MouseButton1Click:Connect(function()
		UIFramework.playRippleEffect(button, slotData.tool.color, 0.35)

		if slotData.tool.isItemSlot then
			-- Item slot (4-9) - use the item
			MainToolbar.useItemSlot(slotData.tool.slotIndex)
		else
			-- Build tool (1-3) - select the tool
			MainToolbar.selectTool(slotData.tool.id)
		end
	end)

	return slotData
end

-- ============================================================================
-- UPDATE LAYOUT
-- ============================================================================
function MainToolbar.updateLayout()
	local ui = UIState.ui
	if not ui.mainToolbar then return end

	-- Get grid layout for positioning and sizing
	local gridLayout = UIHelpers.getGridLayout()
	local toolbarGrid = gridLayout.toolbar

	-- Calculate button size from grid rowSpan (rowSpan / 48 of screen height)
	-- Apply maxSize limit to prevent buttons from being too large on big screens
	local viewportSize = UIFramework.getViewportSize()
	local calculatedSize = math.floor((toolbarGrid.rowSpan / GRID_ROWS) * viewportSize.Y)
	local maxSize = toolbarGrid.maxSize or 100
	local buttonSize = math.min(calculatedSize, maxSize)
	local gap = math.floor(buttonSize * (toolbarGrid.gap or 0.08))
	local slotCount = #toolSlots

	-- Calculate total width needed (just buttons + gaps)
	local totalWidth = (buttonSize * slotCount) + (gap * (slotCount - 1))

	-- Use grid-based positioning (bottomOffset is in row units out of 48)
	local bottomOffsetScale = toolbarGrid.bottomOffset / GRID_ROWS

	-- Update toolbar size and position (grid-based)
	ui.mainToolbar.Size = UDim2.new(0, totalWidth, 0, buttonSize)
	ui.mainToolbar.Position = UDim2.new(0.5, 0, 1 - bottomOffsetScale, 0)

	-- Update layout padding
	if ui.toolbarLayout then
		ui.toolbarLayout.Padding = UDim.new(0, gap)
	end

	-- Update each button size (everything inside scales via UDim scale)
	for _, slotData in ipairs(toolSlots) do
		slotData.button.Size = UDim2.new(0, buttonSize, 0, buttonSize)

		-- Update corner radius to stay circular
		local corner = slotData.button:FindFirstChildOfClass("UICorner")
		if corner then
			corner.CornerRadius = UDim.new(0, buttonSize / 2)
		end
	end
end

-- ============================================================================
-- SELECT TOOL
-- ============================================================================
function MainToolbar.selectTool(toolId)
	local Colors = UIState.Colors
	local ui = UIState.ui
	local state = UIState.state

	if isAnimating then return end

	-- Toggle if same tool
	if state.currentTool == toolId then
		MainToolbar.deselectTool()
		return
	end

	isAnimating = true

	local previousTool = state.currentTool
	local newBtn = ui[toolId .. "Button"]
	local newStroke = ui[toolId .. "Stroke"]
	local newScale = ui[toolId .. "Scale"]

	local function selectNew()
		state.currentTool = toolId

		if newBtn and newStroke and newScale then
			UIFramework.playBubbleSelect(newBtn, newStroke, newScale, function()
				isAnimating = false
				if MainToolbar.onToolSelected then
					MainToolbar.onToolSelected(toolId)
				end
			end)
		else
			isAnimating = false
			if MainToolbar.onToolSelected then
				MainToolbar.onToolSelected(toolId)
			end
		end
	end

	if previousTool then
		local prevBtn = ui[previousTool .. "Button"]
		local prevStroke = ui[previousTool .. "Stroke"]
		local prevScale = ui[previousTool .. "Scale"]

		if prevBtn and prevStroke and prevScale then
			UIFramework.playBubbleDeselect(prevBtn, prevStroke, prevScale, Colors.SlotBorder, nil)
		end
		selectNew()
	else
		selectNew()
	end
end

-- ============================================================================
-- SELECT TOOL BY INDEX
-- ============================================================================
function MainToolbar.selectToolByIndex(index)
	if index < 1 or index > #toolSlots then return end
	local slotData = toolSlots[index]
	if slotData then
		MainToolbar.selectTool(slotData.tool.id)
	end
end

-- ============================================================================
-- DESELECT TOOL
-- ============================================================================
function MainToolbar.deselectTool()
	local Colors = UIState.Colors
	local ui = UIState.ui
	local state = UIState.state

	if not state.currentTool then return end
	if isAnimating then return end

	isAnimating = true

	local btn = ui[state.currentTool .. "Button"]
	local stroke = ui[state.currentTool .. "Stroke"]
	local scale = ui[state.currentTool .. "Scale"]

	state.currentTool = nil

	if btn and stroke and scale then
		UIFramework.playBubbleDeselect(btn, stroke, scale, Colors.SlotBorder, function()
			isAnimating = false
			if MainToolbar.onToolSelected then
				MainToolbar.onToolSelected(nil)
			end
		end)
	else
		isAnimating = false
		if MainToolbar.onToolSelected then
			MainToolbar.onToolSelected(nil)
		end
	end
end

-- ============================================================================
-- UPDATE ITEM SLOTS FROM INVENTORY
-- ============================================================================
function MainToolbar.updateItemSlots(inventory)
	if not inventory or not inventory.toolbar then return end

	local config = getItemsConfig()
	if not config then return end

	local Colors = UIState.Colors

	-- Update slots 4-9
	for i = 4, 9 do
		local slotKey = tostring(i)
		local itemId = inventory.toolbar[slotKey]

		-- Find the slot data for this index
		local slotData = nil
		for _, slot in ipairs(toolSlots) do
			if slot.tool.slotIndex == i then
				slotData = slot
				break
			end
		end

		if slotData then
			local button = slotData.button
			local iconLabel = slotData.icon
			local nameLabel = slotData.nameLabel
			local badge = slotData.badge

			if itemId then
				-- Item is equipped
				local item = config.getItem(itemId)
				if item then
					local rarity = config.getRarity(item.rarity)
					local itemColor = rarity and rarity.color or Colors.ConfigTool

					-- Update tool data
					slotData.tool.id = "item_" .. itemId
					slotData.tool.name = item.name
					slotData.tool.icon = item.icon
					slotData.tool.color = itemColor
					slotData.tool.itemId = itemId
					slotData.tool.itemData = item

					-- Update visuals
					if iconLabel then
						if iconLabel:IsA("TextLabel") then
							iconLabel.Text = item.icon or "?"
							iconLabel.TextColor3 = itemColor
						end
					end
					if nameLabel then
						-- Truncate name if too long
						local displayName = #item.name > 8 and item.name:sub(1, 7) .. "." or item.name
						nameLabel.Text = displayName
						nameLabel.TextColor3 = Colors.TextSecondary
					end
					if badge then
						badge.BackgroundColor3 = itemColor
					end

					-- Update button appearance
					button.BackgroundColor3 = Colors.Panel

					-- Update stroke to show equipped
					local stroke = slotData.stroke
					if stroke then
						stroke.Color = itemColor
						stroke.Transparency = 0.5
					end
				end
			else
				-- Slot is empty
				slotData.tool.id = "item_slot_" .. i
				slotData.tool.name = "Empty"
				slotData.tool.icon = ""
				slotData.tool.color = Color3.fromRGB(80, 80, 90)
				slotData.tool.itemId = nil
				slotData.tool.itemData = nil

				-- Update visuals
				if iconLabel then
					if iconLabel:IsA("TextLabel") then
						iconLabel.Text = ""
						iconLabel.TextColor3 = Color3.fromRGB(80, 80, 90)
					end
				end
				if nameLabel then
					nameLabel.Text = "Empty"
					nameLabel.TextColor3 = Color3.fromRGB(100, 100, 110)
				end
				if badge then
					badge.BackgroundColor3 = Color3.fromRGB(80, 80, 90)
				end

				-- Reset button appearance
				button.BackgroundColor3 = Colors.Panel

				-- Reset stroke
				local stroke = slotData.stroke
				if stroke then
					stroke.Color = Colors.SlotBorder
					stroke.Transparency = 0
				end
			end
		end
	end
end

-- ============================================================================
-- USE ITEM (for item slots 4-9)
-- ============================================================================
function MainToolbar.useItemSlot(slotIndex)
	-- Find the slot
	local slotData = nil
	for _, slot in ipairs(toolSlots) do
		if slot.tool.slotIndex == slotIndex then
			slotData = slot
			break
		end
	end

	if not slotData or not slotData.tool.itemId then
		-- Empty slot - maybe show toast or open inventory
		if UIFramework.Toast then
			UIFramework.Toast.info("Empty slot - equip an item first!")
		end
		return
	end

	-- Fire UseItem remote
	if UseItem then
		UseItem:FireServer(slotIndex)
	end

	-- Callback
	if MainToolbar.onItemUsed then
		MainToolbar.onItemUsed(slotIndex, slotData.tool.itemData)
	end
end

-- ============================================================================
-- REFRESH INVENTORY
-- ============================================================================
function MainToolbar.refreshInventory()
	if GetInventory then
		local inventory = GetInventory:InvokeServer()
		if inventory then
			MainToolbar.updateItemSlots(inventory)
		end
	end
end

return MainToolbar
