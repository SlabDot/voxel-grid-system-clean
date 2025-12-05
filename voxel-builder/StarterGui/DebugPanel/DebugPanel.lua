--[[
	DebugPanel - DataStore Monitoring UI

	Shows real-time DataStore events and statistics.
	Toggle with F9 key (admin/owner only).

	Features:
	- Save/load/cache hit/miss event log
	- Statistics row (save count, load count, cache hit rate, bytes saved)
	- Color-coded event entries
	- Filter buttons
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local UIFramework = require(ReplicatedStorage:WaitForChild("UIFramework"):WaitForChild("UIFramework"))

local DebugPanel = {}

local LocalPlayer = Players.LocalPlayer

-- Remotes
local Remotes = nil
local DebugGetDataStoreStats = nil
local DebugDataStoreEvent = nil
local DebugToggleListener = nil

-- UI References
local screenGui = nil
local mainFrame = nil
local eventLog = nil
local statsLabels = {}
local memoryLabels = {}
local clientMemoryLabels = {}

-- Client-side memory trackers
local clientMemoryTrackers = {}

-- Connection tracking (for cleanup)
local connections = {}

-- State
local isVisible = false
local isListening = false
local events = {}
local filters = {
	save = true,
	load = true,
	cache_hit = true,
	cache_miss = true,
	throttle = true,
	error = true,
	info = true,
}

-- ============================================================================
-- CONFIGURATION
-- ============================================================================
local CONFIG = {
	WIDTH = 500,
	HEIGHT = 480,
	HEADER_HEIGHT = 36,
	STATS_HEIGHT = 50,
	MEMORY_HEIGHT = 60,
	CLIENT_MEMORY_HEIGHT = 60,
	FILTER_HEIGHT = 32,
	EVENT_HEIGHT = 24,
	MAX_EVENTS = 100,
}

local COLORS = {
	Background = Color3.fromRGB(30, 30, 35),
	Header = Color3.fromRGB(45, 45, 50),
	Border = Color3.fromRGB(60, 60, 65),
	TextPrimary = Color3.fromRGB(255, 255, 255),
	TextSecondary = Color3.fromRGB(180, 180, 180),
	-- Event type colors
	save = Color3.fromRGB(34, 197, 94),       -- Green
	load = Color3.fromRGB(59, 130, 246),      -- Blue
	cache_hit = Color3.fromRGB(156, 163, 175), -- Gray
	cache_miss = Color3.fromRGB(251, 191, 36), -- Yellow
	throttle = Color3.fromRGB(249, 115, 22),   -- Orange
	error = Color3.fromRGB(239, 68, 68),       -- Red
	info = Color3.fromRGB(100, 100, 100),      -- Dark gray
}

-- ============================================================================
-- HELPERS
-- ============================================================================

local function formatBytes(bytes)
	if bytes < 1024 then
		return bytes .. " B"
	elseif bytes < 1024 * 1024 then
		return string.format("%.1f KB", bytes / 1024)
	else
		return string.format("%.2f MB", bytes / (1024 * 1024))
	end
end

local function formatNumber(num)
	local formatted = tostring(num)
	local k
	while true do
		formatted, k = string.gsub(formatted, "^(-?%d+)(%d%d%d)", "%1,%2")
		if k == 0 then break end
	end
	return formatted
end

-- ============================================================================
-- PERMISSION CHECK
-- ============================================================================

local function isAdmin()
	-- Check if player is game owner or creator
	if game.CreatorType == Enum.CreatorType.User then
		return LocalPlayer.UserId == game.CreatorId
	elseif game.CreatorType == Enum.CreatorType.Group then
		-- For groups, allow all players in studio or check rank
		return game:GetService("RunService"):IsStudio()
	end
	return false
end

-- ============================================================================
-- UI CREATION
-- ============================================================================

local function createHeader()
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, CONFIG.HEADER_HEIGHT)
	header.BackgroundColor3 = COLORS.Header
	header.BorderSizePixel = 0
	header.Parent = mainFrame

	-- Title
	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Size = UDim2.new(1, -80, 1, 0)
	title.Position = UDim2.new(0, 12, 0, 0)
	title.BackgroundTransparency = 1
	title.Text = "DataStore Monitor"
	title.TextColor3 = COLORS.TextPrimary
	title.Font = Enum.Font.GothamBold
	title.TextSize = 16
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = header

	-- Close button
	local closeBtn = Instance.new("TextButton")
	closeBtn.Name = "CloseBtn"
	closeBtn.Size = UDim2.new(0, 28, 0, 28)
	closeBtn.Position = UDim2.new(1, -34, 0.5, 0)
	closeBtn.AnchorPoint = Vector2.new(0, 0.5)
	closeBtn.BackgroundColor3 = Color3.fromRGB(239, 68, 68)
	closeBtn.Text = "X"
	closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.TextSize = 14
	closeBtn.Parent = header
	UIFramework.addCorner(closeBtn, 6)

	closeBtn.MouseButton1Click:Connect(function()
		DebugPanel.hide()
	end)

	return header
end

local function createStatsRow()
	local statsFrame = Instance.new("Frame")
	statsFrame.Name = "StatsFrame"
	statsFrame.Size = UDim2.new(1, 0, 0, CONFIG.STATS_HEIGHT)
	statsFrame.Position = UDim2.new(0, 0, 0, CONFIG.HEADER_HEIGHT)
	statsFrame.BackgroundColor3 = COLORS.Background
	statsFrame.BorderSizePixel = 0
	statsFrame.Parent = mainFrame

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingRight = UDim.new(0, 12)
	padding.PaddingTop = UDim.new(0, 8)
	padding.Parent = statsFrame

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 20)
	layout.Parent = statsFrame

	-- Create stat labels
	local statConfigs = {
		{ key = "saves", label = "Saves", color = COLORS.save },
		{ key = "loads", label = "Loads", color = COLORS.load },
		{ key = "cacheRate", label = "Cache", color = COLORS.cache_hit },
		{ key = "bytes", label = "Bytes", color = COLORS.TextSecondary },
	}

	for _, config in ipairs(statConfigs) do
		local statFrame = Instance.new("Frame")
		statFrame.Name = config.key
		statFrame.Size = UDim2.new(0, 70, 1, -8)
		statFrame.BackgroundTransparency = 1
		statFrame.Parent = statsFrame

		local labelTop = Instance.new("TextLabel")
		labelTop.Name = "Label"
		labelTop.Size = UDim2.new(1, 0, 0.5, 0)
		labelTop.BackgroundTransparency = 1
		labelTop.Text = config.label
		labelTop.TextColor3 = COLORS.TextSecondary
		labelTop.Font = Enum.Font.Gotham
		labelTop.TextSize = 11
		labelTop.TextXAlignment = Enum.TextXAlignment.Left
		labelTop.Parent = statFrame

		local valueLabel = Instance.new("TextLabel")
		valueLabel.Name = "Value"
		valueLabel.Size = UDim2.new(1, 0, 0.5, 0)
		valueLabel.Position = UDim2.new(0, 0, 0.5, 0)
		valueLabel.BackgroundTransparency = 1
		valueLabel.Text = "0"
		valueLabel.TextColor3 = config.color
		valueLabel.Font = Enum.Font.GothamBold
		valueLabel.TextSize = 14
		valueLabel.TextXAlignment = Enum.TextXAlignment.Left
		valueLabel.Parent = statFrame

		statsLabels[config.key] = valueLabel
	end

	return statsFrame
