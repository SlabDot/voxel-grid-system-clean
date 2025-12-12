--[[
	CurrencyDisplay - Shows player's coins and diamonds

	Positioned on the right side of the screen, above the save button.
	Shows:
	- Coins with icon and amount
	- Diamonds with icon and amount
	- (+) buttons for future shop integration
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local UIFramework = require(ReplicatedStorage.UIFramework.UIFramework)
local UI = UIFramework.UIComponents
local Toast = UIFramework.Toast

local CurrencyDisplay = {}

-- UIState is passed during create()
local UIState = nil

-- Remotes
local Remotes = nil
local GetPlayerStats = nil
local StatsUpdatedEvent = nil

-- UI References
local currencyFrame = nil
local coinsLabel = nil
local diamondsLabel = nil

-- ============================================================================
-- CONFIGURATION
-- ============================================================================
local CONFIG = {
	WIDTH = 140,
	HEIGHT = 70,
	ROW_HEIGHT = 28,
	ICON_SIZE = 20,
	PADDING = 8,
}

-- ============================================================================
-- HELPERS
-- ============================================================================

--[[
	Formats a number with commas (1234 -> 1,234)
]]
local function formatNumber(number)
	local formatted = tostring(number)
	local k
	while true do
		formatted, k = string.gsub(formatted, "^(-?%d+)(%d%d%d)", "%1,%2")
		if k == 0 then
			break
		end
	end
	return formatted
end

-- ============================================================================
-- UPDATE
-- ============================================================================

function CurrencyDisplay.updateDisplay()
	if not UIState then return end

	local stats = UIState.state.playerStats

	if coinsLabel then
		coinsLabel.Text = formatNumber(stats.coins or 0)
	end

	if diamondsLabel then
		diamondsLabel.Text = formatNumber(stats.diamonds or 0)
	end
end

function CurrencyDisplay.fetchStats()
	if not GetPlayerStats then return end

	local success, stats = pcall(function()
		return GetPlayerStats:InvokeServer()
	end)

	if success and stats then
		UIState.state.playerStats = stats
		CurrencyDisplay.updateDisplay()
	end
end

-- ============================================================================
-- CREATE
-- ============================================================================

function CurrencyDisplay.create(uiState)
	UIState = uiState
	local Colors = UIState.Colors
	local ui = UIState.ui

	-- Wait for remotes
	Remotes = ReplicatedStorage:WaitForChild("Remotes", 10)
	if Remotes then
		GetPlayerStats = Remotes:FindFirstChild("GetPlayerStats")
		StatsUpdatedEvent = Remotes:FindFirstChild("StatsUpdated")

		-- Listen for stats updates from server
		if StatsUpdatedEvent then
			StatsUpdatedEvent.OnClientEvent:Connect(function(newStats)
				if newStats then
					UIState.state.playerStats = newStats
					CurrencyDisplay.updateDisplay()
				end
			end)
		end
	end

	-- Main frame (positioned above save button on right side)
	currencyFrame = Instance.new("Frame")
	currencyFrame.Name = "CurrencyDisplay"
	currencyFrame.Size = UDim2.new(0, CONFIG.WIDTH, 0, CONFIG.HEIGHT)
	currencyFrame.Position = UDim2.new(1, -CONFIG.WIDTH - 12, 0, 12)
	currencyFrame.AnchorPoint = Vector2.new(0, 0)
	currencyFrame.BackgroundColor3 = Colors.Background
	currencyFrame.BackgroundTransparency = 0.15
	currencyFrame.Parent = ui.screenGui

	UIFramework.addCorner(currencyFrame, 10)
	UIFramework.addStroke(currencyFrame, Colors.SlotBorder, 1)

	ui.currencyDisplay = currencyFrame

	-- Layout
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 4)
	layout.Parent = currencyFrame

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, CONFIG.PADDING)
	padding.PaddingRight = UDim.new(0, CONFIG.PADDING)
	padding.PaddingTop = UDim.new(0, CONFIG.PADDING)
	padding.PaddingBottom = UDim.new(0, CONFIG.PADDING)
	padding.Parent = currencyFrame

	-- ==================== COINS ROW ====================
	local coinsRow = Instance.new("Frame")
	coinsRow.Name = "CoinsRow"
	coinsRow.Size = UDim2.new(1, 0, 0, CONFIG.ROW_HEIGHT)
	coinsRow.BackgroundTransparency = 1
	coinsRow.Parent = currencyFrame

	-- Coin icon (yellow circle)
	local coinIcon = Instance.new("Frame")
	coinIcon.Name = "CoinIcon"
	coinIcon.Size = UDim2.new(0, CONFIG.ICON_SIZE, 0, CONFIG.ICON_SIZE)
	coinIcon.Position = UDim2.new(0, 0, 0.5, 0)
	coinIcon.AnchorPoint = Vector2.new(0, 0.5)
	coinIcon.BackgroundColor3 = Color3.fromRGB(255, 215, 0) -- Gold
	coinIcon.Parent = coinsRow
	UIFramework.addCorner(coinIcon, CONFIG.ICON_SIZE / 2)

	-- Coin label
	coinsLabel = Instance.new("TextLabel")
	coinsLabel.Name = "CoinsLabel"
	coinsLabel.Size = UDim2.new(1, -CONFIG.ICON_SIZE - CONFIG.ROW_HEIGHT - 8, 1, 0)
	coinsLabel.Position = UDim2.new(0, CONFIG.ICON_SIZE + 6, 0, 0)
	coinsLabel.BackgroundTransparency = 1
	coinsLabel.Text = "0"
	coinsLabel.TextColor3 = Colors.TextPrimary
	coinsLabel.Font = Enum.Font.GothamBold
	coinsLabel.TextSize = 16
	coinsLabel.TextXAlignment = Enum.TextXAlignment.Left
	coinsLabel.Parent = coinsRow

	-- Coins (+) button
	local coinsAddBtn = Instance.new("TextButton")
	coinsAddBtn.Name = "CoinsAddBtn"
	coinsAddBtn.Size = UDim2.new(0, CONFIG.ROW_HEIGHT - 4, 0, CONFIG.ROW_HEIGHT - 4)
	coinsAddBtn.Position = UDim2.new(1, 0, 0.5, 0)
	coinsAddBtn.AnchorPoint = Vector2.new(1, 0.5)
	coinsAddBtn.BackgroundColor3 = Color3.fromRGB(255, 215, 0)
	coinsAddBtn.Text = "+"
	coinsAddBtn.TextColor3 = Color3.fromRGB(40, 40, 40)
	coinsAddBtn.Font = Enum.Font.GothamBold
	coinsAddBtn.TextSize = 18
	coinsAddBtn.Parent = coinsRow
	UIFramework.addCorner(coinsAddBtn, 6)

	coinsAddBtn.MouseButton1Click:Connect(function()
		-- Open store menu via callback
		if CurrencyDisplay.onCoinsAddClick then
			CurrencyDisplay.onCoinsAddClick()
		end
	end)

	-- ==================== DIAMONDS ROW ====================
	local diamondsRow = Instance.new("Frame")
	diamondsRow.Name = "DiamondsRow"
	diamondsRow.Size = UDim2.new(1, 0, 0, CONFIG.ROW_HEIGHT)
	diamondsRow.BackgroundTransparency = 1
	diamondsRow.Parent = currencyFrame

	-- Diamond icon (cyan diamond shape using a rotated square)
	local diamondIcon = Instance.new("Frame")
	diamondIcon.Name = "DiamondIcon"
	diamondIcon.Size = UDim2.new(0, CONFIG.ICON_SIZE * 0.7, 0, CONFIG.ICON_SIZE * 0.7)
	diamondIcon.Position = UDim2.new(0, CONFIG.ICON_SIZE * 0.15, 0.5, 0)
	diamondIcon.AnchorPoint = Vector2.new(0, 0.5)
	diamondIcon.BackgroundColor3 = Color3.fromRGB(0, 191, 255) -- Cyan/Diamond blue
	diamondIcon.Rotation = 45
	diamondIcon.Parent = diamondsRow
	UIFramework.addCorner(diamondIcon, 3)

	-- Diamond label
	diamondsLabel = Instance.new("TextLabel")
	diamondsLabel.Name = "DiamondsLabel"
	diamondsLabel.Size = UDim2.new(1, -CONFIG.ICON_SIZE - CONFIG.ROW_HEIGHT - 8, 1, 0)
	diamondsLabel.Position = UDim2.new(0, CONFIG.ICON_SIZE + 6, 0, 0)
	diamondsLabel.BackgroundTransparency = 1
	diamondsLabel.Text = "0"
	diamondsLabel.TextColor3 = Colors.TextPrimary
	diamondsLabel.Font = Enum.Font.GothamBold
	diamondsLabel.TextSize = 16
	diamondsLabel.TextXAlignment = Enum.TextXAlignment.Left
	diamondsLabel.Parent = diamondsRow

	-- Diamonds (+) button
	local diamondsAddBtn = Instance.new("TextButton")
	diamondsAddBtn.Name = "DiamondsAddBtn"
	diamondsAddBtn.Size = UDim2.new(0, CONFIG.ROW_HEIGHT - 4, 0, CONFIG.ROW_HEIGHT - 4)
	diamondsAddBtn.Position = UDim2.new(1, 0, 0.5, 0)
	diamondsAddBtn.AnchorPoint = Vector2.new(1, 0.5)
	diamondsAddBtn.BackgroundColor3 = Color3.fromRGB(0, 191, 255)
	diamondsAddBtn.Text = "+"
	diamondsAddBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	diamondsAddBtn.Font = Enum.Font.GothamBold
	diamondsAddBtn.TextSize = 18
	diamondsAddBtn.Parent = diamondsRow
	UIFramework.addCorner(diamondsAddBtn, 6)

	diamondsAddBtn.MouseButton1Click:Connect(function()
		-- Open store menu via callback
		if CurrencyDisplay.onDiamondsAddClick then
			CurrencyDisplay.onDiamondsAddClick()
		end
	end)

	-- Fetch initial stats
	task.spawn(function()
		task.wait(1) -- Wait for server to be ready
		CurrencyDisplay.fetchStats()
	end)

	print("[CurrencyDisplay] Created!")

	return currencyFrame
end

return CurrencyDisplay
