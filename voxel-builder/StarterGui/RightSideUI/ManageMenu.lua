--[[
	ManageMenu - Player permissions management popup

	Shows:
	- List of all online players
	- Toggle switches for Hide/Restrict/Build per player
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UIFramework = require(ReplicatedStorage.UIFramework.UIFramework)
local MenuManager = UIFramework.MenuManager
local UI = UIFramework.UIComponents
local Toast = UIFramework.Toast

local ManageMenu = {}

-- UIState is passed during create()
local UIState = nil

-- Remotes
local Remotes = nil
local GetPlotPermissions = nil
local SetPlotPermission = nil
local GetOnlinePlayers = nil
local PermissionChanged = nil

-- Local player reference
local LocalPlayer = Players.LocalPlayer

-- Permission cache (synced from server)
local permissionCache = {}

-- Online players cache (reduces server calls)
local onlinePlayersCache = nil
local onlinePlayersCacheTime = 0
local PLAYER_CACHE_DURATION = 5 -- seconds

-- Toggle references for each player (so we can update without full refresh)
-- Structure: { [usedId] = { hide = toggleObj, restrict = toggleObj, build = toggleObj } }
local playerToggles = {}

-- Event connection tracking (to prevent duplicates on re-create)
local eventConnections = {
	permissionChanged = nil,
	playerAdded = nil,
	playerRemoving = nil,
}

-- ============================================================================
-- CONFIGURATION
-- ============================================================================
local CONFIG = {
	MENU_WIDTH = 420,
	MENU_HEIGHT = 500,
	ROW_HEIGHT = 72,
	TOGGLE_WIDTH = 40,
	TOGGLE_HEIGHT = 20,
}

-- Toggle colors
local TOGGLE_COLORS = {
	hide = Color3.fromRGB(239, 68, 68),     -- Red
	restrict = Color3.fromRGB(251, 191, 36), -- Yellow/Orange
	build = Color3.fromRGB(34, 197, 94),     -- Green
	off = Color3.fromRGB(60, 60, 75),        -- Gray
}

-- ============================================================================
-- CREATE
-- ============================================================================
function ManageMenu.create(uiState)
	UIState = uiState
	local Colors = UIState.Colors
	local ui = UIState.ui

	-- Wait for remotes
	Remotes = ReplicatedStorage:WaitForChild("Remotes", 10)
	if Remotes then
		GetPlotPermissions = Remotes:FindFirstChild("GetPlotPermissions")
		SetPlotPermission = Remotes:FindFirstChild("SetPlotPermission")
		GetOnlinePlayers = Remotes:FindFirstChild("GetOnlinePlayers")
		PermissionChanged = Remotes:FindFirstChild("PermissionChanged")

		-- Listen for permission changes from server (disconnect existing to prevent duplicates)
		if PermissionChanged then
			if eventConnections.permissionChanged then
				eventConnections.permissionChanged:Disconnect()
			end
			eventConnections.permissionChanged = PermissionChanged.OnClientEvent:Connect(function(plotOwnerId, targetUserId, permissions)
				-- Update local cache if this affects us
				if plotOwnerId == LocalPlayer.UserId then
					permissionCache[tostring(targetUserId)] = permissions
					-- Update toggle states directly if menu is open (no full refresh!)
					if UIState.state.manageMenuOpen then
						ManageMenu.updatePlayerToggles(targetUserId, permissions)
					end
				end
			end)
		end
	end

	-- Listen for player changes - invalidate cache and refresh if menu open
	-- Disconnect existing connections to prevent duplicates on re-create
	if eventConnections.playerAdded then
		eventConnections.playerAdded:Disconnect()
	end
	eventConnections.playerAdded = Players.PlayerAdded:Connect(function()
		-- Invalidate cache so next refresh fetches fresh data
		onlinePlayersCache = nil
		onlinePlayersCacheTime = 0
		if UIState.state.manageMenuOpen then
			ManageMenu.refreshPlayerList()
		end
	end)

	if eventConnections.playerRemoving then
		eventConnections.playerRemoving:Disconnect()
	end
	eventConnections.playerRemoving = Players.PlayerRemoving:Connect(function()
		-- Invalidate cache so next refresh fetches fresh data
		onlinePlayersCache = nil
		onlinePlayersCacheTime = 0
		if UIState.state.manageMenuOpen then
			task.wait(0.1) -- Small delay for player to actually leave
			ManageMenu.refreshPlayerList()
		end
	end)

	-- Main popup frame
	local menu = Instance.new("Frame")
	menu.Name = "ManageMenu"
	menu.Size = UDim2.new(0, CONFIG.MENU_WIDTH, 0, CONFIG.MENU_HEIGHT)
	menu.Position = UDim2.new(0.5, 0, 0.5, 0)
	menu.AnchorPoint = Vector2.new(0.5, 0.5)
	menu.BackgroundColor3 = Colors.Background
	menu.BackgroundTransparency = 0.05
	menu.Visible = false
	menu.Parent = ui.screenGui

	UIFramework.addCorner(menu, 14)
	UIFramework.addStroke(menu, Colors.SlotBorder, 2)

	ui.manageMenu = menu
	UIFramework.registerComponent("ManageMenu", menu)

	-- Header
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, -24, 0, 50)
	header.Position = UDim2.new(0, 12, 0, 12)
	header.BackgroundTransparency = 1
	header.Parent = menu

	local title = UI.createLabel({
		name = "Title",
		text = "Manage Players",
		size = UDim2.new(0.6, 0, 0, 24),
		color = Colors.TextPrimary,
		font = Enum.Font.GothamBold,
		minSize = 14, maxSize = 20,
		parent = header,
	})

	local subtitle = UI.createLabel({
		name = "Subtitle",
		text = "Control who can access your plot",
		size = UDim2.new(0.8, 0, 0, 16),
		position = UDim2.new(0, 0, 0, 28),
		color = Colors.TextMuted,
		font = Enum.Font.Gotham,
		minSize = 10, maxSize = 12,
		parent = header,
	})

	-- Close button
	local closeBtn = UI.createButton({
		name = "CloseBtn",
		size = UDim2.new(0, 32, 0, 32),
		position = UDim2.new(1, 0, 0, 0),
		anchor = Vector2.new(1, 0),
		bgColor = Colors.SlotBg,
		text = "X",
		textColor = Colors.TextSecondary,
		cornerRadius = 6, minSize = 12, maxSize = 16,
		parent = header,
	})
	closeBtn.MouseButton1Click:Connect(function()
		ManageMenu.close()
	end)

	-- Toggle labels row
	local labelsRow = Instance.new("Frame")
	labelsRow.Name = "LabelsRow"
	labelsRow.Size = UDim2.new(1, -24, 0, 20)
	labelsRow.Position = UDim2.new(0, 12, 0, 62)
	labelsRow.BackgroundTransparency = 1
	labelsRow.Parent = menu

	-- Right-aligned toggle labels
	local toggleLabels = { "Hide", "Restrict", "Build" }
	local toggleColors = { Colors.TextSecondary, TOGGLE_COLORS.restrict, TOGGLE_COLORS.build }
	for i, labelText in ipairs(toggleLabels) do
		local label = Instance.new("TextLabel")
		label.Name = labelText .. "Label"
		label.Size = UDim2.new(0, 50, 1, 0)
		label.Position = UDim2.new(1, -170 + (i - 1) * 55, 0, 0)
		label.BackgroundTransparency = 1
		label.Text = labelText
		label.TextColor3 = toggleColors[i]
		label.TextSize = 10
		label.Font = Enum.Font.GothamBold
		label.TextXAlignment = Enum.TextXAlignment.Center
		label.Parent = labelsRow
	end

	-- Player list scroll frame
	local playerList = Instance.new("ScrollingFrame")
	playerList.Name = "PlayerList"
	playerList.Size = UDim2.new(1, -24, 1, -100)
	playerList.Position = UDim2.new(0, 12, 0, 85)
	playerList.BackgroundColor3 = Colors.Panel
	playerList.BackgroundTransparency = 0.5
	playerList.BorderSizePixel = 0
	playerList.ScrollBarThickness = 4
	playerList.ScrollBarImageColor3 = Colors.SlotBorder
	playerList.AutomaticCanvasSize = Enum.AutomaticSize.Y
	playerList.Parent = menu

	UIFramework.addCorner(playerList, 8)
	ui.managePlayerList = playerList

	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 6)
	listLayout.Parent = playerList

	local listPadding = Instance.new("UIPadding")
	listPadding.PaddingTop = UDim.new(0, 8)
	listPadding.PaddingBottom = UDim.new(0, 8)
	listPadding.PaddingLeft = UDim.new(0, 8)
	listPadding.PaddingRight = UDim.new(0, 8)
	listPadding.Parent = playerList

	-- Prepare popup animations
	UIFramework.preparePopup(menu)

	-- Register with MenuManager
	MenuManager.registerMenu({
		id = "manageMenu",
		frame = menu,
		layer = MenuManager.Layer.FLOATING_POPUP,
		onOpen = function()
			UIState.state.manageMenuOpen = true
			ManageMenu.refreshPlayerList()
		end,
		onClose = function()
			UIState.state.manageMenuOpen = false
		end,
	})

	-- Use MenuManager API for proper coordination with other menus
	local api = MenuManager.createAPI("manageMenu")
	ManageMenu.open = api.open
	ManageMenu.close = api.close
	ManageMenu.toggle = api.toggle
	ManageMenu.isOpen = api.isOpen
