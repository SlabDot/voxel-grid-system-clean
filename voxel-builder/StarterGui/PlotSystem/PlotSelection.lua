--[[
	Plot Selection UI - Modern Design
	Allows players to view and claim building plots in multiplayer

	Features:
	- Beautiful modern glassmorphism design
	- Smooth animations and transitions
	- Shows list of available plots
	- Click to claim a plot
	- Shows who owns each plot
	- Teleports player to their plot when claimed
	- Tab key to toggle visibility

	Uses shared UIFramework for styling and animations.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Import shared UIFramework
local UIFramework = require(ReplicatedStorage.UIFramework.UIFramework)
local MenuManager = UIFramework.MenuManager

-- Wait for Remotes and PlacementSystem
local Remotes = ReplicatedStorage:WaitForChild("Remotes", 10)
if not Remotes then
	warn("[PlotSelectionUI] No Remotes folder found - multiplayer not available")
	return
end

local GetAvailablePlotsFunc = Remotes:WaitForChild("GetAvailablePlots")
local ClaimPlotEvent = Remotes:WaitForChild("ClaimPlot")
local LeavePlotEvent = Remotes:WaitForChild("LeavePlot")
local PlotOwnershipChangedEvent = Remotes:WaitForChild("PlotOwnershipChanged")
local InitializePlotDataEvent = Remotes:WaitForChild("InitializePlotData")

-- Wait for PlacementSystem
local PlacementSystem = nil
repeat
	task.wait(0.1)
	PlacementSystem = _G.PlacementSystem
until PlacementSystem

-- Reference to PlotClient for proper cleanup (set after BuildingSystem loads)
local PlotClient = nil
task.spawn(function()
	local BuildingSystem = player:WaitForChild("PlayerScripts"):WaitForChild("BuildingSystem", 10)
	if BuildingSystem then
		local PlotClientModule = BuildingSystem:FindFirstChild("PlotClient")
		if PlotClientModule then
			PlotClient = require(PlotClientModule)
		end
	end
end)

-- ============================================================================
-- COLORS (Extended from UIFramework.Theme)
-- ============================================================================
local Colors = UIFramework.Theme.extend({
	-- Plot-specific backgrounds (slightly different from Theme)
	PanelBg = Color3.fromRGB(15, 15, 20),
	PanelBgLight = Color3.fromRGB(25, 25, 35),
	HeaderBg = Color3.fromRGB(20, 20, 30),

	-- Hover variants
	PrimaryHover = Color3.fromRGB(129, 132, 255),
	SuccessHover = Color3.fromRGB(74, 222, 128),
	DangerHover = Color3.fromRGB(248, 113, 113),

	-- Borders (plot-specific)
	Border = Color3.fromRGB(55, 55, 75),
	BorderLight = Color3.fromRGB(75, 75, 95),

	-- Status colors for plots
	Available = Color3.fromRGB(34, 197, 94),
	Occupied = Color3.fromRGB(239, 68, 68),
	OwnPlot = Color3.fromRGB(99, 102, 241),
})

-- ============================================================================
-- CONFIGURATION (uses LayoutDefaults for device-specific values)
-- ============================================================================
local deviceConfig = UIFramework.LayoutDefaults.getDeviceConfig()
local Config = {
	PanelWidth = 320,
	PanelHeight = 450,
	HeaderHeight = 60,
	PlotButtonHeight = 72,
	Padding = deviceConfig.padding,
	CornerRadius = deviceConfig.cornerRadius,
	AnimationSpeed = 0.25,
}

-- ============================================================================
-- STATE
-- ============================================================================
local state = {
	isVisible = true,
	currentPlotId = nil,
	plotButtons = {},
	lastRefreshTime = 0,  -- Debounce for refreshPlotList
}

-- UI References
local ui = {}

-- Connection tracking (for cleanup)
local connections = {}

-- ============================================================================
-- UTILITY FUNCTIONS (Using UIFramework)
-- ============================================================================

-- Add corner using UIFramework
local function addCorner(parent, radius)
	return UIFramework.addCorner(parent, radius or Config.CornerRadius)
end

-- Add stroke using UIFramework
local function addStroke(parent, color, thickness)
	return UIFramework.addStroke(parent, color or Colors.Border, thickness or 1)
end

-- Smooth tween using UIFramework
local function smoothTween(obj, props, duration)
	return UIFramework.smoothTween(obj, props, duration or Config.AnimationSpeed)
end

-- Utility: Create gradient (plot-specific, not in framework)
local function addGradient(parent, color1, color2, rotation)
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, color1),
		ColorSequenceKeypoint.new(1, color2)
	})
	gradient.Rotation = rotation or 90
	gradient.Parent = parent
	return gradient