end

local function createMemoryRow()
	local memFrame = Instance.new("Frame")
	memFrame.Name = "MemoryFrame"
	memFrame.Size = UDim2.new(1, 0, 0, CONFIG.MEMORY_HEIGHT)
	memFrame.Position = UDim2.new(0, 0, 0, CONFIG.HEADER_HEIGHT + CONFIG.STATS_HEIGHT)
	memFrame.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
	memFrame.BorderSizePixel = 0
	memFrame.Parent = mainFrame

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingRight = UDim.new(0, 12)
	padding.PaddingTop = UDim.new(0, 4)
	padding.Parent = memFrame

	-- Title
	local title = Instance.new("TextLabel")
	title.Name = "MemTitle"
	title.Size = UDim2.new(1, 0, 0, 14)
	title.BackgroundTransparency = 1
	title.Text = "Memory Tracking (table sizes)"
	title.TextColor3 = COLORS.TextSecondary
	title.Font = Enum.Font.GothamBold
	title.TextSize = 10
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = memFrame

	-- Memory stats container
	local memContainer = Instance.new("Frame")
	memContainer.Name = "MemContainer"
	memContainer.Size = UDim2.new(1, 0, 0, 36)
	memContainer.Position = UDim2.new(0, 0, 0, 16)
	memContainer.BackgroundTransparency = 1
	memContainer.Parent = memFrame

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	layout.VerticalAlignment = Enum.VerticalAlignment.Top
	layout.Padding = UDim.new(0, 8)
	layout.Parent = memContainer

	-- Memory stat configs - will be dynamically populated
	local memConfigs = {
		{ key = "Players", label = "Players", color = Color3.fromRGB(59, 130, 246) },
		{ key = "DataCache", label = "Cache", color = Color3.fromRGB(34, 197, 94) },
		{ key = "LoadedPlayers", label = "Loaded", color = Color3.fromRGB(251, 191, 36) },
		{ key = "UnsavedChanges", label = "Unsaved", color = Color3.fromRGB(249, 115, 22) },
		{ key = "PlotObjects", label = "PlotObjs", color = Color3.fromRGB(156, 163, 175) },
	}

	for _, config in ipairs(memConfigs) do
		local statFrame = Instance.new("Frame")
		statFrame.Name = config.key
		statFrame.Size = UDim2.new(0, 70, 1, 0)
		statFrame.BackgroundTransparency = 1
		statFrame.Parent = memContainer

		local labelTop = Instance.new("TextLabel")
		labelTop.Name = "Label"
		labelTop.Size = UDim2.new(1, 0, 0.5, 0)
		labelTop.BackgroundTransparency = 1
		labelTop.Text = config.label
		labelTop.TextColor3 = COLORS.TextSecondary
		labelTop.Font = Enum.Font.Gotham
		labelTop.TextSize = 10
		labelTop.TextXAlignment = Enum.TextXAlignment.Left
		labelTop.Parent = statFrame

		local valueLabel = Instance.new("TextLabel")
		valueLabel.Name = "Value"
		valueLabel.Size = UDim2.new(1, 0, 0.5, 0)
		valueLabel.Position = UDim2.new(0, 0, 0.5, 0)
		valueLabel.BackgroundTransparency = 1
		valueLabel.Text = "0"
		valueLabel.TextColor3 = config.color
		valueLabel.Font = Enum.Font.GothamBold
		valueLabel.TextSize = 14
		valueLabel.TextXAlignment = Enum.TextXAlignment.Left
		valueLabel.Parent = statFrame

		memoryLabels[config.key] = valueLabel
	end

	return memFrame