end

-- ============================================================================
-- CREATE TOGGLE SWITCH
-- ============================================================================
function ManageMenu.createToggle(parent, permType, initialState, onToggle)
	local Colors = UIState.Colors
	local onColor = TOGGLE_COLORS[permType] or TOGGLE_COLORS.build

	-- Container
	local toggle = Instance.new("Frame")
	toggle.Name = permType .. "Toggle"
	toggle.Size = UDim2.new(0, CONFIG.TOGGLE_WIDTH, 0, CONFIG.TOGGLE_HEIGHT)
	toggle.BackgroundColor3 = initialState and onColor or TOGGLE_COLORS.off
	toggle.Parent = parent

	UIFramework.addCorner(toggle, CONFIG.TOGGLE_HEIGHT / 2)

	-- Knob
	local knob = Instance.new("Frame")
	knob.Name = "Knob"
	knob.Size = UDim2.new(0, CONFIG.TOGGLE_HEIGHT - 4, 0, CONFIG.TOGGLE_HEIGHT - 4)
	knob.Position = initialState
		and UDim2.new(1, -(CONFIG.TOGGLE_HEIGHT - 2), 0.5, 0)
		or UDim2.new(0, 2, 0.5, 0)
	knob.AnchorPoint = Vector2.new(0, 0.5)
	knob.BackgroundColor3 = Color3.new(1, 1, 1)
	knob.Parent = toggle

	UIFramework.addCorner(knob, (CONFIG.TOGGLE_HEIGHT - 4) / 2)

	-- Click area
	local clickArea = Instance.new("TextButton")
	clickArea.Name = "ClickArea"
	clickArea.Size = UDim2.new(1, 0, 1, 0)
	clickArea.BackgroundTransparency = 1
	clickArea.Text = ""
	clickArea.Parent = toggle

	-- State tracking
	local state = initialState

	-- Update function
	local function updateVisual(newState)
		state = newState
		local targetColor = newState and onColor or TOGGLE_COLORS.off
		local targetPos = newState
			and UDim2.new(1, -(CONFIG.TOGGLE_HEIGHT - 2), 0.5, 0)
			or UDim2.new(0, 2, 0.5, 0)

		UIFramework.smoothTween(toggle, { BackgroundColor3 = targetColor }, 0.15):Play()
		UIFramework.smoothTween(knob, { Position = targetPos }, 0.15):Play()
	end

	clickArea.MouseButton1Click:Connect(function()
		local newState = not state
		updateVisual(newState)
		if onToggle then
			onToggle(newState)
		end
	end)

	return {
		frame = toggle,
		setState = updateVisual,
		getState = function() return state end,
	}