end

-- ============================================================================
-- CREATE UI
-- ============================================================================
local function createUI()
	-- ScreenGui
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "PlotSelectionUI"
	screenGui.ResetOnSpawn = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.Parent = playerGui
	ui.screenGui = screenGui

	-- Main panel with shadow (start off-screen, animateIn will show it)
	local panelShadow = Instance.new("ImageLabel")
	panelShadow.Name = "PanelShadow"
	panelShadow.Size = UDim2.new(0, Config.PanelWidth + 40, 0, Config.PanelHeight + 40)
	panelShadow.Position = UDim2.new(0, -Config.PanelWidth - 60, 0.5, -Config.PanelHeight / 2 - 20)
	panelShadow.BackgroundTransparency = 1
	panelShadow.Image = "rbxassetid://6014261993" -- Shadow image
	panelShadow.ImageColor3 = Color3.fromRGB(0, 0, 0)
	panelShadow.ImageTransparency = 0.5
	panelShadow.ScaleType = Enum.ScaleType.Slice
	panelShadow.SliceCenter = Rect.new(49, 49, 450, 450)
	panelShadow.Parent = screenGui
	ui.panelShadow = panelShadow

	-- Main panel (start off-screen, animateIn will show it)
	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.Size = UDim2.new(0, Config.PanelWidth, 0, Config.PanelHeight)
	panel.Position = UDim2.new(0, -Config.PanelWidth - 40, 0.5, -Config.PanelHeight / 2)
	panel.BackgroundColor3 = Colors.PanelBg
	panel.BorderSizePixel = 0
	panel.Parent = screenGui
	ui.panel = panel

	addCorner(panel, Config.CornerRadius)
	addStroke(panel, Colors.Border, 1)

	-- Header
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, Config.HeaderHeight)
	header.BackgroundColor3 = Colors.HeaderBg
	header.BorderSizePixel = 0
	header.Parent = panel

	-- Only round top corners of header
	local headerCorner = Instance.new("UICorner")
	headerCorner.CornerRadius = UDim.new(0, Config.CornerRadius)
	headerCorner.Parent = header

	local headerFix = Instance.new("Frame")
	headerFix.Name = "CornerFix"
	headerFix.Size = UDim2.new(1, 0, 0, Config.CornerRadius)
	headerFix.Position = UDim2.new(0, 0, 1, -Config.CornerRadius)
	headerFix.BackgroundColor3 = Colors.HeaderBg
	headerFix.BorderSizePixel = 0
	headerFix.Parent = header

	-- Header icon
	local headerIcon = Instance.new("TextLabel")
	headerIcon.Name = "Icon"
	headerIcon.Size = UDim2.new(0, 30, 0, 30)
	headerIcon.Position = UDim2.new(0, 16, 0.5, 0)
	headerIcon.AnchorPoint = Vector2.new(0, 0.5)
	headerIcon.BackgroundColor3 = Colors.Primary
	headerIcon.Text = "P"
	headerIcon.TextColor3 = Colors.TextPrimary
	headerIcon.TextSize = 16
	headerIcon.Font = Enum.Font.GothamBold
	headerIcon.Parent = header
	addCorner(headerIcon, 8)

	-- Header title
	local headerTitle = Instance.new("TextLabel")
	headerTitle.Name = "Title"
	headerTitle.Size = UDim2.new(1, -100, 0, 24)
	headerTitle.Position = UDim2.new(0, 56, 0, 12)
	headerTitle.BackgroundTransparency = 1
	headerTitle.Text = "Building Plots"
	headerTitle.TextColor3 = Colors.TextPrimary
	headerTitle.TextSize = 18
	headerTitle.Font = Enum.Font.GothamBold
	headerTitle.TextXAlignment = Enum.TextXAlignment.Left
	headerTitle.Parent = header
	ui.headerTitle = headerTitle

	-- Header subtitle
	local headerSubtitle = Instance.new("TextLabel")
	headerSubtitle.Name = "Subtitle"
	headerSubtitle.Size = UDim2.new(1, -100, 0, 16)
	headerSubtitle.Position = UDim2.new(0, 56, 0, 36)
	headerSubtitle.BackgroundTransparency = 1
	headerSubtitle.Text = "Select a plot to start building"
	headerSubtitle.TextColor3 = Colors.TextSecondary
	headerSubtitle.TextSize = 12
	headerSubtitle.Font = Enum.Font.Gotham
	headerSubtitle.TextXAlignment = Enum.TextXAlignment.Left
	headerSubtitle.Parent = header
	ui.headerSubtitle = headerSubtitle

	-- Close button
	local closeButton = Instance.new("TextButton")
	closeButton.Name = "CloseButton"
	closeButton.Size = UDim2.new(0, 32, 0, 32)
	closeButton.Position = UDim2.new(1, -44, 0.5, 0)
	closeButton.AnchorPoint = Vector2.new(0, 0.5)
	closeButton.BackgroundColor3 = Colors.PanelBgLight
	closeButton.Text = "X"
	closeButton.TextColor3 = Colors.TextSecondary
	closeButton.TextSize = 14
	closeButton.Font = Enum.Font.GothamBold
	closeButton.AutoButtonColor = false
	closeButton.ClipsDescendants = true
	closeButton.Parent = header
	addCorner(closeButton, 8)

	closeButton.MouseEnter:Connect(function()
		smoothTween(closeButton, {BackgroundColor3 = Colors.Danger, TextColor3 = Colors.TextPrimary}):Play()
	end)
	closeButton.MouseLeave:Connect(function()
		smoothTween(closeButton, {BackgroundColor3 = Colors.PanelBgLight, TextColor3 = Colors.TextSecondary}):Play()
	end)
	closeButton.MouseButton1Click:Connect(function()
		UIFramework.playRippleEffect(closeButton, Colors.Danger, 0.3)
		toggleVisibility()
	end)

	-- Divider line
	local divider = Instance.new("Frame")
	divider.Name = "Divider"
	divider.Size = UDim2.new(1, -24, 0, 1)
	divider.Position = UDim2.new(0, 12, 0, Config.HeaderHeight)
	divider.BackgroundColor3 = Colors.Border
	divider.BorderSizePixel = 0
	divider.Parent = panel

	-- Plots container (scrolling)
	local plotsContainer = Instance.new("ScrollingFrame")
	plotsContainer.Name = "PlotsContainer"
	plotsContainer.Size = UDim2.new(1, -24, 1, -Config.HeaderHeight - 24)
	plotsContainer.Position = UDim2.new(0, 12, 0, Config.HeaderHeight + 12)
	plotsContainer.BackgroundTransparency = 1
	plotsContainer.ScrollBarThickness = 4
	plotsContainer.ScrollBarImageColor3 = Colors.Border
	plotsContainer.ScrollBarImageTransparency = 0.5
	plotsContainer.CanvasSize = UDim2.new(0, 0, 0, 0)
	plotsContainer.BorderSizePixel = 0
	plotsContainer.Parent = panel
	ui.plotsContainer = plotsContainer

	local plotsLayout = Instance.new("UIListLayout")
	plotsLayout.SortOrder = Enum.SortOrder.Name
	plotsLayout.Padding = UDim.new(0, 8)
	plotsLayout.Parent = plotsContainer
	ui.plotsLayout = plotsLayout

	plotsLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
		plotsContainer.CanvasSize = UDim2.new(0, 0, 0, plotsLayout.AbsoluteContentSize.Y + 8)
	end)

	-- Hint label at bottom of screen (start off-screen, animateIn will show it)
	local hintLabel = Instance.new("TextLabel")
	hintLabel.Name = "HintLabel"
	hintLabel.Size = UDim2.new(0, 180, 0, 36)
	hintLabel.Position = UDim2.new(0, -200, 1, -56)
	hintLabel.BackgroundColor3 = Colors.PanelBg
	hintLabel.BackgroundTransparency = 0.1
	hintLabel.Text = "TAB to toggle"
	hintLabel.TextColor3 = Colors.TextMuted
	hintLabel.TextSize = 12
	hintLabel.Font = Enum.Font.GothamMedium
	hintLabel.Parent = screenGui
	ui.hintLabel = hintLabel
	addCorner(hintLabel, 8)
	addStroke(hintLabel, Colors.Border, 1)

	return screenGui