end

local function createClientMemoryRow()
	local memFrame = Instance.new("Frame")
	memFrame.Name = "ClientMemoryFrame"
	memFrame.Size = UDim2.new(1, 0, 0, CONFIG.CLIENT_MEMORY_HEIGHT)
	memFrame.Position = UDim2.new(0, 0, 0, CONFIG.HEADER_HEIGHT + CONFIG.STATS_HEIGHT + CONFIG.MEMORY_HEIGHT)
	memFrame.BackgroundColor3 = Color3.fromRGB(30, 25, 35)
	memFrame.BorderSizePixel = 0
	memFrame.Parent = mainFrame

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingRight = UDim.new(0, 12)
	padding.PaddingTop = UDim.new(0, 4)
	padding.Parent = memFrame

	-- Title
	local title = Instance.new("TextLabel")
	title.Name = "ClientMemTitle"
	title.Size = UDim2.new(1, 0, 0, 14)
	title.BackgroundTransparency = 1
	title.Text = "Client Memory (local caches)"
	title.TextColor3 = Color3.fromRGB(200, 150, 255)
	title.Font = Enum.Font.GothamBold
	title.TextSize = 10
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = memFrame

	-- Memory stats container
	local memContainer = Instance.new("Frame")
	memContainer.Name = "ClientMemContainer"
	memContainer.Size = UDim2.new(1, 0, 0, 36)
	memContainer.Position = UDim2.new(0, 0, 0, 16)
	memContainer.BackgroundTransparency = 1
	memContainer.Parent = memFrame

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	layout.VerticalAlignment = Enum.VerticalAlignment.Top
	layout.Padding = UDim.new(0, 8)
	layout.Parent = memContainer

	-- Client memory stat configs
	local memConfigs = {
		{ key = "PlotConns", label = "PlotConns", color = Color3.fromRGB(168, 85, 247) },
		{ key = "PlacedObjs", label = "Placed", color = Color3.fromRGB(236, 72, 153) },
		{ key = "PlotObjs", label = "PlotObjs", color = Color3.fromRGB(34, 211, 238) },
		{ key = "HiddenObjs", label = "Hidden", color = Color3.fromRGB(251, 191, 36) },
		{ key = "BuildPerms", label = "BuildPerm", color = Color3.fromRGB(34, 197, 94) },
	}

	for _, config in ipairs(memConfigs) do
		local statFrame = Instance.new("Frame")
		statFrame.Name = config.key
		statFrame.Size = UDim2.new(0, 75, 1, 0)
		statFrame.BackgroundTransparency = 1
		statFrame.Parent = memContainer

		local labelTop = Instance.new("TextLabel")
		labelTop.Name = "Label"
		labelTop.Size = UDim2.new(1, 0, 0.5, 0)
		labelTop.BackgroundTransparency = 1
		labelTop.Text = config.label
		labelTop.TextColor3 = COLORS.TextSecondary
		labelTop.Font = Enum.Font.Gotham
		labelTop.TextSize = 10
		labelTop.TextXAlignment = Enum.TextXAlignment.Left
		labelTop.Parent = statFrame

		local valueLabel = Instance.new("TextLabel")
		valueLabel.Name = "Value"
		valueLabel.Size = UDim2.new(1, 0, 0.5, 0)
		valueLabel.Position = UDim2.new(0, 0, 0.5, 0)
		valueLabel.BackgroundTransparency = 1
		valueLabel.Text = "0"
		valueLabel.TextColor3 = config.color
		valueLabel.Font = Enum.Font.GothamBold
		valueLabel.TextSize = 14
		valueLabel.TextXAlignment = Enum.TextXAlignment.Left
		valueLabel.Parent = statFrame

		clientMemoryLabels[config.key] = valueLabel
	end

	return memFrame
