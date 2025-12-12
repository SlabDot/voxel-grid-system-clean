--[[
	ManageMenu - Player permissions management popup with scene-based UI

	Loads pre-built ManageMenu UI from DoneScreens folder and wires up logic.
	Clones Player_Template for each online player and updates dynamically.
	Features: Hide/Restrict/Build permission toggles per player.

	Framework Integration:
	- Uses Grid system for positioning (centered popup)
	- Uses UIFramework animations and sound effects
	- Uses Focus Mode for immersive overlay + zoom

	Scene UI Structure (in StarterGui/DoneScreens/ManageMenu):
	- ManageMenu [Frame]
	  - Header [Frame]
	    - HeaderTxT [Frame] > TxT [TextLabel] - "Manage Players"
	    - CloseButton [ImageButton]
	  - Content [Frame]
	    - LabelsRow [Frame] - Hide/Restrict/Build column headers
	    - PlayerList [ScrollingFrame]
	      - Player_Template [Frame] - Template for player rows (hidden)
	        - Avatar [Frame] > Image [ImageLabel]
	        - DisplayName [TextLabel]
	        - Username [TextLabel]
	        - Toggles [Frame] > hideToggle, restrictToggle, buildToggle
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UIFramework = require(ReplicatedStorage.UIFramework.UIFramework)
local SceneUI = UIFramework.SceneUI
local MenuManager = UIFramework.MenuManager
local Toast = UIFramework.Toast
local Grid = UIFramework.Grid
local Styling = UIFramework.Styling

local ManageMenu = {}

-- UIState is passed during create()
local UIState = nil

-- Internal state
local state = {
	frame = nil,         -- Cloned ManageMenu frame
	focusMode = nil,     -- Focus mode (background + zoom) from UIFramework
	playerList = nil,    -- ScrollingFrame for players
}

-- Connections for cleanup
local connections = {}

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

-- Online players cache
local onlinePlayersCache = nil
local onlinePlayersCacheTime = 0
local PLAYER_CACHE_DURATION = 5

-- Toggle references for each player
local playerToggles = {}

-- Event connection tracking
local eventConnections = {
	permissionChanged = nil,
	playerAdded = nil,
	playerRemoving = nil,
}

-- ============================================================================
-- CONFIGURATION
-- ============================================================================
local CONFIG = {
	-- Scene UI name (in DoneScreens folder)
	SCENE_NAME = "ManageMenu",

	-- Grid positioning (24 columns x 48 rows)
	GRID = {
		colSpan = 11,       -- Width in grid columns
		rowSpan = 32,       -- Height in grid rows
		topOffset = 6,      -- Offset from top in rows
	},
}

-- Toggle colors
local TOGGLE_COLORS = {
	hide = Color3.fromRGB(239, 68, 68),
	restrict = Color3.fromRGB(251, 191, 36),
	build = Color3.fromRGB(34, 197, 94),
	off = Color3.fromRGB(60, 60, 75),
}

-- ============================================================================
-- TOGGLE HELPERS (for scene UI toggles)
-- ============================================================================
local function setToggleState(toggle, isOn, onColor)
	if not toggle then return end

	local knob = toggle:FindFirstChild("Knob")
	local targetColor = isOn and onColor or TOGGLE_COLORS.off
	local targetPos = isOn
		and UDim2.new(0.50, 0, 0.5, 0)
		or UDim2.new(0.05, 0, 0.5, 0)

	UIFramework.smoothTween(toggle, { BackgroundColor3 = targetColor }, 0.15):Play()
	if knob then
		UIFramework.smoothTween(knob, { Position = targetPos }, 0.15):Play()
	end
end

local function wireToggle(toggle, permType, userId, toggleRefs)
	local onColor = TOGGLE_COLORS[permType] or TOGGLE_COLORS.build
	local clickArea = toggle:FindFirstChild("ClickArea")
	if not clickArea then return end

	-- Track state via attribute
	toggle:SetAttribute("IsOn", false)

	clickArea.MouseButton1Click:Connect(function()
		local newState = not toggle:GetAttribute("IsOn")
		toggle:SetAttribute("IsOn", newState)
		setToggleState(toggle, newState, onColor)
		ManageMenu.handleToggleChange(userId, permType, newState, toggleRefs)
	end)

	return {
		setState = function(isOn)
			toggle:SetAttribute("IsOn", isOn)
			setToggleState(toggle, isOn, onColor)
		end,
		getState = function()
			return toggle:GetAttribute("IsOn") or false
		end,
	}
end

-- ============================================================================
-- WIRE UI ELEMENTS
-- ============================================================================
local function wireUIElements()
	if not state.frame then return end

	-- Wire close button
	local closeButton = SceneUI.findByPath(state.frame, "Header.CloseButton")
	if closeButton then
		connections.closeClick = closeButton.MouseButton1Click:Connect(function()
			if UIFramework.SoundManager then
				UIFramework.SoundManager.playButtonClick()
			end
			ManageMenu.close()
		end)

		connections.closeEnter = closeButton.MouseEnter:Connect(function()
			UIFramework.smoothTween(closeButton, { ImageTransparency = 0.3 }, 0.15):Play()
		end)
		connections.closeLeave = closeButton.MouseLeave:Connect(function()
			UIFramework.smoothTween(closeButton, { ImageTransparency = 0 }, 0.15):Play()
		end)
	end

	-- Get player list reference
	state.playerList = state.frame:FindFirstChild("PlayerList", true)
end

-- ============================================================================
-- APPLY FRAMEWORK STYLING
-- ============================================================================
local function applyFrameworkStyling()
	if not state.frame then return end

	local position, size = Grid.gridTopCentered(CONFIG.GRID.colSpan, CONFIG.GRID.rowSpan, CONFIG.GRID.topOffset)
	state.frame.Position = position
	state.frame.Size = size
	state.frame.AnchorPoint = Vector2.new(0.5, 0)
end

-- ============================================================================
-- UPDATE LAYOUT (Responsive)
-- ============================================================================
local function updateLayout()
	if not state.frame then return end

	local position, size = Grid.gridTopCentered(CONFIG.GRID.colSpan, CONFIG.GRID.rowSpan, CONFIG.GRID.topOffset)
	state.frame.Position = position
	state.frame.Size = size
end

-- ============================================================================
-- REFRESH PLAYER LIST (Uses template from scene UI)
-- ============================================================================
function ManageMenu.refreshPlayerList()
	if not state.playerList then return end

	local Colors = UIState.Colors

	-- Get the template
	local template = state.playerList:FindFirstChild("Player_Template")
	if not template then
		warn("[ManageMenu] Player_Template not found in scene UI")
		return
	end

	-- Clear existing player rows (not template)
	playerToggles = {}
	for _, child in ipairs(state.playerList:GetChildren()) do
		if child:IsA("Frame") and child.Name:find("Player_") and child.Name ~= "Player_Template" then
			child:Destroy()
		end
	end

	-- Hide empty message initially
	local emptyMessage = state.playerList:FindFirstChild("EmptyMessage")
	if emptyMessage then
		emptyMessage.Visible = false
	end

	-- Fetch online players
	if not GetOnlinePlayers then
		warn("[ManageMenu] GetOnlinePlayers remote not found")
		return
	end

	local now = os.time()
	local players

	if onlinePlayersCache and (now - onlinePlayersCacheTime) < PLAYER_CACHE_DURATION then
		players = onlinePlayersCache
	else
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

	-- Fetch permissions
	if GetPlotPermissions then
		permissionCache = GetPlotPermissions:InvokeServer() or {}
	end

	-- Show empty message if alone
	if #players == 0 then
		if emptyMessage then
			emptyMessage.Visible = true
		end
		return
	end

	-- Create player rows from template
	for i, playerData in ipairs(players) do
		local perms = permissionCache[tostring(playerData.userId)] or { hide = false, restrict = false, build = false }

		-- Clone template
		local row = template:Clone()
		row.Name = "Player_" .. playerData.userId
		row.LayoutOrder = i
		row.Visible = true
		row.Parent = state.playerList

		-- Update avatar
		local avatarFrame = row:FindFirstChild("Avatar")
		if avatarFrame then
			local avatarImage = avatarFrame:FindFirstChild("Image")
			if avatarImage then
				task.spawn(function()
					local success, image = pcall(function()
						return Players:GetUserThumbnailAsync(
							playerData.userId,
							Enum.ThumbnailType.HeadShot,
							Enum.ThumbnailSize.Size100x100
						)
					end)
					if success and image then
						avatarImage.Image = image
					end
				end)
			end
		end

		-- Update display name
		local displayName = row:FindFirstChild("DisplayName")
		if displayName then
			displayName.Text = playerData.displayName
		end

		-- Update username
		local username = row:FindFirstChild("Username")
		if username then
			username.Text = "@" .. playerData.username
		end

		-- Wire toggles
		local toggleContainer = row:FindFirstChild("Toggles")
		if toggleContainer then
			local toggleRefs = {}
			playerToggles[playerData.userId] = toggleRefs

			local toggleTypes = { "hide", "restrict", "build" }
			for _, permType in ipairs(toggleTypes) do
				local toggle = toggleContainer:FindFirstChild(permType .. "Toggle")
				if toggle then
					local ref = wireToggle(toggle, permType, playerData.userId, toggleRefs)
					if ref then
						toggleRefs[permType] = ref
						-- Set initial state
						ref.setState(perms[permType] or false)
					end
				end
			end
		end
	end
end

-- ============================================================================
-- HANDLE TOGGLE CHANGE
-- ============================================================================
function ManageMenu.handleToggleChange(targetUserId, permType, newState, toggleRefs)
	-- Restrict and Build are mutually exclusive
	if newState then
		if permType == "restrict" and toggleRefs.build and toggleRefs.build.getState() then
			toggleRefs.build.setState(false)
			ManageMenu.setPermission(targetUserId, "build", false)
		elseif permType == "build" and toggleRefs.restrict and toggleRefs.restrict.getState() then
			toggleRefs.restrict.setState(false)
			ManageMenu.setPermission(targetUserId, "restrict", false)
		end
	end

	ManageMenu.setPermission(targetUserId, permType, newState)
end

-- ============================================================================
-- UPDATE PLAYER TOGGLES
-- ============================================================================
function ManageMenu.updatePlayerToggles(targetUserId, permissions)
	local toggleRefs = playerToggles[targetUserId]
	if not toggleRefs then return end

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

	local key = tostring(targetUserId)
	if not permissionCache[key] then
		permissionCache[key] = { hide = false, restrict = false, build = false }
	end
	permissionCache[key][permType] = value

	task.spawn(function()
		local success, err = SetPlotPermission:InvokeServer(targetUserId, permType, value)
		if not success then
			permissionCache[key][permType] = not value
			Toast.error("Failed to update", 2)
			warn("[ManageMenu] Failed to set permission:", err)
			ManageMenu.refreshPlayerList()
		else
			local action = value and "enabled" or "disabled"
			local permName = permType:sub(1, 1):upper() .. permType:sub(2)
			Toast.success(permName .. " " .. action, 1.5)
		end
	end)
end

-- ============================================================================
-- CREATE
-- ============================================================================
function ManageMenu.create(uiState)
	UIState = uiState
	local ui = UIState.ui

	-- Wait for remotes
	Remotes = ReplicatedStorage:WaitForChild("Remotes", 10)
	if Remotes then
		GetPlotPermissions = Remotes:FindFirstChild("GetPlotPermissions")
		SetPlotPermission = Remotes:FindFirstChild("SetPlotPermission")
		GetOnlinePlayers = Remotes:FindFirstChild("GetOnlinePlayers")
		PermissionChanged = Remotes:FindFirstChild("PermissionChanged")

		if PermissionChanged then
			if eventConnections.permissionChanged then
				eventConnections.permissionChanged:Disconnect()
			end
			eventConnections.permissionChanged = PermissionChanged.OnClientEvent:Connect(function(plotOwnerId, targetUserId, permissions)
				if plotOwnerId == LocalPlayer.UserId then
					permissionCache[tostring(targetUserId)] = permissions
					if UIState.state.manageMenuOpen then
						ManageMenu.updatePlayerToggles(targetUserId, permissions)
					end
				end
			end)
		end
	end

	-- Listen for player changes
	if eventConnections.playerAdded then
		eventConnections.playerAdded:Disconnect()
	end
	eventConnections.playerAdded = Players.PlayerAdded:Connect(function()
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
		onlinePlayersCache = nil
		onlinePlayersCacheTime = 0
		if UIState.state.manageMenuOpen then
			task.wait(0.1)
			ManageMenu.refreshPlayerList()
		end
	end)

	-- Check if scene UI exists
	if not SceneUI.exists(CONFIG.SCENE_NAME) then
		warn("[ManageMenu] Scene UI '" .. CONFIG.SCENE_NAME .. "' not found in DoneScreens folder")
		warn("[ManageMenu] Falling back to programmatic mode")
		ManageMenu._createProgrammatic(uiState)
		return
	end

	-- Clone the scene UI
	state.frame = SceneUI.cloneAndHideOriginal(CONFIG.SCENE_NAME, ui.screenGui)
	if not state.frame then
		warn("[ManageMenu] Failed to clone ManageMenu")
		return
	end

	-- Create focus mode
	state.focusMode = UIFramework.createFocusMode(state.frame, ui.screenGui)

	-- Store reference
	ui.manageMenu = state.frame
	UIFramework.registerComponent("ManageMenu", state.frame)

	-- Apply framework styling
	applyFrameworkStyling()

	-- Wire up UI elements
	wireUIElements()

	-- Prepare popup animations
	UIFramework.preparePopup(state.frame)

	-- Listen for viewport changes
	UIFramework.onViewportChanged("ManageMenu", function()
		updateLayout()
	end)

	-- Register with MenuManager
	MenuManager.registerMenu({
		id = "manageMenu",
		frame = state.frame,
		layer = MenuManager.Layer.FLOATING_POPUP,
		onOpen = function()
			UIState.state.manageMenuOpen = true

			if UIFramework.SoundManager then
				UIFramework.SoundManager.playPopupOpen()
			end

			if state.focusMode then
				state.focusMode.show()
			end

			ManageMenu.refreshPlayerList()
		end,
		onClose = function()
			UIState.state.manageMenuOpen = false

			if UIFramework.SoundManager then
				UIFramework.SoundManager.playPopupClose()
			end

			if state.focusMode then
				state.focusMode.hide()
			end
		end,
	})

	local api = MenuManager.createAPI("manageMenu")
	ManageMenu.open = api.open
	ManageMenu.close = api.close
	ManageMenu.toggle = api.toggle
	ManageMenu.isOpen = api.isOpen

	print("[ManageMenu] Initialized with scene UI and framework integration")
end

-- ============================================================================
-- PROGRAMMATIC FALLBACK
-- ============================================================================
function ManageMenu._createProgrammatic(uiState)
	local Colors = uiState.Colors
	local ui = uiState.ui

	local position, size = Grid.gridTopCentered(CONFIG.GRID.colSpan, CONFIG.GRID.rowSpan, CONFIG.GRID.topOffset)

	-- Create main menu frame with styled background
	local menu = Instance.new("Frame")
	menu.Name = "ManageMenu"
	menu.Size = size
	menu.Position = position
	menu.AnchorPoint = Vector2.new(0.5, 0)
	menu.BackgroundColor3 = Styling.Colors.ContainerBg
	menu.BackgroundTransparency = 0.15
	menu.Visible = false
	menu.Parent = ui.screenGui

	Styling.addStroke(menu, Styling.Colors.StrokeBlack, 4)

	ui.manageMenu = menu
	state.frame = menu
	UIFramework.registerComponent("ManageMenu", menu)

	state.focusMode = UIFramework.createFocusMode(menu, ui.screenGui)

	-- Header with gradient (using Styling)
	local headerParts = Styling.createHeader(menu, "Manage Players", {
		height = 0.12,
		gradient = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(120, 100, 200)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(80, 60, 140)),
		}),
		onClose = function() ManageMenu.close() end,
	})

	-- Label row with styled text
	local labelsRow = Instance.new("Frame")
	labelsRow.Name = "LabelsRow"
	labelsRow.Size = UDim2.new(1, -24, 0, 24)
	labelsRow.Position = UDim2.new(0, 12, 0.12, 8)
	labelsRow.BackgroundTransparency = 1
	labelsRow.Parent = menu

	local toggleLabels = { "Hide", "Restrict", "Build" }
	local toggleStrokeColors = {
		Color3.fromRGB(239, 68, 68),  -- Red
		Color3.fromRGB(251, 191, 36), -- Yellow
		Color3.fromRGB(34, 197, 94),  -- Green
	}
	for i, labelText in ipairs(toggleLabels) do
		local label = Styling.createStyledText({
			name = labelText .. "Label",
			text = labelText,
			size = UDim2.new(0, 50, 1, 0),
			position = UDim2.new(1, -170 + (i - 1) * 55, 0, 0),
			color = Styling.Colors.TextWhite,
			strokeColor = toggleStrokeColors[i],
			strokeThickness = 2,
			font = Enum.Font.GothamBold,
			xAlign = Enum.TextXAlignment.Center,
			minTextSize = 9,
			maxTextSize = 12,
			parent = labelsRow,
		})
	end

	-- Player list using Styling
	local scrollData = Styling.createScrollContainer({
		name = "PlayerList",
		size = UDim2.new(1, -24, 0.75, 0),
		position = UDim2.new(0, 12, 0.12, 36),
		transparency = 0.6,
		cornerRadius = 8,
		padding = 6,
		innerPadding = 8,
		parent = menu,
	})
	state.playerList = scrollData.frame

	UIFramework.onViewportChanged("ManageMenu", function()
		local newPos, newSize = Grid.gridTopCentered(CONFIG.GRID.colSpan, CONFIG.GRID.rowSpan, CONFIG.GRID.topOffset)
		menu.Position = newPos
		menu.Size = newSize
	end)

	UIFramework.preparePopup(menu)

	MenuManager.registerMenu({
		id = "manageMenu",
		frame = menu,
		layer = MenuManager.Layer.FLOATING_POPUP,
		onOpen = function()
			UIState.state.manageMenuOpen = true
			if state.focusMode then
				state.focusMode.show()
			end
			ManageMenu.refreshPlayerList()
		end,
		onClose = function()
			UIState.state.manageMenuOpen = false
			if state.focusMode then
				state.focusMode.hide()
			end
		end,
	})

	local api = MenuManager.createAPI("manageMenu")
	ManageMenu.open = api.open
	ManageMenu.close = api.close
	ManageMenu.toggle = api.toggle
	ManageMenu.isOpen = api.isOpen
end

-- ============================================================================
-- CLEANUP
-- ============================================================================
function ManageMenu.cleanup()
	for name, conn in pairs(connections) do
		if conn and typeof(conn) == "RBXScriptConnection" then
			conn:Disconnect()
		end
	end
	connections = {}

	for name, conn in pairs(eventConnections) do
		if conn and typeof(conn) == "RBXScriptConnection" then
			conn:Disconnect()
		end
	end
	eventConnections = {}

	UIFramework.offViewportChanged("ManageMenu")

	if state.focusMode then
		state.focusMode.destroy()
		state.focusMode = nil
	end
end

return ManageMenu