end

-- ============================================================================
-- CREATE PLOT BUTTON
-- ============================================================================
local function createPlotButton(plotData)
	local isOwn = plotData.ownerId == player.UserId
	local isAvailable = plotData.ownerName == nil

	local button = Instance.new("TextButton")
	button.Name = plotData.id
	button.Size = UDim2.new(1, 0, 0, Config.PlotButtonHeight)
	button.AutoButtonColor = false
	button.Text = ""
	button.BackgroundColor3 = Colors.PanelBgLight
	button.BorderSizePixel = 0
	button.ClipsDescendants = true
	button.Parent = ui.plotsContainer

	addCorner(button, 10)

	-- Left status indicator bar
	local statusBar = Instance.new("Frame")
	statusBar.Name = "StatusBar"
	statusBar.Size = UDim2.new(0, 4, 1, -16)
	statusBar.Position = UDim2.new(0, 8, 0, 8)
	statusBar.BorderSizePixel = 0
	statusBar.Parent = button
	addCorner(statusBar, 2)

	if isOwn then
		statusBar.BackgroundColor3 = Colors.OwnPlot
	elseif isAvailable then
		statusBar.BackgroundColor3 = Colors.Available
	else
		statusBar.BackgroundColor3 = Colors.Occupied
	end

	-- Plot icon
	local plotIcon = Instance.new("Frame")
	plotIcon.Name = "PlotIcon"
	plotIcon.Size = UDim2.new(0, 44, 0, 44)
	plotIcon.Position = UDim2.new(0, 20, 0.5, 0)
	plotIcon.AnchorPoint = Vector2.new(0, 0.5)
	plotIcon.BackgroundColor3 = isOwn and Colors.OwnPlot or (isAvailable and Colors.Available or Colors.Occupied)
	plotIcon.BackgroundTransparency = 0.85
	plotIcon.BorderSizePixel = 0
	plotIcon.Parent = button
	addCorner(plotIcon, 10)

	local iconLabel = Instance.new("TextLabel")
	iconLabel.Size = UDim2.new(1, 0, 1, 0)
	iconLabel.BackgroundTransparency = 1
	iconLabel.Text = plotData.id:match("%d+") or "?"
	iconLabel.TextColor3 = isOwn and Colors.OwnPlot or (isAvailable and Colors.Available or Colors.Occupied)
	iconLabel.TextSize = 18
	iconLabel.Font = Enum.Font.GothamBold
	iconLabel.Parent = plotIcon

	-- Plot name
	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "NameLabel"
	nameLabel.Size = UDim2.new(1, -140, 0, 20)
	nameLabel.Position = UDim2.new(0, 74, 0, 16)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Text = plotData.id:gsub("_", " ")
	nameLabel.TextColor3 = Colors.TextPrimary
	nameLabel.TextSize = 15
	nameLabel.Font = Enum.Font.GothamBold
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	nameLabel.Parent = button

	-- Status label
	local statusLabel = Instance.new("TextLabel")
	statusLabel.Name = "StatusLabel"
	statusLabel.Size = UDim2.new(1, -140, 0, 16)
	statusLabel.Position = UDim2.new(0, 74, 0, 38)
	statusLabel.BackgroundTransparency = 1
	statusLabel.TextSize = 12
	statusLabel.Font = Enum.Font.Gotham
	statusLabel.TextXAlignment = Enum.TextXAlignment.Left
	statusLabel.Parent = button

	if isOwn then
		statusLabel.Text = "Your plot - Click to teleport"
		statusLabel.TextColor3 = Colors.OwnPlot
	elseif isAvailable then
		statusLabel.Text = "Available - Click to claim"
		statusLabel.TextColor3 = Colors.Available
	else
		statusLabel.Text = "Owned by " .. plotData.ownerName
		statusLabel.TextColor3 = Colors.TextMuted
	end

	-- Action badge
	local actionBadge = Instance.new("Frame")
	actionBadge.Name = "ActionBadge"
	actionBadge.Size = UDim2.new(0, 60, 0, 26)
	actionBadge.Position = UDim2.new(1, -68, 0.5, 0)
	actionBadge.AnchorPoint = Vector2.new(0, 0.5)
	actionBadge.BackgroundColor3 = isOwn and Colors.OwnPlot or (isAvailable and Colors.Available or Colors.Occupied)
	actionBadge.BackgroundTransparency = isAvailable and 0 or 0.8
	actionBadge.BorderSizePixel = 0
	actionBadge.Parent = button
	addCorner(actionBadge, 6)

	local badgeLabel = Instance.new("TextLabel")
	badgeLabel.Size = UDim2.new(1, 0, 1, 0)
	badgeLabel.BackgroundTransparency = 1
	badgeLabel.Text = isOwn and "GO" or (isAvailable and "CLAIM" or "TAKEN")
	badgeLabel.TextColor3 = isAvailable and Colors.TextPrimary or (isOwn and Colors.OwnPlot or Colors.TextMuted)
	badgeLabel.TextSize = 10
	badgeLabel.Font = Enum.Font.GothamBold
	badgeLabel.Parent = actionBadge

	-- Hover effects
	local originalBg = button.BackgroundColor3
	button.MouseEnter:Connect(function()
		if isAvailable or isOwn then
			smoothTween(button, {BackgroundColor3 = Color3.fromRGB(35, 35, 50)}):Play()
			smoothTween(actionBadge, {BackgroundTransparency = 0}):Play()
			smoothTween(badgeLabel, {TextColor3 = Colors.TextPrimary}):Play()
		end
	end)

	button.MouseLeave:Connect(function()
		smoothTween(button, {BackgroundColor3 = originalBg}):Play()
		if not isAvailable then
			smoothTween(actionBadge, {BackgroundTransparency = 0.8}):Play()
			smoothTween(badgeLabel, {TextColor3 = isOwn and Colors.OwnPlot or Colors.TextMuted}):Play()
		end
	end)

	-- Click handler
	button.MouseButton1Click:Connect(function()
		-- Play ripple effect
		local rippleColor = isOwn and Colors.OwnPlot or Colors.Available
		UIFramework.playRippleEffect(button, rippleColor, 0.35)

		if isOwn then
			teleportToPlot(plotData)
		elseif isAvailable then
			claimPlot(plotData.id)
		end
	end)

	state.plotButtons[plotData.id] = button
	return button