end

local function createFilterBar()
	local filterFrame = Instance.new("Frame")
	filterFrame.Name = "FilterFrame"
	filterFrame.Size = UDim2.new(1, 0, 0, CONFIG.FILTER_HEIGHT)
	filterFrame.Position = UDim2.new(0, 0, 0, CONFIG.HEADER_HEIGHT + CONFIG.STATS_HEIGHT + CONFIG.MEMORY_HEIGHT + CONFIG.CLIENT_MEMORY_HEIGHT)
	filterFrame.BackgroundColor3 = COLORS.Header
	filterFrame.BorderSizePixel = 0
	filterFrame.Parent = mainFrame

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 8)
	padding.Parent = filterFrame

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 6)
	layout.Parent = filterFrame

	local filterConfigs = {
		{ key = "save", label = "Save", color = COLORS.save },
		{ key = "load", label = "Load", color = COLORS.load },
		{ key = "cache_hit", label = "Hit", color = COLORS.cache_hit },
		{ key = "cache_miss", label = "Miss", color = COLORS.cache_miss },
		{ key = "throttle", label = "Throttle", color = COLORS.throttle },
		{ key = "error", label = "Error", color = COLORS.error },
		{ key = "info", label = "Info", color = COLORS.info },
	}

	for _, config in ipairs(filterConfigs) do
		local btn = Instance.new("TextButton")
		btn.Name = "Filter_" .. config.key
		btn.Size = UDim2.new(0, 55, 0, 22)
		btn.BackgroundColor3 = filters[config.key] and config.color or COLORS.Background
		btn.BackgroundTransparency = filters[config.key] and 0 or 0.5
		btn.Text = config.label
		btn.TextColor3 = COLORS.TextPrimary
		btn.Font = Enum.Font.Gotham
		btn.TextSize = 11
		btn.Parent = filterFrame
		UIFramework.addCorner(btn, 4)

		btn.MouseButton1Click:Connect(function()
			filters[config.key] = not filters[config.key]
			btn.BackgroundColor3 = filters[config.key] and config.color or COLORS.Background
			btn.BackgroundTransparency = filters[config.key] and 0 or 0.5
			DebugPanel.refreshEventLog()
		end)
	end

	return filterFrame