end

-- ============================================================================
-- REFRESH PLAYER LIST
-- ============================================================================
function ManageMenu.refreshPlayerList()
	local ui = UIState.ui
	local Colors = UIState.Colors

	if not ui.managePlayerList then return end

	-- Clear player rows only (preserve UIListLayout, UIPadding, etc.)
	playerToggles = {}
	for _, child in ipairs(ui.managePlayerList:GetChildren()) do
		if child:IsA("Frame") and child.Name:find("Player") then
			child:Destroy()
		end
	end

	-- Fetch online players from server (with caching)
	if not GetOnlinePlayers then
		warn("[ManageMenu] GetOnlinePlayers remote not found")
		return
	end

	local now = os.time()
	local players

	-- Use cache if available and fresh
	if onlinePlayersCache and (now - onlinePlayersCacheTime) < PLAYER_CACHE_DURATION then
		players = onlinePlayersCache
	else
		-- Fetch from server and update cache
		players = GetOnlinePlayers:InvokeServer()
		if players then
			onlinePlayersCache = players
			onlinePlayersCacheTime = now
		end
	end

	if not players then
		warn("[ManageMenu] Failed to get online players")
		return
	end

	-- Fetch current permissions
	if GetPlotPermissions then
		permissionCache = GetPlotPermissions:InvokeServer() or {}
	end

	-- Show "No other players" message if alone
	if #players == 0 then
		local emptyLabel = Instance.new("TextLabel")
		emptyLabel.Name = "EmptyMessage"
		emptyLabel.Size = UDim2.new(1, 0, 0, 60)
		emptyLabel.BackgroundTransparency = 1
		emptyLabel.Text = "No other players in game"
		emptyLabel.TextColor3 = Colors.TextMuted
		emptyLabel.TextSize = 14
		emptyLabel.Font = Enum.Font.Gotham
		emptyLabel.Parent = ui.managePlayerList
		return
	end

	-- Create player rows
	for i, playerData in ipairs(players) do
		ManageMenu.createPlayerRow(playerData, i)
	end