end

-- ============================================================================
-- TELEPORT TO PLOT
-- ============================================================================
function teleportToPlot(plotData)
	local character = player.Character
	if not character then return end

	local humanoidRootPart = character:FindFirstChild("HumanoidRootPart")
	if not humanoidRootPart then return end

	local targetPos = plotData.position + Vector3.new(0, 5, 0)
	humanoidRootPart.CFrame = CFrame.new(targetPos)
end

-- ============================================================================
-- CLAIM PLOT
-- ============================================================================
function claimPlot(plotId)
	if state.currentPlotId then
		-- Use PlotClient.leavePlot() for proper client-side cleanup (wireframes, grid, etc)
		-- Pass true to skip firing LeavePlotEvent, since ClaimPlot already handles
		-- releasing the old plot on the server (prevents race condition where LeavePlot
		-- arrives after ClaimPlot and releases the newly claimed plot)
		if PlotClient then
			PlotClient.leavePlot(true)
		end
		-- Note: No fallback LeavePlotEvent needed - ClaimPlot handles releasing on server
	end
	ClaimPlotEvent:FireServer(plotId)
end

-- ============================================================================
-- REFRESH PLOT LIST
-- ============================================================================
local REFRESH_DEBOUNCE = 0.3  -- Minimum time between refreshes

