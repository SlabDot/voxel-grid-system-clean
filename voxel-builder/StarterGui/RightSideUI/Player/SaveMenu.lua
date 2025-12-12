--[[
	SaveMenu - Save slot management popup

	Uses pre-built UI from DoneScreens/SaveMenu via SceneUI.get()

	Framework Integration:
	- Uses Grid system for positioning (centered popup)
	- Uses UIFramework animations and sound effects
	- Uses Focus Mode for immersive overlay

	Shows:
	- Current build (auto-save) indicator
	- 3 save slots with folder icons and info
	- Save/Load/Delete/Rename actions
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UIFramework = require(ReplicatedStorage.UIFramework.UIFramework)
local MenuManager = UIFramework.MenuManager
local SceneUI = UIFramework.SceneUI
local Toast = UIFramework.Toast
local Grid = UIFramework.Grid

-- Colors for styling (fallback if UIState not available)
local DefaultColors = {
	Success = Color3.fromRGB(87, 242, 135),
	TextPrimary = Color3.fromRGB(255, 255, 255),
	TextMuted = Color3.fromRGB(140, 140, 155),
	SlotHover = Color3.fromRGB(60, 60, 75),
}

local SaveMenu = {}

-- UIState is passed during create()
local UIState = nil

-- Remotes (will be set after waiting)
local Remotes = nil
local GetSaveSlots = nil
local SaveToSlot = nil
local LoadFromSlot = nil
local DeleteSlot = nil
local RenameSlot = nil
local ObjectPlacedEvent = nil
local ObjectRemovedEvent = nil
local BlockConfiguredEvent = nil

-- ============================================================================
-- CONFIGURATION
-- ============================================================================
local CONFIG = {
	SCENE_NAME = "SaveMenu",
	MAX_SLOTS = 3,
	SWITCH_COOLDOWN = 5, -- Seconds between slot switches

	-- Grid positioning (24 columns x 48 rows)
	GRID = {
		colSpan = 10,       -- Width in grid columns
		rowSpan = 26,       -- Height in grid rows
		topOffset = 8,      -- Offset from top in rows
	},
}

-- Internal state
local state = {
	frame = nil,
	focusMode = nil,
}

-- Cooldown tracking
local lastSwitchTime = 0

-- ============================================================================
-- HELPERS
-- ============================================================================
local function formatDate(timestamp)
	if not timestamp then return "" end
	return os.date("%b %d, %Y", timestamp)
end

-- ============================================================================
-- CREATE
-- ============================================================================
function SaveMenu.create(uiState)
	UIState = uiState
	local Colors = UIState.Colors
	local ui = UIState.ui

	-- Wait for remotes
	Remotes = ReplicatedStorage:WaitForChild("Remotes", 10)
	if Remotes then
		GetSaveSlots = Remotes:FindFirstChild("GetSaveSlots")
		SaveToSlot = Remotes:FindFirstChild("SaveToSlot")
		LoadFromSlot = Remotes:FindFirstChild("LoadFromSlot")
		DeleteSlot = Remotes:FindFirstChild("DeleteSlot")
		RenameSlot = Remotes:FindFirstChild("RenameSlot")
		ObjectPlacedEvent = Remotes:FindFirstChild("ObjectPlaced")
		ObjectRemovedEvent = Remotes:FindFirstChild("ObjectRemoved")
		BlockConfiguredEvent = Remotes:FindFirstChild("BlockConfigured")

		-- Ignore events for first few seconds (initial sync)
		local ignoreEventsUntil = tick() + 3

		-- Listen for changes to set dirty flag
		if ObjectPlacedEvent then
			ObjectPlacedEvent.OnClientEvent:Connect(function(data)
				-- Only mark dirty if NOT initial sync, NOT loading a slot, and past startup
				if not data.isInitialSync and not UIState.state.isLoadingSlot and tick() > ignoreEventsUntil then
					UIState.state.hasUnsavedChanges = true
				end
			end)
		end

		if ObjectRemovedEvent then
			ObjectRemovedEvent.OnClientEvent:Connect(function()
				-- Only mark dirty if NOT loading a slot and past startup
				if not UIState.state.isLoadingSlot and tick() > ignoreEventsUntil then
					UIState.state.hasUnsavedChanges = true
				end
			end)
		end

		if BlockConfiguredEvent then
			BlockConfiguredEvent.OnClientEvent:Connect(function()
				-- Only mark dirty if NOT loading a slot and past startup
				if not UIState.state.isLoadingSlot and tick() > ignoreEventsUntil then
					UIState.state.hasUnsavedChanges = true
				end
			end)
		end
	end

	-- ========== GET UI FROM DONESCREENS ==========
	local menu = SceneUI.get(CONFIG.SCENE_NAME)
	if not menu then
		warn("[SaveMenu] " .. CONFIG.SCENE_NAME .. " not found in DoneScreens!")
		return
	end

	-- Store in state
	state.frame = menu

	-- Reparent to main screenGui for proper layering
	menu.Parent = ui.screenGui
	menu.Visible = false
	ui.saveMenu = menu
	UIFramework.registerComponent("SaveMenu", menu)

	-- Apply Grid positioning
	local position, size = Grid.gridTopCentered(CONFIG.GRID.colSpan, CONFIG.GRID.rowSpan, CONFIG.GRID.topOffset)
	menu.Position = position
	menu.Size = size
	menu.AnchorPoint = Vector2.new(0.5, 0)

	-- Create focus mode (background overlay + zoom)
	state.focusMode = UIFramework.createFocusMode(menu, ui.screenGui)

	-- Prepare popup animations (scale/fade effects)
	UIFramework.preparePopup(menu)

	-- Listen for viewport changes (responsive)
	UIFramework.onViewportChanged("SaveMenu", function()
		local newPos, newSize = Grid.gridTopCentered(CONFIG.GRID.colSpan, CONFIG.GRID.rowSpan, CONFIG.GRID.topOffset)
		menu.Position = newPos
		menu.Size = newSize
	end)

	-- Get references to UI elements
	local content = menu:FindFirstChild("Content")
	local header = menu:FindFirstChild("Header")

	-- SlotList reference
	local slotList = content and content:FindFirstChild("SlotList")
	ui.saveSlotList = slotList

	-- Store slot templates and hide them (we'll clone them for real data)
	ui.slotTemplate = slotList and slotList:FindFirstChild("Slot_1")
	if ui.slotTemplate then
		ui.slotTemplate = ui.slotTemplate:Clone()
		-- Remove the pre-existing slots (we'll create them dynamically)
		for _, child in ipairs(slotList:GetChildren()) do
			if child:IsA("Frame") and child.Name:match("^Slot_") then
				child:Destroy()
			end
		end
	end

	-- Get header title reference (for updating slot count info)
	local headerTxT = header and header:FindFirstChild("HeaderTxT")
	local titleLabel = headerTxT and headerTxT:FindFirstChild("TxT")
	ui.saveSlotCount = titleLabel -- We'll update the header text with slot info

	-- Wire close button
	local closeBtn = header and header:FindFirstChild("CloseButton")
	if closeBtn then
		closeBtn.MouseButton1Click:Connect(function()
			SaveMenu.close()
		end)
	end

	-- Wire Save button (Content.SaveBtn.Button)
	local saveBtnFrame = content and content:FindFirstChild("SaveBtn")
	local saveBtn = saveBtnFrame and saveBtnFrame:FindFirstChild("Button")
	if saveBtn then
		saveBtn.MouseButton1Click:Connect(function()
			SaveMenu.showSlotPicker()
		end)
	end
	ui.saveCurrentBtn = saveBtn

	-- Wire Clear button (Content.ClearBtn.Button)
	local clearBtnFrame = content and content:FindFirstChild("ClearBtn")
	local clearBtn = clearBtnFrame and clearBtnFrame:FindFirstChild("Button")
	if clearBtn then
		clearBtn.MouseButton1Click:Connect(function()
			SaveMenu.clearPlot()
		end)
	end
	ui.clearPlotBtn = clearBtn

	-- ========== SWITCH CONFIRMATION POPUP (created programmatically) ==========
	local confirmPopup = Instance.new("Frame")
	confirmPopup.Name = "SwitchConfirmPopup"
	confirmPopup.Size = UDim2.new(0, 300, 0, 150)
	confirmPopup.Position = UDim2.new(0.5, 0, 0.5, 0)
	confirmPopup.AnchorPoint = Vector2.new(0.5, 0.5)
	confirmPopup.BackgroundColor3 = Colors.Background
	confirmPopup.Visible = false
	confirmPopup.ZIndex = 10
	confirmPopup.Parent = ui.screenGui

	UIFramework.addCorner(confirmPopup, 12)
	UIFramework.addStroke(confirmPopup, Colors.Primary, 2)

	-- Popup title
	local confirmTitle = Instance.new("TextLabel")
	confirmTitle.Name = "Title"
	confirmTitle.Size = UDim2.new(1, -20, 0, 24)
	confirmTitle.Position = UDim2.new(0, 10, 0, 15)
	confirmTitle.BackgroundTransparency = 1
	confirmTitle.Text = "Save before switching?"
	confirmTitle.TextColor3 = Colors.TextPrimary
	confirmTitle.TextScaled = true
	confirmTitle.Font = Enum.Font.GothamBold
	confirmTitle.TextXAlignment = Enum.TextXAlignment.Left
	confirmTitle.Parent = confirmPopup

	local confirmDesc = Instance.new("TextLabel")
	confirmDesc.Name = "Desc"
	confirmDesc.Size = UDim2.new(1, -20, 0, 20)
	confirmDesc.Position = UDim2.new(0, 10, 0, 45)
	confirmDesc.BackgroundTransparency = 1
	confirmDesc.Text = "Your current build will be lost if not saved."
	confirmDesc.TextColor3 = Colors.TextMuted
	confirmDesc.TextScaled = true
	confirmDesc.Font = Enum.Font.Gotham
	confirmDesc.TextXAlignment = Enum.TextXAlignment.Left
	confirmDesc.Parent = confirmPopup

	-- Save & Switch button
	local saveAndSwitchBtn = Instance.new("TextButton")
	saveAndSwitchBtn.Name = "SaveAndSwitch"
	saveAndSwitchBtn.Size = UDim2.new(1, -20, 0, 32)
	saveAndSwitchBtn.Position = UDim2.new(0, 10, 0, 75)
	saveAndSwitchBtn.BackgroundColor3 = Colors.Success
	saveAndSwitchBtn.Text = "Save & Switch"
	saveAndSwitchBtn.TextColor3 = Colors.Background
	saveAndSwitchBtn.TextScaled = true
	saveAndSwitchBtn.Font = Enum.Font.GothamBold
	saveAndSwitchBtn.ZIndex = 11
	saveAndSwitchBtn.Parent = confirmPopup
	UIFramework.addCorner(saveAndSwitchBtn, 6)

	-- Switch without saving button
	local switchOnlyBtn = Instance.new("TextButton")
	switchOnlyBtn.Name = "SwitchOnly"
	switchOnlyBtn.Size = UDim2.new(0.48, 0, 0, 28)
	switchOnlyBtn.Position = UDim2.new(0, 10, 0, 112)
	switchOnlyBtn.BackgroundColor3 = Color3.fromRGB(180, 80, 80)
	switchOnlyBtn.Text = "Don't Save"
	switchOnlyBtn.TextColor3 = Colors.TextPrimary
	switchOnlyBtn.TextScaled = true
	switchOnlyBtn.Font = Enum.Font.GothamMedium
	switchOnlyBtn.ZIndex = 11
	switchOnlyBtn.Parent = confirmPopup
	UIFramework.addCorner(switchOnlyBtn, 6)

	-- Cancel button
	local cancelSwitchBtn = Instance.new("TextButton")
	cancelSwitchBtn.Name = "Cancel"
	cancelSwitchBtn.Size = UDim2.new(0.48, 0, 0, 28)
	cancelSwitchBtn.Position = UDim2.new(0.52, 0, 0, 112)
	cancelSwitchBtn.BackgroundColor3 = Colors.Panel
	cancelSwitchBtn.Text = "Cancel"
	cancelSwitchBtn.TextColor3 = Colors.TextSecondary
	cancelSwitchBtn.TextScaled = true
	cancelSwitchBtn.Font = Enum.Font.GothamMedium
	cancelSwitchBtn.ZIndex = 11
	cancelSwitchBtn.Parent = confirmPopup
	UIFramework.addCorner(cancelSwitchBtn, 6)

	ui.switchConfirmPopup = confirmPopup
	ui.pendingSwitchSlot = nil

	-- Button handlers
	saveAndSwitchBtn.MouseButton1Click:Connect(function()
		local targetSlot = ui.pendingSwitchSlot
		if targetSlot then
			-- Save current build first
			SaveMenu.saveToSlot(UIState.state.activeSlot)
			-- Then switch
			task.wait(0.2) -- Small delay for save
			SaveMenu.doSwitch(targetSlot)
		end
		confirmPopup.Visible = false
	end)

	switchOnlyBtn.MouseButton1Click:Connect(function()
		local targetSlot = ui.pendingSwitchSlot
		if targetSlot then
			SaveMenu.doSwitch(targetSlot)
		end
		confirmPopup.Visible = false
	end)

	cancelSwitchBtn.MouseButton1Click:Connect(function()
		ui.pendingSwitchSlot = nil
		confirmPopup.Visible = false
	end)

	-- ========== SLOT ACTIONS POPUP (Delete/Rename) ==========
	local actionsPopup = Instance.new("Frame")
	actionsPopup.Name = "SlotActionsPopup"
	actionsPopup.Size = UDim2.new(0, 140, 0, 90)
	actionsPopup.BackgroundColor3 = Colors.Background
	actionsPopup.Visible = false
	actionsPopup.ZIndex = 10
	actionsPopup.Parent = menu
	UIFramework.addCorner(actionsPopup, 8)
	UIFramework.addStroke(actionsPopup, Colors.SlotBorder, 1)

	local actionsLayout = Instance.new("UIListLayout")
	actionsLayout.Padding = UDim.new(0, 4)
	actionsLayout.Parent = actionsPopup

	local actionsPadding = Instance.new("UIPadding")
	actionsPadding.PaddingTop = UDim.new(0, 6)
	actionsPadding.PaddingBottom = UDim.new(0, 6)
	actionsPadding.PaddingLeft = UDim.new(0, 6)
	actionsPadding.PaddingRight = UDim.new(0, 6)
	actionsPadding.Parent = actionsPopup

	-- Rename button
	local renameBtn = Instance.new("TextButton")
	renameBtn.Name = "RenameBtn"
	renameBtn.Size = UDim2.new(1, 0, 0, 36)
	renameBtn.BackgroundColor3 = Colors.SlotBg
	renameBtn.Text = "Rename"
	renameBtn.TextColor3 = Colors.TextPrimary
	renameBtn.TextSize = 13
	renameBtn.Font = Enum.Font.GothamMedium
	renameBtn.ZIndex = 11
	renameBtn.Parent = actionsPopup
	UIFramework.addCorner(renameBtn, 6)

	-- Delete button
	local deleteBtn = Instance.new("TextButton")
	deleteBtn.Name = "DeleteBtn"
	deleteBtn.Size = UDim2.new(1, 0, 0, 36)
	deleteBtn.BackgroundColor3 = Color3.fromRGB(180, 60, 60)
	deleteBtn.Text = "Delete"
	deleteBtn.TextColor3 = Colors.TextPrimary
	deleteBtn.TextSize = 13
	deleteBtn.Font = Enum.Font.GothamMedium
	deleteBtn.ZIndex = 11
	deleteBtn.Parent = actionsPopup
	UIFramework.addCorner(deleteBtn, 6)

	ui.slotActionsPopup = actionsPopup
	ui.actionsTargetSlot = nil

	renameBtn.MouseButton1Click:Connect(function()
		actionsPopup.Visible = false
		if ui.actionsTargetSlot then
			SaveMenu.promptRename(ui.actionsTargetSlot)
		end
	end)

	deleteBtn.MouseButton1Click:Connect(function()
		actionsPopup.Visible = false
		if ui.actionsTargetSlot then
			SaveMenu.deleteSlot(ui.actionsTargetSlot)
		end
	end)

	-- Close actions popup when clicking elsewhere
	menu.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			if actionsPopup.Visible then
				actionsPopup.Visible = false
			end
		end
	end)

	-- ========== RENAME INPUT POPUP ==========
	local renamePopup = Instance.new("Frame")
	renamePopup.Name = "RenamePopup"
	renamePopup.Size = UDim2.new(0, 280, 0, 120)
	renamePopup.Position = UDim2.new(0.5, 0, 0.5, 0)
	renamePopup.AnchorPoint = Vector2.new(0.5, 0.5)
	renamePopup.BackgroundColor3 = Colors.Background
	renamePopup.Visible = false
	renamePopup.ZIndex = 15
	renamePopup.Parent = ui.screenGui
	UIFramework.addCorner(renamePopup, 10)
	UIFramework.addStroke(renamePopup, Colors.Primary, 2)

	local renameTitle = Instance.new("TextLabel")
	renameTitle.Name = "Title"
	renameTitle.Size = UDim2.new(1, -20, 0, 24)
	renameTitle.Position = UDim2.new(0, 10, 0, 10)
	renameTitle.BackgroundTransparency = 1
	renameTitle.Text = "Rename Slot"
	renameTitle.TextColor3 = Colors.TextPrimary
	renameTitle.TextSize = 16
	renameTitle.Font = Enum.Font.GothamBold
	renameTitle.TextXAlignment = Enum.TextXAlignment.Left
	renameTitle.Parent = renamePopup

	local renameInput = Instance.new("TextBox")
	renameInput.Name = "Input"
	renameInput.Size = UDim2.new(1, -20, 0, 36)
	renameInput.Position = UDim2.new(0, 10, 0, 40)
	renameInput.BackgroundColor3 = Colors.SlotBg
	renameInput.Text = ""
	renameInput.PlaceholderText = "Enter new name..."
	renameInput.TextColor3 = Colors.TextPrimary
	renameInput.PlaceholderColor3 = Colors.TextMuted
	renameInput.TextSize = 14
	renameInput.Font = Enum.Font.Gotham
	renameInput.ClearTextOnFocus = false
	renameInput.ZIndex = 16
	renameInput.Parent = renamePopup
	UIFramework.addCorner(renameInput, 6)

	local renameConfirmBtn = Instance.new("TextButton")
	renameConfirmBtn.Name = "ConfirmBtn"
	renameConfirmBtn.Size = UDim2.new(0.48, 0, 0, 32)
	renameConfirmBtn.Position = UDim2.new(0, 10, 1, -42)
	renameConfirmBtn.BackgroundColor3 = Colors.Success
	renameConfirmBtn.Text = "Rename"
	renameConfirmBtn.TextColor3 = Colors.Background
	renameConfirmBtn.TextSize = 13
	renameConfirmBtn.Font = Enum.Font.GothamBold
	renameConfirmBtn.ZIndex = 16
	renameConfirmBtn.Parent = renamePopup
	UIFramework.addCorner(renameConfirmBtn, 6)

	local renameCancelBtn = Instance.new("TextButton")
	renameCancelBtn.Name = "CancelBtn"
	renameCancelBtn.Size = UDim2.new(0.48, 0, 0, 32)
	renameCancelBtn.Position = UDim2.new(0.52, 0, 1, -42)
	renameCancelBtn.BackgroundColor3 = Colors.SlotBg
	renameCancelBtn.Text = "Cancel"
	renameCancelBtn.TextColor3 = Colors.TextSecondary
	renameCancelBtn.TextSize = 13
	renameCancelBtn.Font = Enum.Font.GothamMedium
	renameCancelBtn.ZIndex = 16
	renameCancelBtn.Parent = renamePopup
	UIFramework.addCorner(renameCancelBtn, 6)

	ui.renamePopup = renamePopup
	ui.renameInput = renameInput
	ui.renameTargetSlot = nil

	renameConfirmBtn.MouseButton1Click:Connect(function()
		local newName = renameInput.Text
		if newName and #newName > 0 and ui.renameTargetSlot then
			SaveMenu.renameSlot(ui.renameTargetSlot, newName)
		end
		renamePopup.Visible = false
		renameInput.Text = ""
	end)

	renameCancelBtn.MouseButton1Click:Connect(function()
		renamePopup.Visible = false
		renameInput.Text = ""
	end)

	-- Register with MenuManager
	MenuManager.registerMenu({
		id = "saveMenu",
		frame = menu,
		layer = MenuManager.Layer.FLOATING_POPUP,
		onOpen = function()
			UIState.state.saveMenuOpen = true
			-- Sound effect
			if UIFramework.SoundManager then
				UIFramework.SoundManager.playPopupOpen()
			end
			-- Show focus mode (background overlay)
			if state.focusMode then
				state.focusMode.show()
			end
			SaveMenu.refreshSlots()
		end,
		onClose = function()
			UIState.state.saveMenuOpen = false
			-- Sound effect
			if UIFramework.SoundManager then
				UIFramework.SoundManager.playPopupClose()
			end
			-- Hide focus mode
			if state.focusMode then
				state.focusMode.hide()
			end
			-- Also close any sub-popups
			if ui.switchConfirmPopup then
				ui.switchConfirmPopup.Visible = false
			end
			if ui.slotActionsPopup then
				ui.slotActionsPopup.Visible = false
			end
			if ui.renamePopup then
				ui.renamePopup.Visible = false
			end
		end,
	})

	-- Use MenuManager API for proper coordination with other menus
	local api = MenuManager.createAPI("saveMenu")
	SaveMenu.open = api.open
	SaveMenu.close = api.close
	SaveMenu.toggle = api.toggle
	SaveMenu.isOpen = api.isOpen
end

-- ============================================================================
-- REFRESH SLOTS
-- ============================================================================
function SaveMenu.refreshSlots()
	local ui = UIState.ui
	local Colors = UIState.Colors

	if not ui.saveSlotList then return end

	-- Clear slot cards only (preserve UIListLayout, UIPadding, etc.)
	for _, child in ipairs(ui.saveSlotList:GetChildren()) do
		if child:IsA("Frame") and child.Name:find("Slot") then
			child:Destroy()
		end
	end

	-- Fetch slot data from server
	if not GetSaveSlots then
		warn("[SaveMenu] GetSaveSlots remote not found")
		return
	end

	local slotData = GetSaveSlots:InvokeServer()
	if not slotData then
		warn("[SaveMenu] Failed to get slot data")
		return
	end

	local usedCount = 0
	local activeSlot = slotData.activeSlot or 1

	-- Update UIState
	UIState.state.activeSlot = activeSlot

	-- Create slot cards 1-3
	for i = 1, CONFIG.MAX_SLOTS do
		local slot = slotData.slots and slotData.slots[i]
		if slot and not slot.isEmpty then
			usedCount = usedCount + 1
		end
		SaveMenu.createSlotCard({
			slotIndex = i,
			name = slot and slot.name or ("Slot " .. i),
			objectCount = slot and slot.objectCount,
			savedAt = slot and slot.savedAt,
			isEmpty = not slot or slot.isEmpty,
			isPremium = slot and slot.isPremium,
			isLocked = slot and slot.isLocked,
			isActive = (i == activeSlot),
		})
	end

	-- Update header text with slot info (if available)
	if ui.saveSlotCount then
		ui.saveSlotCount.Text = "Saved Builds (" .. usedCount .. "/3)"
	end
end

-- ============================================================================
-- CREATE SLOT CARD (uses template from DoneScreens)
-- ============================================================================
function SaveMenu.createSlotCard(data)
	local ui = UIState.ui
	local Colors = UIState.Colors

	-- Clone from template
	if not ui.slotTemplate then
		warn("[SaveMenu] No slot template available!")
		return nil
	end

	local card = ui.slotTemplate:Clone()
	card.Name = "Slot_" .. data.slotIndex
	card.LayoutOrder = data.slotIndex
	card.Parent = ui.saveSlotList

	-- Highlight active slot
	if data.isActive then
		card.BackgroundColor3 = Color3.fromRGB(50, 70, 50)
		-- Add active stroke
		local existingStroke = card:FindFirstChildOfClass("UIStroke")
		if existingStroke then
			existingStroke.Color = Colors.Success
			existingStroke.Thickness = 2
		else
			UIFramework.addStroke(card, Colors.Success, 2)
		end
	end

	-- Update Icon text
	local iconFrame = card:FindFirstChild("Icon")
	local iconText = iconFrame and iconFrame:FindFirstChild("IconText")
	if iconText then
		if data.isLocked then
			iconText.Text = "$"
			iconText.TextColor3 = Color3.fromRGB(255, 200, 50)
		elseif data.isEmpty then
			iconText.Text = tostring(data.slotIndex)
			iconText.TextColor3 = Colors.TextMuted
		else
			iconText.Text = tostring(data.slotIndex)
			iconText.TextColor3 = Colors.Success
		end
	end

	-- Update Name label
	local nameLabel = card:FindFirstChild("Name")
	if nameLabel then
		local displayName = data.name
		if data.isActive then
			displayName = displayName .. " (Active)"
		end
		nameLabel.Text = displayName
		nameLabel.TextColor3 = data.isActive and Colors.Success or (data.isLocked and Colors.TextMuted or Colors.TextPrimary)
	end

	-- Update ObjectCount label
	local objectCountLabel = card:FindFirstChild("ObjectCount")
	if objectCountLabel then
		if data.objectCount and not data.isEmpty then
			objectCountLabel.Text = data.objectCount .. " blocks"
			objectCountLabel.Visible = true
		else
			objectCountLabel.Text = "Empty"
			objectCountLabel.Visible = true
		end
	end

	-- Update Date label
	local dateLabel = card:FindFirstChild("Date")
	if dateLabel then
		if data.savedAt and not data.isEmpty then
			dateLabel.Text = formatDate(data.savedAt)
			dateLabel.Visible = true
		else
			dateLabel.Text = ""
			dateLabel.Visible = false
		end
	end

	-- Handle locked slots (slot 3 purchase)
	if data.isLocked then
		-- Create lock overlay
		local lockOverlay = Instance.new("Frame")
		lockOverlay.Name = "LockOverlay"
		lockOverlay.Size = UDim2.new(1, 0, 1, 0)
		lockOverlay.BackgroundColor3 = Color3.new(0, 0, 0)
		lockOverlay.BackgroundTransparency = 0.6
		lockOverlay.ZIndex = 2
		lockOverlay.Parent = card
		UIFramework.addCorner(lockOverlay, 8)

		-- Buy button for slot 3
		local buyBtn = Instance.new("TextButton")
		buyBtn.Name = "BuyBtn"
		buyBtn.Size = UDim2.new(0.4, 0, 0.5, 0)
		buyBtn.Position = UDim2.new(0.5, 0, 0.5, 0)
		buyBtn.AnchorPoint = Vector2.new(0.5, 0.5)
		buyBtn.BackgroundColor3 = Color3.fromRGB(255, 200, 50)
		buyBtn.Text = "Buy Slot 3"
		buyBtn.TextColor3 = Color3.fromRGB(30, 30, 30)
		buyBtn.TextScaled = true
		buyBtn.Font = Enum.Font.GothamBold
		buyBtn.ZIndex = 3
		buyBtn.Parent = card
		UIFramework.addCorner(buyBtn, 6)

		buyBtn.MouseButton1Click:Connect(function()
			SaveMenu.purchaseSlot3()
		end)

		-- Hide action button for locked slots
		local actionBtn = card:FindFirstChild("ActionBtn")
		if actionBtn then
			actionBtn.Visible = false
		end
	else
		-- Wire up ActionBtn
		local actionBtn = card:FindFirstChild("ActionBtn")
		if actionBtn then
			actionBtn.MouseButton1Click:Connect(function()
				SaveMenu.showSlotActions(data.slotIndex, data.isEmpty, data.name)
			end)
		end

		-- Wire up ClickArea
		local clickArea = card:FindFirstChild("ClickArea")
		if clickArea then
			local normalBg = data.isActive and Color3.fromRGB(50, 70, 50) or card.BackgroundColor3

			clickArea.MouseEnter:Connect(function()
				UIFramework.smoothTween(card, { BackgroundColor3 = Colors.SlotHover }):Play()
			end)
			clickArea.MouseLeave:Connect(function()
				UIFramework.smoothTween(card, { BackgroundColor3 = normalBg }):Play()
			end)

			clickArea.MouseButton1Click:Connect(function()
				-- If switching to a different slot
				if data.slotIndex ~= UIState.state.activeSlot then
					SaveMenu.switchToSlot(data.slotIndex)
				end
			end)
		end
	end

	return card
end

-- ============================================================================
-- SLOT ACTIONS
-- ============================================================================
function SaveMenu.showSlotActions(slotIndex, isEmpty, currentName)
	local ui = UIState.ui

	-- If slot is empty, just save to it
	if isEmpty then
		SaveMenu.saveToSlot(slotIndex)
		return
	end

	-- Show actions popup for non-empty slots
	if ui.slotActionsPopup then
		ui.actionsTargetSlot = slotIndex

		-- Find the slot card to position popup near it
		local slotCard = ui.saveSlotList:FindFirstChild("Slot_" .. slotIndex)
		if slotCard then
			-- Position popup to the left of the action button
			local cardPos = slotCard.AbsolutePosition
			local cardSize = slotCard.AbsoluteSize
			local menuPos = ui.saveMenu.AbsolutePosition

			-- Calculate relative position within the menu
			local relativeY = (cardPos.Y - menuPos.Y) + (cardSize.Y / 2) - 45
			ui.slotActionsPopup.Position = UDim2.new(1, -160, 0, math.max(70, relativeY))
		end

		ui.slotActionsPopup.Visible = true
	end
end

function SaveMenu.promptRename(slotIndex)
	local ui = UIState.ui

	if ui.renamePopup and ui.renameInput then
		ui.renameTargetSlot = slotIndex
		ui.renameInput.Text = ""
		ui.renamePopup.Visible = true
		-- Focus the text input
		ui.renameInput:CaptureFocus()
	end
end

function SaveMenu.renameSlot(slotIndex, newName)
	-- Try to get remote if not cached
	if not RenameSlot and Remotes then
		RenameSlot = Remotes:FindFirstChild("RenameSlot")
	end

	if not RenameSlot then
		Toast.error("Rename not available", 2)
		warn("[SaveMenu] RenameSlot remote not found")
		return
	end

	Toast.loading("Renaming...", 2)

	local success, err = RenameSlot:InvokeServer(slotIndex, newName)

	if success then
		Toast.success("Renamed to: " .. newName, 2)
		SaveMenu.refreshSlots()
	else
		Toast.error("Rename failed", 2)
		warn("[SaveMenu] Rename failed:", err)
	end
end

function SaveMenu.deleteSlot(slotIndex)
	-- Try to get remote if not cached
	if not DeleteSlot and Remotes then
		DeleteSlot = Remotes:FindFirstChild("DeleteSlot")
	end

	if not DeleteSlot then
		Toast.error("Delete not available", 2)
		warn("[SaveMenu] DeleteSlot remote not found")
		return
	end

	Toast.loading("Deleting...", 2)

	local success, err = DeleteSlot:InvokeServer(slotIndex)

	if success then
		Toast.success("Slot deleted!", 2)
		SaveMenu.refreshSlots()
	else
		Toast.error("Delete failed", 2)
		warn("[SaveMenu] Delete failed:", err)
	end
end

function SaveMenu.saveToSlot(slotIndex)
	local ui = UIState.ui
	UIState.state.isSaving = true

	-- Update button text to show saving (find TextLabel inside ImageButton)
	local saveBtnText = ui.saveCurrentBtn and ui.saveCurrentBtn:FindFirstChildWhichIsA("TextLabel")
	if saveBtnText then
		saveBtnText.Text = "Saving..."
	end

	Toast.loading("Saving to slot " .. slotIndex .. "...", 3)

	-- Pass nil for name to preserve existing name (server will use default if slot is new)
	local success, err = SaveToSlot:InvokeServer(slotIndex, nil)

	UIState.state.isSaving = false

	if saveBtnText then
		saveBtnText.Text = "Save Build"
	end

	if success then
		-- Reset dirty flag after successful save
		UIState.state.hasUnsavedChanges = false
		Toast.success("Saved to slot " .. slotIndex .. "!", 2)
		SaveMenu.refreshSlots()
	else
		Toast.error("Failed to save", 3)
		warn("[SaveMenu] Save failed:", err)
	end
end

function SaveMenu.loadFromSlot(slotIndex)
	UIState.state.isLoading = true
	UIState.state.isLoadingSlot = true  -- Ignore change events during load

	Toast.loading("Loading slot " .. slotIndex .. "...", 3)

	local success, err = LoadFromSlot:InvokeServer(slotIndex)

	UIState.state.isLoading = false

	if success then
		-- Reset dirty flag after loading (loaded state is now the "saved" state)
		UIState.state.hasUnsavedChanges = false
		Toast.success("Slot " .. slotIndex .. " loaded!", 2)
		SaveMenu.close()

		-- Keep isLoadingSlot true briefly to catch delayed events
		task.delay(1, function()
			UIState.state.isLoadingSlot = false
		end)
	else
		UIState.state.isLoadingSlot = false
		Toast.error("Failed to load slot", 3)
		warn("[SaveMenu] Load failed:", err)
	end
end

function SaveMenu.showSlotPicker()
	-- Save to the active slot
	local activeSlot = UIState.state.activeSlot or 1
	SaveMenu.saveToSlot(activeSlot)
end

function SaveMenu.clearPlot()
	-- Get ClearPlot remote
	local ClearPlot = Remotes and Remotes:FindFirstChild("ClearPlot")
	if not ClearPlot then
		warn("[SaveMenu] ClearPlot remote not found!")
		return
	end

	UIState.state.isLoadingSlot = true  -- Ignore change events during clear

	local success, err = ClearPlot:InvokeServer()

	-- Keep flag true briefly to catch delayed events
	task.delay(1, function()
		UIState.state.isLoadingSlot = false
	end)

	if not success then
		warn("[SaveMenu] Clear failed:", err)
	else
		-- Clearing IS a change (now empty vs saved state)
		UIState.state.hasUnsavedChanges = true
	end
end

function SaveMenu.setActiveSlot(slotIndex)
	-- Get SetActiveSlot remote
	local SetActiveSlot = Remotes and Remotes:FindFirstChild("SetActiveSlot")
	if not SetActiveSlot then
		warn("[SaveMenu] SetActiveSlot remote not found!")
		return false
	end

	local success, err = SetActiveSlot:InvokeServer(slotIndex)
	if success then
		UIState.state.activeSlot = slotIndex
		return true
	else
		warn("[SaveMenu] Set active slot failed:", err)
		return false
	end
end

function SaveMenu.switchToSlot(slotIndex)
	local ui = UIState.ui

	-- Block if already loading
	if UIState.state.isLoadingSlot then
		Toast.loading("Loading in progress...", 2)
		return
	end

	-- Check cooldown
	local timeSinceLastSwitch = tick() - lastSwitchTime
	if timeSinceLastSwitch < CONFIG.SWITCH_COOLDOWN then
		local remaining = math.ceil(CONFIG.SWITCH_COOLDOWN - timeSinceLastSwitch)
		Toast.warning("Wait " .. remaining .. "s before switching", 1.5)
		return
	end

	-- Only show confirmation if there are unsaved changes
	if UIState.state.hasUnsavedChanges then
		-- Show confirmation popup
		ui.pendingSwitchSlot = slotIndex
		ui.switchConfirmPopup.Visible = true
	else
		-- No changes, switch directly
		SaveMenu.doSwitch(slotIndex)
	end
end

function SaveMenu.doSwitch(slotIndex)
	-- Record switch time for cooldown
	lastSwitchTime = tick()

	-- First set as active slot
	local success = SaveMenu.setActiveSlot(slotIndex)
	if not success then return end

	-- Then load the build from that slot (clears current + places saved)
	SaveMenu.loadFromSlot(slotIndex)

	-- Refresh UI
	SaveMenu.refreshSlots()
end

function SaveMenu.purchaseSlot3()
	-- Get PurchaseSlot3 remote
	local PurchaseSlot3 = Remotes and Remotes:FindFirstChild("PurchaseSlot3")
	if not PurchaseSlot3 then
		warn("[SaveMenu] PurchaseSlot3 remote not found!")
		return
	end

	-- TODO: Show confirmation dialog
	print("[SaveMenu] Attempting to purchase slot 3...")

	local success, err = PurchaseSlot3:InvokeServer()
	if success then
		print("[SaveMenu] Slot 3 purchased successfully!")
		SaveMenu.refreshSlots() -- Refresh to show unlocked slot
	else
		warn("[SaveMenu] Purchase failed:", err)
	end
end

return SaveMenu