end

local function createEventLog()
	local logFrame = Instance.new("ScrollingFrame")
	logFrame.Name = "EventLog"
	logFrame.Size = UDim2.new(1, -16, 1, -(CONFIG.HEADER_HEIGHT + CONFIG.STATS_HEIGHT + CONFIG.MEMORY_HEIGHT + CONFIG.CLIENT_MEMORY_HEIGHT + CONFIG.FILTER_HEIGHT + 16))
	logFrame.Position = UDim2.new(0, 8, 0, CONFIG.HEADER_HEIGHT + CONFIG.STATS_HEIGHT + CONFIG.MEMORY_HEIGHT + CONFIG.CLIENT_MEMORY_HEIGHT + CONFIG.FILTER_HEIGHT + 8)
	logFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 25)
	logFrame.BorderSizePixel = 0
	logFrame.ScrollBarThickness = 6
	logFrame.ScrollBarImageColor3 = COLORS.Border
	logFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
	logFrame.Parent = mainFrame
	UIFramework.addCorner(logFrame, 6)

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	layout.VerticalAlignment = Enum.VerticalAlignment.Top
	layout.Padding = UDim.new(0, 2)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = logFrame

	-- Update canvas size when content changes
	layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
		logFrame.CanvasSize = UDim2.new(0, 0, 0, layout.AbsoluteContentSize.Y + 8)
	end)

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 6)
	padding.PaddingRight = UDim.new(0, 6)
	padding.PaddingTop = UDim.new(0, 4)
	padding.Parent = logFrame

	eventLog = logFrame
	return logFrame
end