local function refreshPlotList()
	-- Debounce to prevent duplicate refreshes from multiple events
	local now = tick()
	if now - state.lastRefreshTime < REFRESH_DEBOUNCE then
		return
	end
	state.lastRefreshTime = now

	-- Clear plot cards only (preserve UIListLayout, UIPadding, etc.)
	for _, child in ipairs(ui.plotsContainer:GetChildren()) do
		if child:IsA("TextButton") or child:IsA("TextLabel") then
			child:Destroy()
		end
	end
	state.plotButtons = {}

	local plots = GetAvailablePlotsFunc:InvokeServer()

	if not plots or #plots == 0 then
		local noPlots = Instance.new("TextLabel")
		noPlots.Name = "NoPlots"
		noPlots.Size = UDim2.new(1, 0, 0, 80)
		noPlots.BackgroundTransparency = 1
		noPlots.Text = "No plots available"
		noPlots.TextColor3 = Colors.TextMuted
		noPlots.TextSize = 14
		noPlots.Font = Enum.Font.Gotham
		noPlots.Parent = ui.plotsContainer
		state.plotButtons["NoPlots"] = noPlots
		return
	end

	table.sort(plots, function(a, b)
		return a.id < b.id
	end)

	for _, plotData in ipairs(plots) do
		createPlotButton(plotData)
	end
