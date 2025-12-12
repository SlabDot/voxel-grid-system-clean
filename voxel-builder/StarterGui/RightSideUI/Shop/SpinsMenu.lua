--[[
	SpinsMenu - Spin Wheel with scene-based UI

	Uses SceneUI to load the SpinWheel from DoneScreens folder.
	Features weighted prize selection and satisfying spin animation.

	Framework Integration:
	- Uses Grid system for positioning (above MainToolbar)
	- Uses LayoutDefaults for responsive sizing
	- Uses Theme colors for consistent styling
	- Uses UIFramework animations and sound effects

	Scene UI Structure (in StarterGui/DoneScreens/SpinWheel):
	- SpinWheel [Frame]
	  - Wheel.Main [Frame] - The spinning part (rotate this)
	  - Wheel.SelectorIcon - Arrow pointing to winner (stays fixed)
	  - SpinButton - "Spin [X]" button
	  - CloseButton - X button
	  - RbxButton (2x) - Purchase buttons for x3 and x10 spins
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UIFramework = require(ReplicatedStorage.UIFramework.UIFramework)
local SceneUI = UIFramework.SceneUI
local MenuManager = UIFramework.MenuManager
local Toast = UIFramework.Toast
local Theme = UIFramework.Theme
local Grid = UIFramework.Grid

-- Load rewards config
local RewardsConfig = require(ReplicatedStorage:WaitForChild("BuildingConfig"):WaitForChild("RewardsConfig"))

-- Remotes (set during create)
local Remotes = nil
local GetRewardData = nil
local SpinWheelRemote = nil
local BuyCurrencyItem = nil
local RewardDataChanged = nil

local SpinsMenu = {}

-- UIState is passed during create()
local UIState = nil

-- Internal state
local state = {
	spins = 0,              -- Current spin count
	lastFreeSpin = 0,       -- Timestamp of last free spin
	isSpinning = false,     -- Prevent multiple spins
	frame = nil,            -- Cloned SpinWheel frame
	wheelMain = nil,        -- Reference to spinning wheel part
	focusMode = nil,        -- Focus mode (background + zoom) from UIFramework
}

-- Connections for cleanup
local connections = {}

-- ============================================================================
-- CONFIGURATION
-- ============================================================================
local CONFIG = {
	-- Scene UI name (in DoneScreens folder)
	SCENE_NAME = "SpinWheel",

	-- Grid positioning (24 columns x 48 rows)
	-- Popup is centered, positioned above MainToolbar
	GRID = {
		colSpan = 14,       -- Width in grid columns (out of 24) - BIGGER
		rowSpan = 32,       -- Height in grid rows (out of 48) - BIGGER
		topOffset = 4,      -- Offset from top in rows - closer to top
	},

	-- Responsive sizing per device (fallback if grid doesn't work well)
	SIZE_PRESET = "medium",  -- Uses LayoutDefaults.MenuPresets

	-- Spin animation settings
	SPIN_DURATION = 2.5,    -- How long the spin takes (matches sound better)
	SPIN_ROTATIONS = 4,     -- How many full rotations before landing
	SPIN_EASING = Enum.EasingStyle.Quart,

	-- Prize slots (6 slots, 60° each) - colors map to wheel UI
	-- Loaded from RewardsConfig
	PRIZE_COLORS = { "Purple", "Cyan", "Orange", "Purple", "Cyan", "Orange" },
}

-- ============================================================================
-- PRIZE ROTATION HELPERS
-- ============================================================================
-- Calculate the target rotation to land on a specific prize index (1-6)
local function getTargetRotation(prizeIndex)
	-- Each slot is 60 degrees (6 slots)
	-- Prize index 1 = slot 0 at 0°, prize index 2 = slot 1 at 60°, etc.
	local slotDegrees = ((prizeIndex - 1) % 6) * 60

	-- Add some randomness within the slot (±20° within the 60° slot)
	local slotOffset = math.random(-20, 20)

	-- Target is the opposite of the slot's position (to bring it to top)
	local targetDegrees = (360 - slotDegrees + slotOffset) % 360

	return targetDegrees
end

-- Check if free spin is available
local function canUseFreeeSpin()
	local now = os.time()
	local cooldown = RewardsConfig.spins.freeSpinCooldown or 3600
	return (now - state.lastFreeSpin) >= cooldown
end

-- Get time until next free spin
local function getFreeeSpinCooldownRemaining()
	local now = os.time()
	local cooldown = RewardsConfig.spins.freeSpinCooldown or 3600
	local remaining = cooldown - (now - state.lastFreeSpin)
	return math.max(0, remaining)
end

-- ============================================================================
-- WIN POPUP
-- ============================================================================
local winPopup = nil

local function showWinPopup(prizeName)
	local Colors = UIState.Colors

	-- Remove existing popup if any
	if winPopup then
		winPopup:Destroy()
		winPopup = nil
	end

	-- Create win popup (high ZIndex to appear on top of wheel)
	winPopup = Instance.new("Frame")
	winPopup.Name = "WinPopup"
	winPopup.Size = UDim2.new(0, 280, 0, 120)
	winPopup.Position = UDim2.new(0.5, 0, 0.5, 0)
	winPopup.AnchorPoint = Vector2.new(0.5, 0.5)
	winPopup.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
	winPopup.BackgroundTransparency = 0.1
	winPopup.ZIndex = 100
	winPopup.Parent = state.frame

	UIFramework.addCorner(winPopup, 16)

	-- Golden border stroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(255, 200, 50)
	stroke.Thickness = 3
	stroke.Parent = winPopup

	-- "YOU WON!" text
	local titleLabel = Instance.new("TextLabel")
	titleLabel.Name = "Title"
	titleLabel.Size = UDim2.new(1, 0, 0, 40)
	titleLabel.Position = UDim2.new(0, 0, 0, 10)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Text = "YOU WON!"
	titleLabel.TextColor3 = Color3.fromRGB(255, 215, 0)
	titleLabel.TextScaled = true
	titleLabel.Font = Enum.Font.GothamBlack
	titleLabel.ZIndex = 101
	titleLabel.Parent = winPopup

	-- Prize name
	local prizeLabel = Instance.new("TextLabel")
	prizeLabel.Name = "Prize"
	prizeLabel.Size = UDim2.new(1, -20, 0, 35)
	prizeLabel.Position = UDim2.new(0.5, 0, 0, 50)
	prizeLabel.AnchorPoint = Vector2.new(0.5, 0)
	prizeLabel.BackgroundTransparency = 1
	prizeLabel.Text = prizeName
	prizeLabel.TextColor3 = Color3.new(1, 1, 1)
	prizeLabel.TextScaled = true
	prizeLabel.Font = Enum.Font.GothamBold
	prizeLabel.ZIndex = 101
	prizeLabel.Parent = winPopup

	-- Collect button
	local collectBtn = Instance.new("TextButton")
	collectBtn.Name = "CollectBtn"
	collectBtn.Size = UDim2.new(0, 120, 0, 32)
	collectBtn.Position = UDim2.new(0.5, 0, 1, -12)
	collectBtn.AnchorPoint = Vector2.new(0.5, 1)
	collectBtn.BackgroundColor3 = Color3.fromRGB(0, 180, 80)
	collectBtn.Text = "Collect!"
	collectBtn.TextColor3 = Color3.new(1, 1, 1)
	collectBtn.TextScaled = true
	collectBtn.Font = Enum.Font.GothamBold
	collectBtn.AutoButtonColor = false
	collectBtn.ZIndex = 101
	collectBtn.Parent = winPopup

	UIFramework.addCorner(collectBtn, 8)

	-- Scale in animation
	local uiScale = Instance.new("UIScale")
	uiScale.Scale = 0
	uiScale.Parent = winPopup

	local scaleTween = UIFramework.smoothTween(uiScale, { Scale = 1 }, 0.3)
	scaleTween:Play()

	-- Collect button click
	collectBtn.MouseButton1Click:Connect(function()
		if UIFramework.SoundManager then
			UIFramework.SoundManager.playButtonClick()
		end

		-- Scale out animation
		local closeScale = UIFramework.smoothTween(uiScale, { Scale = 0 }, 0.2)
		closeScale:Play()
		closeScale.Completed:Once(function()
			if winPopup then
				winPopup:Destroy()
				winPopup = nil
			end
		end)
	end)

	-- Auto-close after 5 seconds
	task.delay(5, function()
		if winPopup and winPopup.Parent then
			local autoClose = UIFramework.smoothTween(uiScale, { Scale = 0 }, 0.2)
			autoClose:Play()
			autoClose.Completed:Once(function()
				if winPopup then
					winPopup:Destroy()
					winPopup = nil
				end
			end)
		end
	end)
end

-- ============================================================================
-- SPIN LOGIC
-- ============================================================================
local function showBuyPrompt()
	-- Show toast with action to buy spins
	Toast.showWithAction("No spins! Buy some?", "warning", "Buy x1", function()
		SpinsMenu._purchaseSpins("spin_1")
	end, 4)
end

local function doSpin(useFree)
	if state.isSpinning then
		Toast.info("Already spinning!", 1)
		return
	end

	-- Check if using free spin
	if useFree then
		if not canUseFreeeSpin() then
			local remaining = getFreeeSpinCooldownRemaining()
			local mins = math.ceil(remaining / 60)
			Toast.info("Free spin in " .. mins .. " min", 2)
			return
		end
	else
		if state.spins <= 0 then
			showBuyPrompt()
			return
		end
	end

	if not SpinWheelRemote then
		Toast.error("Server not ready")
		return
	end

	state.isSpinning = true

	-- Play spin start sound
	if UIFramework.SoundManager then
		UIFramework.SoundManager.playSpinStart()
	end

	-- Call server to spin (server determines prize)
	local success, message, rewards, prizeIndex, prize = SpinWheelRemote:InvokeServer(useFree)

	if not success then
		state.isSpinning = false
		Toast.info(message or "Spin failed")
		return
	end

	-- Update local state
	if rewards then
		state.spins = rewards.spins or state.spins
		state.lastFreeSpin = rewards.lastFreeSpin or state.lastFreeSpin
	end
	SpinsMenu.updateSpinCount()

	-- Calculate target rotation for server-determined prize
	local targetDegrees = getTargetRotation(prizeIndex)

	-- Play spin animation
	local spinTween = SceneUI.spinTo(state.wheelMain, targetDegrees, {
		spins = CONFIG.SPIN_ROTATIONS,
		duration = CONFIG.SPIN_DURATION,
		easing = CONFIG.SPIN_EASING,
		onComplete = function()
			state.isSpinning = false

			-- Normalize rotation to 0-360 range
			SceneUI.resetRotation(state.wheelMain, true)

			-- Play win sound
			if UIFramework.SoundManager then
				UIFramework.SoundManager.playSpinWin()
			end

			-- Show win popup with prize details
			local rewardText = prize.name
			if prize.coins and prize.coins > 0 then
				rewardText = rewardText .. "\n+" .. prize.coins .. " coins"
			end
			if prize.diamonds and prize.diamonds > 0 then
				rewardText = rewardText .. "\n+" .. prize.diamonds .. " diamonds"
			end
			showWinPopup(rewardText)
		end,
	})

	spinTween:Play()
end

-- ============================================================================
-- PURCHASE LOGIC
-- ============================================================================
function SpinsMenu._purchaseSpins(itemId)
	if not BuyCurrencyItem then
		Toast.error("Server not ready")
		return
	end

	-- Call server to purchase spins with in-game currency
	local success, message = BuyCurrencyItem:InvokeServer(itemId)

	if success then
		Toast.success(message or "Purchase successful!")
		-- Spin count will be updated via RewardDataChanged event
	else
		Toast.error(message or "Purchase failed")
	end
end

-- Load reward data from server
local function loadRewardData()
	if not GetRewardData then return end

	local rewards = GetRewardData:InvokeServer()
	if rewards then
		state.spins = rewards.spins or 0
		state.lastFreeSpin = rewards.lastFreeSpin or 0
		SpinsMenu.updateSpinCount()
	end
end

-- ============================================================================
-- UI UPDATES
-- ============================================================================
function SpinsMenu.updateSpinCount()
	if not state.frame then return end

	-- Update the spin button text
	local spinBtnText = SceneUI.findByPath(state.frame, "SpinButton.TxT")
	if spinBtnText then
		spinBtnText.Text = "Spin [" .. state.spins .. "]"
	end
end

function SpinsMenu.setSpins(count)
	state.spins = count
	SpinsMenu.updateSpinCount()
end

function SpinsMenu.addSpins(amount)
	state.spins = state.spins + amount
	SpinsMenu.updateSpinCount()
end

-- ============================================================================
-- INITIALIZE PRIZE DISPLAY
-- ============================================================================
local function initializePrizeSlots()
	if not state.wheelMain then return end

	-- Get prizes from config
	local prizes = RewardsConfig.spins.prizes

	-- Update prize slot labels with names and chances
	-- The wheel has frames like Purple, Cyan, Orange with HeaderTxT and ValueTxT inside
	for i, prize in ipairs(prizes) do
		local colorName = CONFIG.PRIZE_COLORS[i] or "Purple"

		-- Find the color frame on the wheel
		local colorFrame = state.wheelMain:FindFirstChild(colorName, true)
		if colorFrame then
			local header = colorFrame:FindFirstChild("HeaderTxT", true)
			local value = colorFrame:FindFirstChild("ValueTxT", true)

			if header then
				header.Text = prize.name
			end
			if value then
				value.Text = string.format("%.0f%%", prize.chance)
			end
		end
	end
end

-- ============================================================================
-- APPLY FRAMEWORK STYLING
-- ============================================================================
local function applyFrameworkStyling()
	if not state.frame then return end

	local Colors = UIState.Colors

	-- Position and size using grid system
	local position, size = Grid.gridTopCentered(CONFIG.GRID.colSpan, CONFIG.GRID.rowSpan, CONFIG.GRID.topOffset)
	state.frame.Position = position
	state.frame.Size = size
	state.frame.AnchorPoint = Vector2.new(0.5, 0)

	-- Apply hover effects to buttons using framework patterns
	local function addButtonHover(button, normalColor, hoverColor)
		if not button then return end

		-- Store original color
		local originalBg = button.BackgroundColor3

		connections[button.Name .. "_enter"] = button.MouseEnter:Connect(function()
			UIFramework.smoothTween(button, {
				BackgroundColor3 = hoverColor or Colors.SlotHover
			}, 0.15):Play()
		end)

		connections[button.Name .. "_leave"] = button.MouseLeave:Connect(function()
			UIFramework.smoothTween(button, {
				BackgroundColor3 = normalColor or originalBg
			}, 0.15):Play()
		end)
	end

	-- Wire spin button with hover effect
	local spinButton = state.frame:FindFirstChild("SpinButton", true)
	if spinButton then
		addButtonHover(spinButton, nil, Colors.Success)

		-- Add ripple effect on click (uses paid spin)
		connections.spinClick = spinButton.MouseButton1Click:Connect(function()
			UIFramework.playRippleEffect(spinButton, Colors.Success, 0.35)
			doSpin(false) -- Use paid spin
		end)
	end

	-- Wire free spin button if exists
	local freeSpinButton = state.frame:FindFirstChild("FreeSpinButton", true)
	if freeSpinButton then
		addButtonHover(freeSpinButton, nil, Color3.fromRGB(100, 200, 255))

		connections.freeSpinClick = freeSpinButton.MouseButton1Click:Connect(function()
			UIFramework.playRippleEffect(freeSpinButton, Color3.fromRGB(100, 200, 255), 0.35)
			doSpin(true) -- Use free spin
		end)
	end

	-- Wire close button with hover effect
	local closeButton = state.frame:FindFirstChild("CloseButton", true)
	if closeButton then
		addButtonHover(closeButton, nil, Colors.Danger)

		connections.closeClick = closeButton.MouseButton1Click:Connect(function()
			-- Play click sound
			if UIFramework.SoundManager then
				UIFramework.SoundManager.playButtonClick()
			end
			UIFramework.playRippleEffect(closeButton, Colors.Danger, 0.25)
			SpinsMenu.close()
		end)
	end

	-- Wire purchase buttons
	local rbxButtons = {}
	for _, child in ipairs(state.frame:GetChildren()) do
		if child.Name == "RbxButton" and child:IsA("ImageButton") then
			table.insert(rbxButtons, child)
		end
	end

	-- Sort by position (left to right)
	table.sort(rbxButtons, function(a, b)
		return a.Position.X.Scale < b.Position.X.Scale
	end)

	-- x1 button (left) - uses coins
	if rbxButtons[1] then
		addButtonHover(rbxButtons[1], nil, Colors.Warning)
		connections.buy1 = rbxButtons[1].MouseButton1Click:Connect(function()
			if UIFramework.SoundManager then
				UIFramework.SoundManager.playButtonClick()
			end
			UIFramework.playRippleEffect(rbxButtons[1], Colors.Warning, 0.3)
			SpinsMenu._purchaseSpins("spin_1") -- Buy 1 spin with coins
		end)
	end

	-- x5 button (right) - uses coins
	if rbxButtons[2] then
		addButtonHover(rbxButtons[2], nil, Colors.Warning)
		connections.buy5 = rbxButtons[2].MouseButton1Click:Connect(function()
			if UIFramework.SoundManager then
				UIFramework.SoundManager.playButtonClick()
			end
			UIFramework.playRippleEffect(rbxButtons[2], Colors.Warning, 0.3)
			SpinsMenu._purchaseSpins("spin_5") -- Buy 5 spins with coins
		end)
	end
end

-- ============================================================================
-- UPDATE LAYOUT (Responsive)
-- ============================================================================
local function updateLayout()
	if not state.frame then return end

	-- Recalculate position and size based on viewport
	local position, size = Grid.gridTopCentered(CONFIG.GRID.colSpan, CONFIG.GRID.rowSpan, CONFIG.GRID.topOffset)
	state.frame.Position = position
	state.frame.Size = size
end

-- ============================================================================
-- CREATE
-- ============================================================================
function SpinsMenu.create(uiState)
	UIState = uiState
	local ui = UIState.ui

	-- Setup remotes
	Remotes = ReplicatedStorage:WaitForChild("Remotes", 5)
	if Remotes then
		GetRewardData = Remotes:FindFirstChild("GetRewardData")
		SpinWheelRemote = Remotes:FindFirstChild("SpinWheel")
		BuyCurrencyItem = Remotes:FindFirstChild("BuyCurrencyItem")
		RewardDataChanged = Remotes:FindFirstChild("RewardDataChanged")
	end

	-- Check if scene UI exists
	if not SceneUI.exists(CONFIG.SCENE_NAME) then
		warn("[SpinsMenu] Scene UI '" .. CONFIG.SCENE_NAME .. "' not found in DoneScreens folder")
		warn("[SpinsMenu] Falling back to placeholder mode")

		-- Create a simple placeholder
		SpinsMenu._createPlaceholder(uiState)
		return
	end

	-- Clone the scene UI
	state.frame = SceneUI.cloneAndHideOriginal(CONFIG.SCENE_NAME, ui.screenGui)
	if not state.frame then
		warn("[SpinsMenu] Failed to clone SpinWheel")
		return
	end

	-- Create focus mode (background overlay + zoom animation) using UIFramework
	state.focusMode = UIFramework.createFocusMode(state.frame, ui.screenGui)

	-- Store reference
	ui.spinsMenu = state.frame
	UIFramework.registerComponent("SpinsMenu", state.frame)

	-- Find the spinning wheel part
	state.wheelMain = SceneUI.findByPath(state.frame, "Wheel.Main")
	if not state.wheelMain then
		warn("[SpinsMenu] Could not find Wheel.Main in SpinWheel")
	end

	-- Apply framework styling (position, size, button effects)
	applyFrameworkStyling()

	-- Initialize prize slot display
	initializePrizeSlots()

	-- Prepare popup animations
	UIFramework.preparePopup(state.frame)

	-- Listen for viewport changes
	UIFramework.onViewportChanged("SpinsMenu", function()
		updateLayout()
	end)

	-- Register with MenuManager (FLOATING_POPUP layer = above MainToolbar)
	MenuManager.registerMenu({
		id = "spinsMenu",
		frame = state.frame,
		layer = MenuManager.Layer.FLOATING_POPUP,
		onOpen = function()
			UIState.state.spinsMenuOpen = true
			SpinsMenu.updateSpinCount()

			-- Play popup open sound
			if UIFramework.SoundManager then
				UIFramework.SoundManager.playPopupOpen()
			end

			-- Show focus mode (background overlay + zoom in)
			if state.focusMode then
				state.focusMode.show()
			end
		end,
		onClose = function()
			UIState.state.spinsMenuOpen = false

			-- Play popup close sound
			if UIFramework.SoundManager then
				UIFramework.SoundManager.playPopupClose()
			end

			-- Hide focus mode (background overlay + zoom out)
			if state.focusMode then
				state.focusMode.hide()
			end

			-- Destroy win popup if open
			if winPopup then
				winPopup:Destroy()
				winPopup = nil
			end
		end,
	})

	-- Use MenuManager API
	local api = MenuManager.createAPI("spinsMenu")
	SpinsMenu.open = api.open
	SpinsMenu.close = api.close
	SpinsMenu.toggle = api.toggle
	SpinsMenu.isOpen = api.isOpen

	-- Listen for server updates
	if RewardDataChanged then
		connections.rewardChanged = RewardDataChanged.OnClientEvent:Connect(function(rewards)
			if rewards then
				state.spins = rewards.spins or state.spins
				state.lastFreeSpin = rewards.lastFreeSpin or state.lastFreeSpin
				SpinsMenu.updateSpinCount()
			end
		end)
	end

	-- Load initial data from server
	task.spawn(loadRewardData)

	-- Initial spin count display
	SpinsMenu.updateSpinCount()

	print("[SpinsMenu] Initialized with scene UI and framework integration")
end

-- ============================================================================
-- CLEANUP
-- ============================================================================
function SpinsMenu.cleanup()
	-- Disconnect all connections
	for name, conn in pairs(connections) do
		if conn and typeof(conn) == "RBXScriptConnection" then
			conn:Disconnect()
		end
	end
	connections = {}

	-- Unregister viewport callback
	UIFramework.offViewportChanged("SpinsMenu")

	-- Destroy focus mode (background + zoom)
	if state.focusMode then
		state.focusMode.destroy()
		state.focusMode = nil
	end

	-- Destroy win popup
	if winPopup then
		winPopup:Destroy()
		winPopup = nil
	end
end

-- ============================================================================
-- PLACEHOLDER (Fallback if no scene UI)
-- ============================================================================
function SpinsMenu._createPlaceholder(uiState)
	local Colors = uiState.Colors
	local ui = uiState.ui

	-- Use grid system for positioning
	local position, size = Grid.gridTopCentered(CONFIG.GRID.colSpan, CONFIG.GRID.rowSpan, CONFIG.GRID.topOffset)

	local menu = Instance.new("Frame")
	menu.Name = "SpinsMenu"
	menu.Size = size
	menu.Position = position
	menu.AnchorPoint = Vector2.new(0.5, 0)
	menu.BackgroundColor3 = Colors.Background
	menu.BackgroundTransparency = 0.05
	menu.Visible = false
	menu.Parent = ui.screenGui

	UIFramework.addCorner(menu, Theme.Radius.LG)
	UIFramework.addStroke(menu, Colors.SlotBorder, 2)

	ui.spinsMenu = menu
	state.frame = menu
	UIFramework.registerComponent("SpinsMenu", menu)

	-- Create focus mode (background overlay + zoom animation) using UIFramework
	state.focusMode = UIFramework.createFocusMode(menu, ui.screenGui)

	-- Header
	UIFramework.createPopupHeader({
		title = "Spin Wheel",
		icon = "O",
		headerColor = Color3.fromRGB(220, 160, 0),
		onClose = function() SpinsMenu.close() end,
		parent = menu,
	})

	-- Message
	local msg = Instance.new("TextLabel")
	msg.Size = UDim2.new(1, -40, 0, 80)
	msg.Position = UDim2.new(0.5, 0, 0.5, 10)
	msg.AnchorPoint = Vector2.new(0.5, 0.5)
	msg.BackgroundTransparency = 1
	msg.Text = "Spin Wheel UI not found!\n\nPlace your SpinWheel Frame in:\nStarterGui/DoneScreens/SpinWheel"
	msg.TextColor3 = Colors.TextMuted
	msg.TextScaled = true
	msg.Font = Enum.Font.GothamMedium
	msg.TextWrapped = true
	msg.Parent = menu

	-- Viewport responsive update
	UIFramework.onViewportChanged("SpinsMenu", function()
		local newPos, newSize = Grid.gridTopCentered(CONFIG.GRID.colSpan, CONFIG.GRID.rowSpan, CONFIG.GRID.topOffset)
		menu.Position = newPos
		menu.Size = newSize
	end)

	UIFramework.preparePopup(menu)

	MenuManager.registerMenu({
		id = "spinsMenu",
		frame = menu,
		layer = MenuManager.Layer.FLOATING_POPUP,
		onOpen = function()
			UIState.state.spinsMenuOpen = true
			-- Show focus mode (background overlay + zoom in)
			if state.focusMode then
				state.focusMode.show()
			end
		end,
		onClose = function()
			UIState.state.spinsMenuOpen = false
			-- Hide focus mode (background overlay + zoom out)
			if state.focusMode then
				state.focusMode.hide()
			end
		end,
	})

	local api = MenuManager.createAPI("spinsMenu")
	SpinsMenu.open = api.open
	SpinsMenu.close = api.close
	SpinsMenu.toggle = api.toggle
	SpinsMenu.isOpen = api.isOpen
end

return SpinsMenu
