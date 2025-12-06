--[[
	SpinsMenu - Spin Wheel with scene-based UI

	Uses SceneUI to load the SpinWheel from ForAvilip folder.
	Features weighted prize selection and satisfying spin animation.

	Scene UI Structure (in StarterGui/ForAvilip/SpinWheel):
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

local SpinsMenu = {}

-- UIState is passed during create()
local UIState = nil

-- Internal state
local state = {
	spins = 0,           -- Current spin count
	isSpinning = false,  -- Prevent multiple spins
	frame = nil,         -- Cloned SpinWheel frame
	wheelMain = nil,     -- Reference to spinning wheel part
}

-- Connections for cleanup
local connections = {}

-- ============================================================================
-- CONFIGURATION
-- ============================================================================
local CONFIG = {
	-- Scene UI name (in ForAvilip folder)
	SCENE_NAME = "SpinWheel",

	-- Spin animation settings
	SPIN_DURATION = 4,      -- How long the spin takes
	SPIN_ROTATIONS = 5,     -- How many full rotations before landing
	SPIN_EASING = Enum.EasingStyle.Quart,

	-- Prize slots (6 slots, 60° each)
	-- Slot 0 = top (0°), slot 1 = 60°, etc.
	-- The wheel rotates, so to land on slot N, we rotate to align slot N with the selector
	PRIZES = {
		{ slotIndex = 0, name = "Common",    chance = 40,  color = "Purple", degrees = 0 },
		{ slotIndex = 1, name = "Uncommon",  chance = 25,  color = "Cyan",   degrees = 60 },
		{ slotIndex = 2, name = "Rare",      chance = 20,  color = "Orange", degrees = 120 },
		{ slotIndex = 3, name = "Epic",      chance = 10,  color = "Purple", degrees = 180 },
		{ slotIndex = 4, name = "Legendary", chance = 4,   color = "Cyan",   degrees = 240 },
		{ slotIndex = 5, name = "Jackpot",   chance = 1,   color = "Orange", degrees = 300 },
	},

	-- Slot paths in the scene UI (relative to Wheel.Main)
	-- These are the prize display frames
	SLOT_PATHS = {
		"Purple",   -- Slot 0 (first Purple frame)
		"Cyan",     -- Slot 1 (first Cyan frame)
		"Orange",   -- Slot 2 (first Orange frame)
		"Purple",   -- Slot 3 (there are 2 Purple frames - need to find by position)
		"Cyan",     -- Slot 4
		"Orange",   -- Slot 5
	},
}

-- ============================================================================
-- PRIZE SELECTION (Weighted Random)
-- ============================================================================
local function selectPrize()
	-- Calculate total weight
	local totalWeight = 0
	for _, prize in ipairs(CONFIG.PRIZES) do
		totalWeight = totalWeight + prize.chance
	end

	-- Random selection
	local roll = math.random() * totalWeight
	local cumulative = 0

	for _, prize in ipairs(CONFIG.PRIZES) do
		cumulative = cumulative + prize.chance
		if roll <= cumulative then
			return prize
		end
	end

	-- Fallback to first prize
	return CONFIG.PRIZES[1]
end

-- Calculate the target rotation to land on a specific prize
local function getTargetRotation(prize)
	-- The selector is at the top (0°)
	-- To land on a prize at X degrees, we need to rotate so that slot aligns with top
	-- Since slots are positioned clockwise, we rotate counter-clockwise (negative)
	-- But Rotation property goes clockwise for positive values
	-- So to land on slot at 60°, we need the wheel to be at -60° (or 300°)

	-- Add some randomness within the slot (±25° within the 60° slot)
	local slotOffset = math.random(-20, 20)

	-- Target is the opposite of the slot's position (to bring it to top)
	local targetDegrees = (360 - prize.degrees + slotOffset) % 360

	return targetDegrees
end

-- ============================================================================
-- SPIN LOGIC
-- ============================================================================
local function doSpin()
	if state.isSpinning then
		Toast.info("Already spinning!", 1)
		return
	end

	if state.spins <= 0 then
		Toast.warning("No spins available!", 2)
		return
	end

	state.isSpinning = true
	state.spins = state.spins - 1
	SpinsMenu.updateSpinCount()

	-- Select prize (in production, this should come from server)
	local prize = selectPrize()
	local targetDegrees = getTargetRotation(prize)

	-- Play spin animation
	local spinTween = SceneUI.spinTo(state.wheelMain, targetDegrees, {
		spins = CONFIG.SPIN_ROTATIONS,
		duration = CONFIG.SPIN_DURATION,
		easing = CONFIG.SPIN_EASING,
		onComplete = function()
			state.isSpinning = false

			-- Normalize rotation to 0-360 range
			SceneUI.resetRotation(state.wheelMain, true)

			-- Show result
			Toast.success("You won: " .. prize.name .. "!", 3)

			-- TODO: Award prize via server
			-- local Remotes = ReplicatedStorage:FindFirstChild("Remotes")
			-- if Remotes and Remotes:FindFirstChild("ClaimSpinPrize") then
			--     Remotes.ClaimSpinPrize:FireServer(prize.slotIndex)
			-- end
		end,
	})

	spinTween:Play()

	-- Play sound if available
	if UIFramework.SoundManager then
		UIFramework.SoundManager.play("spin")
	end
end

-- ============================================================================
-- PURCHASE LOGIC
-- ============================================================================
local function purchaseSpins(amount)
	-- TODO: Integrate with Roblox MarketplaceService
	Toast.info("Purchasing " .. amount .. " spins... (Coming soon!)", 2)

	-- For testing, give free spins
	-- state.spins = state.spins + amount
	-- SpinsMenu.updateSpinCount()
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

	-- Update prize slot labels with names and chances
	-- The wheel has frames like Purple, Cyan, Orange with HeaderTxT and ValueTxT inside

	for _, prize in ipairs(CONFIG.PRIZES) do
		-- Find all frames of this color and update based on position
		-- This is simplified - in production you'd map exact paths
		local colorFrame = state.wheelMain:FindFirstChild(prize.color, true)
		if colorFrame then
			local header = colorFrame:FindFirstChild("HeaderTxT", true)
			local value = colorFrame:FindFirstChild("ValueTxT", true)

			if header then
				header.Text = prize.name
			end
			if value then
				value.Text = string.format("%.1f%%", prize.chance)
			end
		end
	end
end

-- ============================================================================
-- CREATE
-- ============================================================================
function SpinsMenu.create(uiState)
	UIState = uiState
	local ui = UIState.ui

	-- Check if scene UI exists
	if not SceneUI.exists(CONFIG.SCENE_NAME) then
		warn("[SpinsMenu] Scene UI '" .. CONFIG.SCENE_NAME .. "' not found in ForAvilip folder")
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

	-- Store reference
	ui.spinsMenu = state.frame
	UIFramework.registerComponent("SpinsMenu", state.frame)

	-- Find the spinning wheel part
	state.wheelMain = SceneUI.findByPath(state.frame, "Wheel.Main")
	if not state.wheelMain then
		warn("[SpinsMenu] Could not find Wheel.Main in SpinWheel")
	end

	-- Initialize prize slot display
	initializePrizeSlots()

	-- Wire close button
	SceneUI.wireCloseButton(state.frame, function()
		SpinsMenu.close()
	end)

	-- Wire spin button
	local spinButton = SceneUI.wireButton(state.frame, "SpinButton", function()
		doSpin()
	end)

	-- Wire purchase buttons (they're both named RbxButton, find by position or parent)
	-- Based on extracted UI, first RbxButton is x3, second is x10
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

	if rbxButtons[1] then
		connections.buy3 = rbxButtons[1].MouseButton1Click:Connect(function()
			purchaseSpins(3)
		end)
	end

	if rbxButtons[2] then
		connections.buy10 = rbxButtons[2].MouseButton1Click:Connect(function()
			purchaseSpins(10)
		end)
	end

	-- Prepare popup animations
	UIFramework.preparePopup(state.frame)

	-- Register with MenuManager
	MenuManager.registerMenu({
		id = "spinsMenu",
		frame = state.frame,
		layer = MenuManager.Layer.FLOATING_POPUP,
		onOpen = function()
			UIState.state.spinsMenuOpen = true
			SpinsMenu.updateSpinCount()
		end,
		onClose = function()
			UIState.state.spinsMenuOpen = false

			-- Cleanup connections
			for name, conn in pairs(connections) do
				if conn and typeof(conn) == "RBXScriptConnection" then
					-- Don't disconnect permanent button connections
				end
			end
		end,
	})

	-- Use MenuManager API
	local api = MenuManager.createAPI("spinsMenu")
	SpinsMenu.open = api.open
	SpinsMenu.close = api.close
	SpinsMenu.toggle = api.toggle
	SpinsMenu.isOpen = api.isOpen

	-- Initial spin count
	SpinsMenu.updateSpinCount()

	print("[SpinsMenu] Initialized with scene UI")
end

-- ============================================================================
-- PLACEHOLDER (Fallback if no scene UI)
-- ============================================================================
function SpinsMenu._createPlaceholder(uiState)
	local Colors = uiState.Colors
	local ui = uiState.ui

	local menu = Instance.new("Frame")
	menu.Name = "SpinsMenu"
	menu.Size = UDim2.new(0, 350, 0, 200)
	menu.Position = UDim2.new(0.5, 0, 0.5, 0)
	menu.AnchorPoint = Vector2.new(0.5, 0.5)
	menu.BackgroundColor3 = Colors.Background
	menu.BackgroundTransparency = 0.05
	menu.Visible = false
	menu.Parent = ui.screenGui

	UIFramework.addCorner(menu, 12)
	UIFramework.addStroke(menu, Colors.SlotBorder, 2)

	ui.spinsMenu = menu
	state.frame = menu
	UIFramework.registerComponent("SpinsMenu", menu)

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
	msg.Text = "Spin Wheel UI not found!\n\nPlace your SpinWheel Frame in:\nStarterGui/ForAvilip/SpinWheel"
	msg.TextColor3 = Colors.TextMuted
	msg.TextScaled = true
	msg.Font = Enum.Font.GothamMedium
	msg.TextWrapped = true
	msg.Parent = menu

	UIFramework.preparePopup(menu)

	MenuManager.registerMenu({
		id = "spinsMenu",
		frame = menu,
		layer = MenuManager.Layer.FLOATING_POPUP,
		onOpen = function() UIState.state.spinsMenuOpen = true end,
		onClose = function() UIState.state.spinsMenuOpen = false end,
	})

	local api = MenuManager.createAPI("spinsMenu")
	SpinsMenu.open = api.open
	SpinsMenu.close = api.close
	SpinsMenu.toggle = api.toggle
	SpinsMenu.isOpen = api.isOpen
end

return SpinsMenu