end

-- ============================================================================
-- TOGGLE VISIBILITY (delegates to MenuManager)
-- ============================================================================
function toggleVisibility()
	UIFramework.MenuManager.toggle("plotSelection")
end

-- Check if plot selection is open
local function isOpen()
	return UIFramework.MenuManager.isOpen("plotSelection")
end

-- ============================================================================
-- UPDATE PLOT BUTTON
-- ============================================================================
local function updatePlotButton(plotId, ownerId, ownerName)
	-- Refresh the whole list for simplicity
	refreshPlotList()
end

-- ============================================================================
-- EVENT HANDLERS
-- ============================================================================

connections.plotOwnershipChanged = PlotOwnershipChangedEvent.OnClientEvent:Connect(function(plotId, ownerId, ownerName)
	if ownerId == player.UserId then
		state.currentPlotId = plotId
		ui.headerTitle.Text = "Your Plot"
		ui.headerSubtitle.Text = plotId:gsub("_", " ")
	elseif state.currentPlotId == plotId and ownerId ~= player.UserId then
		state.currentPlotId = nil
		ui.headerTitle.Text = "Building Plots"
		ui.headerSubtitle.Text = "Select a plot to start building"
	end

	updatePlotButton(plotId, ownerId, ownerName)
end)

connections.initializePlotData = InitializePlotDataEvent.OnClientEvent:Connect(function(data)
	if data.type == "allPlots" then
		task.wait(0.5)
		refreshPlotList()
	elseif data.plotId then
		state.currentPlotId = data.plotId
		ui.headerTitle.Text = "Your Plot"
		ui.headerSubtitle.Text = data.plotId:gsub("_", " ")

		local plotsFolder = workspace:FindFirstChild("PlayerPlots")
			or workspace:FindFirstChild("PlayersPlots")
		if plotsFolder then
			local plotPart = plotsFolder:FindFirstChild(data.plotId)
			if plotPart then
				-- Handle Model plots (find Spawn or Limit part)
				local position
				if plotPart:IsA("BasePart") then
					position = plotPart.Position
				elseif plotPart:IsA("Model") then
					local spawnPart = plotPart:FindFirstChild("Spawn")
					local limitPart = plotPart:FindFirstChild("Limit")
					if spawnPart and spawnPart:IsA("BasePart") then
						position = spawnPart.Position
					elseif spawnPart and spawnPart:IsA("Model") then
						local basePart = spawnPart:FindFirstChildWhichIsA("BasePart")
						if basePart then position = basePart.Position end
					elseif limitPart and limitPart:IsA("BasePart") then
						position = limitPart.Position
					end
				end

				if position then
					teleportToPlot({
						id = data.plotId,
						position = position
					})
				end
			end
		end

		task.wait(0.5)
		if isOpen() then
			UIFramework.MenuManager.close("plotSelection")
		end
	end
end)