end

-- ============================================================================
-- CREATE PLAYER ROW
-- ============================================================================
function ManageMenu.createPlayerRow(playerData, index)
	local ui = UIState.ui
	local Colors = UIState.Colors

	-- Get permissions for this player
	local perms = permissionCache[tostring(playerData.userId)] or { hide = false, restrict = false, build = false }

	local row = Instance.new("Frame")
	row.Name = "Player_" .. playerData.userId
	row.Size = UDim2.new(1, 0, 0, CONFIG.ROW_HEIGHT)
	row.BackgroundColor3 = Colors.SlotBg
	row.LayoutOrder = index
	row.Parent = ui.managePlayerList

	UIFramework.addCorner(row, 8)

	-- Avatar thumbnail
	local avatarFrame = Instance.new("Frame")
	avatarFrame.Name = "Avatar"
	avatarFrame.Size = UDim2.new(0, 50, 0, 50)
	avatarFrame.Position = UDim2.new(0, 10, 0.5, 0)
	avatarFrame.AnchorPoint = Vector2.new(0, 0.5)
	avatarFrame.BackgroundColor3 = Colors.Panel
	avatarFrame.Parent = row
	UIFramework.addCorner(avatarFrame, 25)

	-- Load avatar image
	local avatarImage = Instance.new("ImageLabel")
	avatarImage.Name = "Image"
	avatarImage.Size = UDim2.new(1, 0, 1, 0)
	avatarImage.BackgroundTransparency = 1
	avatarImage.Image = Players:GetUserThumbnailAsync(
		playerData.userId,
		Enum.ThumbnailType.HeadShot,
		Enum.ThumbnailSize.Size100x100
	)
	avatarImage.Parent = avatarFrame
	UIFramework.addCorner(avatarImage, 25)

	-- Display name
	local displayName = UI.createLabel({
		name = "DisplayName",
		text = playerData.displayName,
		size = UDim2.new(0, 140, 0, 22),
		position = UDim2.new(0, 68, 0, 14),
		color = Colors.TextPrimary,
		font = Enum.Font.GothamBold,
		minSize = 12, maxSize = 14,
		parent = row,
	})

	-- Username
	local username = UI.createLabel({
		name = "Username",
		text = "@" .. playerData.username,
		size = UDim2.new(0, 140, 0, 18),
		position = UDim2.new(0, 68, 0, 38),
		color = Colors.TextMuted,
		font = Enum.Font.Gotham,
		minSize = 10, maxSize = 12,
		parent = row,
	})

	-- Toggle container (right side)
	local toggleContainer = Instance.new("Frame")
	toggleContainer.Name = "Toggles"
	toggleContainer.Size = UDim2.new(0, 160, 0, CONFIG.TOGGLE_HEIGHT)
	toggleContainer.Position = UDim2.new(1, -10, 0.5, 0)
	toggleContainer.AnchorPoint = Vector2.new(1, 0.5)
	toggleContainer.BackgroundTransparency = 1
	toggleContainer.Parent = row

	-- Store toggle references for this player
	local toggleRefs = {}
	playerToggles[playerData.userId] = toggleRefs

	-- Create the three toggles
	local toggleTypes = { "hide", "restrict", "build" }
	for i, permType in ipairs(toggleTypes) do
		local toggle = ManageMenu.createToggle(
			toggleContainer,
			permType,
			perms[permType] or false,
			function(newState)
				ManageMenu.handleToggleChange(playerData.userId, permType, newState, toggleRefs)
			end
		)
		toggle.frame.Position = UDim2.new(0, (i - 1) * 55, 0.5, 0)
		toggle.frame.AnchorPoint = Vector2.new(0, 0.5)
		toggleRefs[permType] = toggle
	end

	return row