local function createEventEntry(event, index)
	local eventColor = COLORS[event.type] or COLORS.TextSecondary

	local entry = Instance.new("Frame")
	entry.Name = "Event_" .. index
	entry.Size = UDim2.new(1, -12, 0, CONFIG.EVENT_HEIGHT)
	entry.BackgroundTransparency = 1
	entry.LayoutOrder = -index -- Newest first
	entry.Parent = eventLog

	-- Time stamp
	local timeLabel = Instance.new("TextLabel")
	timeLabel.Name = "Time"
	timeLabel.Size = UDim2.new(0, 60, 1, 0)
	timeLabel.BackgroundTransparency = 1
	timeLabel.Text = event.formattedTime or os.date("%H:%M:%S", event.timestamp)
	timeLabel.TextColor3 = COLORS.TextSecondary
	timeLabel.Font = Enum.Font.Code
	timeLabel.TextSize = 11
	timeLabel.TextXAlignment = Enum.TextXAlignment.Left
	timeLabel.Parent = entry

	-- Event type badge
	local typeBadge = Instance.new("TextLabel")
	typeBadge.Name = "Type"
	typeBadge.Size = UDim2.new(0, 50, 0, 16)
	typeBadge.Position = UDim2.new(0, 65, 0.5, 0)
	typeBadge.AnchorPoint = Vector2.new(0, 0.5)
	typeBadge.BackgroundColor3 = eventColor
	typeBadge.BackgroundTransparency = 0.3
	typeBadge.Text = string.upper(event.type):sub(1, 6)
	typeBadge.TextColor3 = eventColor
	typeBadge.Font = Enum.Font.Code
	typeBadge.TextSize = 10
	typeBadge.Parent = entry
	UIFramework.addCorner(typeBadge, 3)

	-- Player name
	local playerLabel = Instance.new("TextLabel")
	playerLabel.Name = "Player"
	playerLabel.Size = UDim2.new(0, 80, 1, 0)
	playerLabel.Position = UDim2.new(0, 120, 0, 0)
	playerLabel.BackgroundTransparency = 1
	playerLabel.Text = event.player or "?"
	playerLabel.TextColor3 = COLORS.TextPrimary
	playerLabel.Font = Enum.Font.Gotham
	playerLabel.TextSize = 11
	playerLabel.TextXAlignment = Enum.TextXAlignment.Left
	playerLabel.TextTruncate = Enum.TextTruncate.AtEnd
	playerLabel.Parent = entry

	-- Details (bytes, message, etc.)
	local details = event.details or {}
	local detailText = ""
	if details.bytes then
		detailText = formatBytes(details.bytes)
	elseif details.message then
		detailText = details.message:sub(1, 40)
	end

	if detailText ~= "" then
		local detailLabel = Instance.new("TextLabel")
		detailLabel.Name = "Details"
		detailLabel.Size = UDim2.new(1, -210, 1, 0)
		detailLabel.Position = UDim2.new(0, 205, 0, 0)
		detailLabel.BackgroundTransparency = 1
		detailLabel.Text = detailText
		detailLabel.TextColor3 = COLORS.TextSecondary
		detailLabel.Font = Enum.Font.Gotham
		detailLabel.TextSize = 11
		detailLabel.TextXAlignment = Enum.TextXAlignment.Left
		detailLabel.TextTruncate = Enum.TextTruncate.AtEnd
		detailLabel.Parent = entry
	end

	return entry
end

-- ============================================================================
-- UPDATE FUNCTIONS
-- ============================================================================

function DebugPanel.updateStats(stats)
	if not stats then return end

	if statsLabels.saves then
		statsLabels.saves.Text = formatNumber(stats.saveCount or 0)
	end
	if statsLabels.loads then
		statsLabels.loads.Text = formatNumber(stats.loadCount or 0)
	end
	if statsLabels.cacheRate then
		statsLabels.cacheRate.Text = (stats.cacheHitRate or 0) .. "%"
	end
	if statsLabels.bytes then
		statsLabels.bytes.Text = formatBytes(stats.totalBytesSaved or 0)
	end

	-- Update memory stats
	if stats.memoryStats then
		for key, value in pairs(stats.memoryStats) do
			if memoryLabels[key] then
				memoryLabels[key].Text = tostring(value)
			end
		end
	end

	-- Update player count if available
	if stats.playerCount and memoryLabels.Players then
		memoryLabels.Players.Text = tostring(stats.playerCount)
	end
end

--[[
	Register a client-side memory tracker
	@param key - Key matching clientMemoryLabels
	@param getSizeFunc - Function returning current size
]]
function DebugPanel.registerClientMemoryTracker(key, getSizeFunc)
	clientMemoryTrackers[key] = getSizeFunc
end

--[[
	Update client-side memory stats
]]
function DebugPanel.updateClientMemory()
	for key, getSizeFunc in pairs(clientMemoryTrackers) do
		if clientMemoryLabels[key] then
			local success, size = pcall(getSizeFunc)
			if success then
				clientMemoryLabels[key].Text = tostring(size)
			else
				clientMemoryLabels[key].Text = "?"
			end
		end
	end
end

