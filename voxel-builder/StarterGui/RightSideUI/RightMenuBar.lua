--[[
	RightMenuBar - Vertical icon button grid on right side

	Layout: 3 columns x 6 rows of icon buttons
	First button opens Save Menu, others are placeholders for future features.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UIFramework = require(ReplicatedStorage.UIFramework.UIFramework)
local UI = UIFramework.UIComponents

local RightMenuBar = {}

-- UIState is passed during create()
local UIState = nil

-- Callbacks (set by init.lua)
RightMenuBar.onSaveClick = nil
RightMenuBar.onManageClick = nil
RightMenuBar.onLoyaltyClick = nil
RightMenuBar.onStoreClick = nil
RightMenuBar.onSpinsClick = nil
RightMenuBar.onSettingsClick = nil
RightMenuBar.onSabotageClick = nil
RightMenuBar.onAssetsClick = nil

-- ============================================================================
-- CONFIGURATION
-- ============================================================================
local CONFIG = {
	COLS = 3,
	ROWS = 6,
	BUTTON_SIZE = 44,
	PADDING = 6,
	CORNER_RADIUS = 10,
}

-- Button definitions (3x6 grid = 18 buttons)
local BUTTONS = {
	-- Row 1
	{ id = "save", text = "S", tooltip = "Save", row = 1, col = 1, active = true },
	{ id = "manage", text = "M", tooltip = "Manage", row = 1, col = 2, active = true },
	{ id = "loyalty", text = "L", tooltip = "Loyalty", row = 1, col = 3, active = true },
	-- Row 2
	{ id = "store", text = "$", tooltip = "Store", row = 2, col = 1, active = true },
	{ id = "spins", text = "W", tooltip = "Spins", row = 2, col = 2, active = true },
	{ id = "settings", text = "G", tooltip = "Settings", row = 2, col = 3, active = true },
	-- Row 3
	{ id = "sabotage", text = "X", tooltip = "Sabotage", row = 3, col = 1, active = true },
	{ id = "assets", text = "A", tooltip = "Assets", row = 3, col = 2, active = true },
	{ id = "placeholder8", text = "", row = 3, col = 3, active = false },
	-- Row 4
	{ id = "placeholder9", text = "", row = 4, col = 1, active = false },
	{ id = "placeholder10", text = "", row = 4, col = 2, active = false },
	{ id = "placeholder11", text = "", row = 4, col = 3, active = false },
	-- Row 5
	{ id = "placeholder12", text = "", row = 5, col = 1, active = false },
	{ id = "placeholder13", text = "", row = 5, col = 2, active = false },
	{ id = "placeholder14", text = "", row = 5, col = 3, active = false },
	-- Row 6
	{ id = "placeholder15", text = "", row = 6, col = 1, active = false },
	{ id = "placeholder16", text = "", row = 6, col = 2, active = false },
	{ id = "placeholder17", text = "", row = 6, col = 3, active = false },
}

-- ============================================================================
-- CREATE
-- ============================================================================
function RightMenuBar.create(uiState)
	UIState = uiState
	local Colors = UIState.Colors
	local ui = UIState.ui

	-- Calculate bar size
	local barWidth = (CONFIG.BUTTON_SIZE * CONFIG.COLS) + (CONFIG.PADDING * (CONFIG.COLS + 1))
	local barHeight = (CONFIG.BUTTON_SIZE * CONFIG.ROWS) + (CONFIG.PADDING * (CONFIG.ROWS + 1))

	-- Main container
	local bar = Instance.new("Frame")
	bar.Name = "RightMenuBar"
	bar.Size = UDim2.new(0, barWidth, 0, barHeight)
	bar.Position = UDim2.new(1, -12, 0.5, 0)
	bar.AnchorPoint = Vector2.new(1, 0.5)
	bar.BackgroundColor3 = Colors.Background
	bar.BackgroundTransparency = 0.1
	bar.Parent = ui.screenGui

	UIFramework.addCorner(bar, CONFIG.CORNER_RADIUS)
	UIFramework.addStroke(bar, Colors.SlotBorder, 2)

	ui.rightMenuBar = bar
	UIFramework.registerComponent("RightMenuBar", bar)

	-- Create grid of buttons
	ui.rightMenuButtons = {}
	for _, btnDef in ipairs(BUTTONS) do
		local x = CONFIG.PADDING + (btnDef.col - 1) * (CONFIG.BUTTON_SIZE + CONFIG.PADDING)
		local y = CONFIG.PADDING + (btnDef.row - 1) * (CONFIG.BUTTON_SIZE + CONFIG.PADDING)

		local btn = Instance.new("TextButton")
		btn.Name = btnDef.id .. "Button"
		btn.Size = UDim2.new(0, CONFIG.BUTTON_SIZE, 0, CONFIG.BUTTON_SIZE)
		btn.Position = UDim2.new(0, x, 0, y)
		btn.BackgroundColor3 = btnDef.active and Colors.Panel or Color3.fromRGB(40, 40, 50)
		btn.BackgroundTransparency = btnDef.active and 0 or 0.5
		btn.Text = btnDef.text
		btn.TextColor3 = btnDef.active and Colors.TextPrimary or Colors.TextMuted
		btn.TextScaled = true
		btn.Font = Enum.Font.GothamBold
		btn.AutoButtonColor = false
		btn.Parent = bar

		UIFramework.addCorner(btn, 8)

		-- Text size constraint
		local constraint = Instance.new("UITextSizeConstraint")
		constraint.MinTextSize = 12
		constraint.MaxTextSize = 20
		constraint.Parent = btn

		if btnDef.active then
			-- Hover effects
			btn.MouseEnter:Connect(function()
				UIFramework.smoothTween(btn, { BackgroundColor3 = Colors.SlotHover }):Play()
			end)
			btn.MouseLeave:Connect(function()
				UIFramework.smoothTween(btn, { BackgroundColor3 = Colors.Panel }):Play()
			end)

			-- Click handler
			btn.MouseButton1Click:Connect(function()
				UIFramework.playRippleEffect(btn, Colors.Primary, 0.35)
				RightMenuBar.handleClick(btnDef.id)
			end)
		end

		ui.rightMenuButtons[btnDef.id] = btn
	end

	-- Responsive updates
	UIFramework.onViewportChanged("RightMenuBar", function()
		RightMenuBar.updatePosition()
	end)

	task.defer(function()
		RightMenuBar.updatePosition()
	end)
end

-- ============================================================================
-- POSITION
-- ============================================================================
function RightMenuBar.updatePosition()
	local ui = UIState.ui
	if not ui.rightMenuBar then return end

	local viewportSize = UIFramework.getViewportSize()

	-- Stay on the right edge, vertically centered
	ui.rightMenuBar.Position = UDim2.new(1, -12, 0.5, 0)
end

-- ============================================================================
-- CLICK HANDLERS
-- ============================================================================
function RightMenuBar.handleClick(buttonId)
	if buttonId == "save" and RightMenuBar.onSaveClick then
		RightMenuBar.onSaveClick()
	elseif buttonId == "manage" and RightMenuBar.onManageClick then
		RightMenuBar.onManageClick()
	elseif buttonId == "loyalty" and RightMenuBar.onLoyaltyClick then
		RightMenuBar.onLoyaltyClick()
	elseif buttonId == "store" and RightMenuBar.onStoreClick then
		RightMenuBar.onStoreClick()
	elseif buttonId == "spins" and RightMenuBar.onSpinsClick then
		RightMenuBar.onSpinsClick()
	elseif buttonId == "settings" and RightMenuBar.onSettingsClick then
		RightMenuBar.onSettingsClick()
	elseif buttonId == "sabotage" and RightMenuBar.onSabotageClick then
		RightMenuBar.onSabotageClick()
	elseif buttonId == "assets" and RightMenuBar.onAssetsClick then
		RightMenuBar.onAssetsClick()
	end
end

-- ============================================================================
-- VISIBILITY
-- ============================================================================
function RightMenuBar.show()
	local ui = UIState.ui
	if ui.rightMenuBar then
		ui.rightMenuBar.Visible = true
	end
end

function RightMenuBar.hide()
	local ui = UIState.ui
	if ui.rightMenuBar then
		ui.rightMenuBar.Visible = false
	end
end

return RightMenuBar