-- ============================================================================
-- INPUT HANDLING
-- ============================================================================

connections.inputBegan = UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if input.KeyCode == Enum.KeyCode.Tab then
		-- Don't toggle if a modal popup is open (like ConfigPopup)
		local modalOpen = MenuManager.getCurrentInLayer(MenuManager.Layer.MODAL_POPUP)
		if modalOpen then
			return
		end
		-- Tab toggles plot selection (ignore gameProcessed since Roblox uses Tab for leaderboard)
		toggleVisibility()
	end
end)

-- ============================================================================
-- CLEANUP
-- ============================================================================

-- Disconnect all tracked connections (prevents memory leaks)
local function cleanup()
	for name, conn in pairs(connections) do
		if conn and typeof(conn) == "RBXScriptConnection" then
			conn:Disconnect()
		end
	end
	connections = {}
end

-- Full destroy - cleanup and remove UI
local function destroy()
	cleanup()

	-- Unregister from MenuManager
	if MenuManager.unregisterMenu then
		MenuManager.unregisterMenu("plotSelection")
	end

	-- Destroy UI
	if ui.screenGui then
		ui.screenGui:Destroy()
	end

	-- Reset state
	state.plotButtons = {}
	state.currentPlotId = nil
	ui = {}

	print("[PlotSelectionUI] Destroyed and cleaned up")
end

-- ============================================================================
-- INITIALIZATION
-- ============================================================================

-- Animation helpers for slide in/out
local function animateIn()
	local panelTargetPos = UDim2.new(0, 30, 0.5, -Config.PanelHeight / 2)
	local shadowTargetPos = UDim2.new(0, 10, 0.5, -Config.PanelHeight / 2 - 20)
	local hintTargetPos = UDim2.new(0, 30, 1, -56)
	smoothTween(ui.panel, {Position = panelTargetPos}, 0.35):Play()
	smoothTween(ui.panelShadow, {Position = shadowTargetPos}, 0.35):Play()
	smoothTween(ui.hintLabel, {Position = hintTargetPos}, 0.35):Play()
end

local function animateOut()
	local panelTargetPos = UDim2.new(0, -Config.PanelWidth - 40, 0.5, -Config.PanelHeight / 2)
	local shadowTargetPos = UDim2.new(0, -Config.PanelWidth - 60, 0.5, -Config.PanelHeight / 2 - 20)
	local hintTargetPos = UDim2.new(0, -200, 1, -56)
	smoothTween(ui.panel, {Position = panelTargetPos}, 0.35):Play()
	smoothTween(ui.panelShadow, {Position = shadowTargetPos}, 0.35):Play()
	smoothTween(ui.hintLabel, {Position = hintTargetPos}, 0.35):Play()
end

local function initialize()
	createUI()

	-- Register with MenuManager (custom slide animation, no popup)
	MenuManager.registerMenu({
		id = "plotSelection",
		frame = ui.panel,
		layer = MenuManager.Layer.SIDE_MENU,
		noAnimation = true,  -- We use custom slide animation
		onOpen = function()
			state.isVisible = true
			refreshPlotList()
			animateIn()
		end,
		onClose = function(immediate)
			state.isVisible = false
			if immediate then
				-- Skip animation, hide immediately
				ui.panel.Position = UDim2.new(0, -Config.PanelWidth - 40, 0.5, -Config.PanelHeight / 2)
				ui.panelShadow.Position = UDim2.new(0, -Config.PanelWidth - 60, 0.5, -Config.PanelHeight / 2 - 20)
				ui.hintLabel.Position = UDim2.new(0, -200, 1, -56)
			else
				animateOut()
			end
		end,
	})

	task.wait(1)
	refreshPlotList()
	print("[PlotSelectionUI] Loaded! Press TAB to toggle")
end

initialize()