function DebugPanel.refreshEventLog()
	if not eventLog then return end

	-- Clear existing entries
	for _, child in ipairs(eventLog:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end

	-- Add filtered events
	local index = 0
	for _, event in ipairs(events) do
		if filters[event.type] then
			index = index + 1
			createEventEntry(event, index)
		end
	end
end

function DebugPanel.addEvent(event)
	-- Add to front of list
	table.insert(events, 1, event)

	-- Trim to max events
	while #events > CONFIG.MAX_EVENTS do
		table.remove(events)
	end

	-- Refresh if visible and filter allows
	if isVisible and filters[event.type] then
		-- Just add the new entry at the top
		createEventEntry(event, #events)
	end
end

-- ============================================================================
-- SHOW/HIDE
-- ============================================================================

function DebugPanel.show()
	if not isAdmin() then
		warn("[DebugPanel] Access denied - admin only")
		return
	end

	if not mainFrame then
		DebugPanel.createUI()
	end

	-- Fetch initial stats
	if DebugGetDataStoreStats then
		local success, stats, recentEvents = pcall(function()
			return DebugGetDataStoreStats:InvokeServer()
		end)
		if success then
			DebugPanel.updateStats(stats)
			if recentEvents then
				events = recentEvents
				DebugPanel.refreshEventLog()
			end
		end
	end

	-- Start listening for events
	if DebugToggleListener and not isListening then
		DebugToggleListener:FireServer(true)
		isListening = true
	end

	-- Update client memory immediately
	DebugPanel.updateClientMemory()

	mainFrame.Visible = true
	isVisible = true

	-- Start auto-refresh loop for client memory
	task.spawn(function()
		while isVisible do
			task.wait(1) -- Update every second
			if isVisible then
				DebugPanel.updateClientMemory()
			end
		end
	end)
end

function DebugPanel.hide()
	if mainFrame then
		mainFrame.Visible = false
	end

	-- Stop listening
	if DebugToggleListener and isListening then
		DebugToggleListener:FireServer(false)
		isListening = false
	end

	isVisible = false
end

function DebugPanel.toggle()
	if isVisible then
		DebugPanel.hide()
	else
		DebugPanel.show()
	end
end

-- ============================================================================
-- CLEANUP
-- ============================================================================

function DebugPanel.cleanup()
	-- Disconnect all tracked connections
	for name, conn in pairs(connections) do
		if conn and typeof(conn) == "RBXScriptConnection" then
			conn:Disconnect()
		end
	end
	connections = {}
end

function DebugPanel.destroy()
	DebugPanel.hide()
	DebugPanel.cleanup()

	if mainFrame then
		mainFrame:Destroy()
		mainFrame = nil
	end
	if screenGui then
		screenGui:Destroy()
		screenGui = nil
	end

	-- Reset state
	eventLog = nil
	statsLabels = {}
	memoryLabels = {}
	clientMemoryLabels = {}
	events = {}

	print("[DebugPanel] Destroyed and cleaned up")
end

-- ============================================================================
-- MAIN UI CREATION
-- ============================================================================

function DebugPanel.createUI()
	-- Get or create ScreenGui
	local playerGui = LocalPlayer:WaitForChild("PlayerGui")
	screenGui = playerGui:FindFirstChild("DebugPanelGui")
	if not screenGui then
		screenGui = Instance.new("ScreenGui")
		screenGui.Name = "DebugPanelGui"
		screenGui.ResetOnSpawn = false
		screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		screenGui.DisplayOrder = 100
		screenGui.Parent = playerGui
	end

	-- Main frame
	mainFrame = Instance.new("Frame")
	mainFrame.Name = "DebugPanel"
	mainFrame.Size = UDim2.new(0, CONFIG.WIDTH, 0, CONFIG.HEIGHT)
	mainFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
	mainFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	mainFrame.BackgroundColor3 = COLORS.Background
	mainFrame.Visible = false
	mainFrame.Parent = screenGui
	UIFramework.addCorner(mainFrame, 10)
	UIFramework.addStroke(mainFrame, COLORS.Border, 1)

	-- Make draggable
	local dragging = false
	local dragStart, startPos

	local function updateDrag(input)
		local delta = input.Position - dragStart
		mainFrame.Position = UDim2.new(
			startPos.X.Scale, startPos.X.Offset + delta.X,
			startPos.Y.Scale, startPos.Y.Offset + delta.Y
		)
	end

	createHeader().InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = true
			dragStart = input.Position
			startPos = mainFrame.Position

			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
				end
			end)
		end
	end)

	-- Track drag connection for cleanup
	if connections.dragInput then
		connections.dragInput:Disconnect()
	end
	connections.dragInput = UserInputService.InputChanged:Connect(function(input)
		if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
			updateDrag(input)
		end
	end)

	createStatsRow()
	createMemoryRow()
	createClientMemoryRow()
	createFilterBar()
	createEventLog()

	print("[DebugPanel] UI created!")
