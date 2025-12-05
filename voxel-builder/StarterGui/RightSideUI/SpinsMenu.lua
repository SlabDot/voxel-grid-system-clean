--[[
	SpinsMenu - Spin wheel placeholder

	Based on UI design - shows spin wheel with spin count and purchase options.
	Easy to customize with background images and custom assets.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UIFramework = require(ReplicatedStorage.UIFramework.UIFramework)
local MenuManager = UIFramework.MenuManager
local UI = UIFramework.UIComponents
local Toast = UIFramework.Toast

local SpinsMenu = {}

-- UIState is passed during create()
local UIState = nil

-- ============================================================================
-- CONFIGURATION (Easy to customize)
-- ============================================================================
local CONFIG = {
	-- Menu dimensions
	MENU_WIDTH = 400,
	MENU_HEIGHT = 450,

	-- Custom assets (replace with your rbxassetid)
	BACKGROUND_IMAGE = "",  -- "rbxassetid://xxx" for custom background
	WHEEL_IMAGE = "",       -- "rbxassetid://xxx" for spin wheel graphic

	-- Colors
	HEADER_COLOR = Color3.fromRGB(220, 160, 0),  -- Gold
	ACCENT_COLOR = Color3.fromRGB(255, 200, 50),
	SPIN_BUTTON_COLOR = Color3.fromRGB(0, 200, 100),
}

-- ============================================================================
-- CREATE
-- ============================================================================
function SpinsMenu.create(uiState)
	UIState = uiState
	local Colors = UIState.Colors
	local ui = UIState.ui

	-- Main popup frame
	local menu = Instance.new("Frame")
	menu.Name = "SpinsMenu"
	menu.Size = UDim2.new(0, CONFIG.MENU_WIDTH, 0, CONFIG.MENU_HEIGHT)
	menu.Position = UDim2.new(0.5, 0, 0.5, 0)
	menu.AnchorPoint = Vector2.new(0.5, 0.5)
	menu.BackgroundColor3 = Colors.Background
	menu.BackgroundTransparency = 0.05
	menu.Visible = false
	menu.Parent = ui.screenGui

	UIFramework.addCorner(menu, 12)
	UIFramework.addStroke(menu, Colors.SlotBorder, 2)

	ui.spinsMenu = menu
	UIFramework.registerComponent("SpinsMenu", menu)

	-- Optional background image
	if CONFIG.BACKGROUND_IMAGE ~= "" then
		UIFramework.createBackgroundImage(menu, CONFIG.BACKGROUND_IMAGE, 0.3)
	end

	-- Header (using UIFramework helper - replaces ~60 lines)
	UIFramework.createPopupHeader({
		title = "Spin Wheel",
		icon = "O",
		headerColor = CONFIG.HEADER_COLOR,
		onClose = function() SpinsMenu.close() end,
		parent = menu,
	})

	-- Wheel area (placeholder)
	local wheelArea = Instance.new("Frame")
	wheelArea.Name = "WheelArea"
	wheelArea.Size = UDim2.new(0, 200, 0, 200)
	wheelArea.Position = UDim2.new(0.5, 0, 0, 70)
	wheelArea.AnchorPoint = Vector2.new(0.5, 0)
	wheelArea.BackgroundColor3 = Colors.Panel
	wheelArea.Parent = menu
	UIFramework.addCorner(wheelArea, 100)  -- Circle

	if CONFIG.WHEEL_IMAGE ~= "" then
		UIFramework.createImage({
			image = CONFIG.WHEEL_IMAGE,
			size = UDim2.new(1, 0, 1, 0),
			cornerRadius = 100,
			parent = wheelArea,
		})
	else
		local wheelText = Instance.new("TextLabel")
		wheelText.Size = UDim2.new(1, 0, 1, 0)
		wheelText.BackgroundTransparency = 1
		wheelText.Text = "WHEEL"
		wheelText.TextColor3 = Colors.TextMuted
		wheelText.TextScaled = true
		wheelText.Font = Enum.Font.GothamBold
		wheelText.Parent = wheelArea
	end

	-- Spins count
	local spinsDisplay = Instance.new("Frame")
	spinsDisplay.Name = "SpinsDisplay"
	spinsDisplay.Size = UDim2.new(0, 150, 0, 50)
	spinsDisplay.Position = UDim2.new(0.5, 0, 0, 285)
	spinsDisplay.AnchorPoint = Vector2.new(0.5, 0)
	spinsDisplay.BackgroundColor3 = Colors.Panel
	spinsDisplay.Parent = menu
	UIFramework.addCorner(spinsDisplay, 8)

	UI.createLabel({
		name = "Label",
		text = "Spins: 0",
		size = UDim2.new(1, 0, 1, 0),
		color = CONFIG.ACCENT_COLOR,
		font = Enum.Font.GothamBold,
		alignX = Enum.TextXAlignment.Center,
		minSize = 16, maxSize = 24,
		parent = spinsDisplay,
	})
	ui.spinsCountLabel = spinsDisplay:FindFirstChild("Label")

	-- Spin button
	local spinBtn = UI.createButton({
		name = "SpinBtn",
		size = UDim2.new(0, 180, 0, 45),
		position = UDim2.new(0.5, 0, 0, 350),
		anchor = Vector2.new(0.5, 0),
		bgColor = CONFIG.SPIN_BUTTON_COLOR,
		text = "SPIN!",
		textColor = Color3.new(1, 1, 1),
		cornerRadius = 8, minSize = 16, maxSize = 22,
		parent = menu,
	})

	spinBtn.MouseButton1Click:Connect(function()
		Toast.info("Spins coming soon!", 2)
	end)

	-- Purchase buttons
	local buyRow = Instance.new("Frame")
	buyRow.Name = "BuyRow"
	buyRow.Size = UDim2.new(1, -40, 0, 40)
	buyRow.Position = UDim2.new(0.5, 0, 1, -55)
	buyRow.AnchorPoint = Vector2.new(0.5, 0)
	buyRow.BackgroundTransparency = 1
	buyRow.Parent = menu

	local buy3 = UI.createButton({
		name = "Buy3",
		size = UDim2.new(0.48, 0, 1, 0),
		position = UDim2.new(0, 0, 0, 0),
		bgColor = CONFIG.ACCENT_COLOR,
		text = "x3 - R$ 50",
		textColor = Colors.Background,
		cornerRadius = 6, minSize = 11, maxSize = 14,
		parent = buyRow,
	})

	local buy10 = UI.createButton({
		name = "Buy10",
		size = UDim2.new(0.48, 0, 1, 0),
		position = UDim2.new(0.52, 0, 0, 0),
		bgColor = CONFIG.ACCENT_COLOR,
		text = "x10 - R$ 150",
		textColor = Colors.Background,
		cornerRadius = 6, minSize = 11, maxSize = 14,
		parent = buyRow,
	})

	buy3.MouseButton1Click:Connect(function()
		Toast.info("Spins coming soon!", 2)
	end)

	buy10.MouseButton1Click:Connect(function()
		Toast.info("Spins coming soon!", 2)
	end)

	-- Prepare popup animations
	UIFramework.preparePopup(menu)

	-- Register with MenuManager
	MenuManager.registerMenu({
		id = "spinsMenu",
		frame = menu,
		layer = MenuManager.Layer.FLOATING_POPUP,
		onOpen = function()
			UIState.state.spinsMenuOpen = true
		end,
		onClose = function()
			UIState.state.spinsMenuOpen = false
		end,
	})

	-- Use MenuManager API
	local api = MenuManager.createAPI("spinsMenu")
	SpinsMenu.open = api.open
	SpinsMenu.close = api.close
	SpinsMenu.toggle = api.toggle
	SpinsMenu.isOpen = api.isOpen
end

-- Update spins count display
function SpinsMenu.updateSpinsCount(count)
	local ui = UIState.ui
	if ui.spinsCountLabel then
		ui.spinsCountLabel.Text = "Spins: " .. count
	end
end

return SpinsMenu