end

-- ============================================================================
-- HANDLE TOGGLE CHANGE (with mutual exclusivity)
-- ============================================================================
function ManageMenu.handleToggleChange(targetUserId, permType, newState, toggleRefs)
	-- Restrict and Build are mutually exclusive
	if newState then
		if permType == "restrict" and toggleRefs.build and toggleRefs.build.getState() then
			-- Turning ON restrict -> turn OFF build
			toggleRefs.build.setState(false)
			ManageMenu.setPermission(targetUserId, "build", false)
		elseif permType == "build" and toggleRefs.restrict and toggleRefs.restrict.getState() then
			-- Turning ON build -> turn OFF restrict
			toggleRefs.restrict.setState(false)
			ManageMenu.setPermission(targetUserId, "restrict", false)
		end
	end

	-- Set the actual permission
	ManageMenu.setPermission(targetUserId, permType, newState)
end

-- ============================================================================
-- UPDATE PLAYER TOGGLES (without full refresh)
-- ============================================================================
function ManageMenu.updatePlayerToggles(targetUserId, permissions)
	local toggleRefs = playerToggles[targetUserId]
	if not toggleRefs then return end

	-- Update each toggle state
	if toggleRefs.hide then
		toggleRefs.hide.setState(permissions.hide or false)
	end
	if toggleRefs.restrict then
		toggleRefs.restrict.setState(permissions.restrict or false)
	end
	if toggleRefs.build then
		toggleRefs.build.setState(permissions.build or false)
	end
end

-- ============================================================================
-- SET PERMISSION
-- ============================================================================
function ManageMenu.setPermission(targetUserId, permType, value)
	if not SetPlotPermission then
		Toast.error("Permissions unavailable", 2)
		return
	end

	-- Optimistically update local cache
	local key = tostring(targetUserId)
	if not permissionCache[key] then
		permissionCache[key] = { hide = false, restrict = false, build = false }
	end
	permissionCache[key][permType] = value

	-- Send to server
	task.spawn(function()
		local success, err = SetPlotPermission:InvokeServer(targetUserId, permType, value)
		if not success then
			-- Revert on failure
			permissionCache[key][permType] = not value
			Toast.error("Failed to update", 2)
			warn("[ManageMenu] Failed to set permission:", err)
			-- Refresh UI to show correct state
			ManageMenu.refreshPlayerList()
		else
			-- Show feedback
			local action = value and "enabled" or "disabled"
			local permName = permType:sub(1, 1):upper() .. permType:sub(2)
			Toast.success(permName .. " " .. action, 1.5)
		end
	end)
end

return ManageMenu