end

-- ============================================================================
-- INITIALIZATION
-- ============================================================================

function DebugPanel.initialize()
	-- Wait for remotes
	Remotes = ReplicatedStorage:WaitForChild("Remotes", 10)
	if Remotes then
		DebugGetDataStoreStats = Remotes:FindFirstChild("DebugGetDataStoreStats")
		DebugDataStoreEvent = Remotes:FindFirstChild("DebugDataStoreEvent")
		DebugToggleListener = Remotes:FindFirstChild("DebugToggleListener")

		-- Listen for real-time events from server
		if DebugDataStoreEvent then
			-- Cleanup old connection if exists
			if connections.dataStoreEvent then
				connections.dataStoreEvent:Disconnect()
			end
			connections.dataStoreEvent = DebugDataStoreEvent.OnClientEvent:Connect(function(event)
				DebugPanel.addEvent(event)
			end)
		end
	end

	-- Register client-side memory trackers
	local function safeRequire(path)
		local success, result = pcall(function()
			return require(path)
		end)
		return success and result or nil
	end

	-- Try to get BuildState
	local BuildingSystem = LocalPlayer:WaitForChild("PlayerScripts"):FindFirstChild("BuildingSystem")
	if BuildingSystem then
		local BuildState = safeRequire(BuildingSystem:FindFirstChild("BuildState"))
		if BuildState then
			-- PlacedObjs - BuildState.placedObjects
			DebugPanel.registerClientMemoryTracker("PlacedObjs", function()
				local count = 0
				if BuildState.placedObjects then
					for _ in pairs(BuildState.placedObjects) do count = count + 1 end
				end
				return count
			end)

			-- PlotObjs - BuildState.plotObjects
			DebugPanel.registerClientMemoryTracker("PlotObjs", function()
				local count = 0
				if BuildState.plotObjects then
					for _ in pairs(BuildState.plotObjects) do count = count + 1 end
				end
				return count
			end)
		end

		-- Try to get PlotClient
		local PlotClient = safeRequire(BuildingSystem:FindFirstChild("PlotClient"))
		if PlotClient and PlotClient._getConnections then
			DebugPanel.registerClientMemoryTracker("PlotConns", function()
				local conns = PlotClient._getConnections()
				local count = 0
				if conns then
					for _ in pairs(conns) do count = count + 1 end
				end
				return count
			end)
		end

		-- Try to get PermissionClient
		local PermissionClient = safeRequire(BuildingSystem:FindFirstChild("PermissionClient"))
		if PermissionClient then
			if PermissionClient._getHiddenObjects then
				DebugPanel.registerClientMemoryTracker("HiddenObjs", function()
					local hidden = PermissionClient._getHiddenObjects()
					local count = 0
					if hidden then
						for _ in pairs(hidden) do count = count + 1 end
					end
					return count
				end)
			end

			if PermissionClient._getBuildPermittedPlots then
				DebugPanel.registerClientMemoryTracker("BuildPerms", function()
					local perms = PermissionClient._getBuildPermittedPlots()
					local count = 0
					if perms then
						for _ in pairs(perms) do count = count + 1 end
					end
					return count
				end)
			end
		end
	end

	-- F9 to toggle
	if connections.f9Toggle then
		connections.f9Toggle:Disconnect()
	end
	connections.f9Toggle = UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed then return end
		if input.KeyCode == Enum.KeyCode.F9 then
			DebugPanel.toggle()
		end
	end)

	print("[DebugPanel] Initialized! Press F9 to toggle (admin only)")
end

return DebugPanel
