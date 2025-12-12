--[[
	BaseMenu - Shared infrastructure for RightSideUI menus

	Extracts common boilerplate (~200 lines per menu) into a reusable module:
	- SceneUI cloning
	- FocusMode creation
	- Grid positioning
	- MenuManager registration
	- Viewport responsive updates
	- Sound effects
	- Close button wiring

	Usage:
	local BaseMenu = require(script.Parent.Parent.Core.BaseMenu)

	local menu = BaseMenu.create({
		id = "myMenu",
		sceneName = "MyMenu",
		uiState = UIState,
		grid = { colSpan = 10, rowSpan = 28, topOffset = 8 },
		onOpen = function() MyMenu.refresh() end,
		onClose = function() MyMenu.cleanup() end,
		wireUI = function(frame) wireMyButtons(frame) end,
	})

	-- Returns: { frame, focusMode, open, close, toggle, isOpen }
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UIFramework = require(ReplicatedStorage.UIFramework.UIFramework)
local SceneUI = UIFramework.SceneUI
local MenuManager = UIFramework.MenuManager
local Grid = UIFramework.Grid

local BaseMenu = {}

-- ============================================================================
-- MAIN CREATE FUNCTION
-- ============================================================================
--[[
	Creates a fully-wired menu with all standard infrastructure.

	config = {
		id = string,                    -- Menu ID for MenuManager (e.g., "storeMenu")
		sceneName = string,             -- Name in DoneScreens folder
		uiState = table,                -- UIState reference with .ui, .state, .Colors
		layer = number?,                -- MenuManager.Layer (default: FLOATING_POPUP)
		grid = {
			colSpan = number,           -- Width in grid columns (24 total)
			rowSpan = number,           -- Height in grid rows (48 total)
			topOffset = number,         -- Offset from top in rows
		},
		onOpen = function()?,           -- Custom open logic (after sounds/focus)
		onClose = function()?,          -- Custom close logic (after sounds/focus)
		wireUI = function(frame)?,      -- Wire up custom elements
		noFocusMode = boolean?,         -- Skip focus mode creation
		noCloseButton = boolean?,       -- Skip auto-wiring Header.CloseButton
	}

	Returns: {
		frame = Frame,                  -- The cloned UI frame
		focusMode = table?,             -- FocusMode instance (if created)
		open = function(),              -- Open menu
		close = function(),             -- Close menu
		toggle = function(),            -- Toggle menu
		isOpen = function() -> boolean, -- Check if open
		cleanup = function(),           -- Cleanup connections
	}
]]
function BaseMenu.create(config)
	-- Validate required config
	assert(config.id, "[BaseMenu] Missing config.id")
	assert(config.sceneName, "[BaseMenu] Missing config.sceneName")
	assert(config.uiState, "[BaseMenu] Missing config.uiState")
	assert(config.grid, "[BaseMenu] Missing config.grid")

	local UIState = config.uiState
	local ui = UIState.ui

	-- Check if scene UI exists
	if not SceneUI.exists(config.sceneName) then
		warn("[" .. config.id .. "] Scene UI '" .. config.sceneName .. "' not found in DoneScreens folder")
		return nil
	end

	-- 1. Clone the scene UI
	local frame = SceneUI.cloneAndHideOriginal(config.sceneName, ui.screenGui)
	if not frame then
		warn("[" .. config.id .. "] Failed to clone " .. config.sceneName)
		return nil
	end

	-- 2. Create FocusMode (background overlay + zoom animation)
	local focusMode = nil
	if not config.noFocusMode then
		focusMode = UIFramework.createFocusMode(frame, ui.screenGui)
	end

	-- 3. Apply grid positioning
	BaseMenu.applyGridPosition(frame, config.grid)

	-- 4. Store reference in ui table
	ui[config.id] = frame
	UIFramework.registerComponent(config.id, frame)

	-- 5. Prepare popup animations
	UIFramework.preparePopup(frame)

	-- 6. Track connections for cleanup
	local connections = {}

	-- 7. Wire close button (if not disabled)
	if not config.noCloseButton then
		local closeBtn = SceneUI.findByPath(frame, "Header.CloseButton")
		if closeBtn then
			connections.closeClick = closeBtn.MouseButton1Click:Connect(function()
				if UIFramework.SoundManager then
					UIFramework.SoundManager.playButtonClick()
				end
				MenuManager.closeMenu(config.id)
			end)

			-- Hover effects for close button
			connections.closeEnter = closeBtn.MouseEnter:Connect(function()
				UIFramework.smoothTween(closeBtn, { ImageTransparency = 0.3 }, 0.15):Play()
			end)
			connections.closeLeave = closeBtn.MouseLeave:Connect(function()
				UIFramework.smoothTween(closeBtn, { ImageTransparency = 0 }, 0.15):Play()
			end)
		end
	end

	-- 8. Wire custom UI elements
	if config.wireUI then
		config.wireUI(frame, connections)
	end

	-- 9. State key for tracking open/close
	local stateKey = config.id .. "Open"

	-- 10. Register with MenuManager
	MenuManager.registerMenu({
		id = config.id,
		frame = frame,
		layer = config.layer or MenuManager.Layer.FLOATING_POPUP,
		onOpen = function()
			UIState.state[stateKey] = true

			-- Play popup open sound
			if UIFramework.SoundManager then
				UIFramework.SoundManager.playPopupOpen()
			end

			-- Show focus mode (background overlay + zoom in)
			if focusMode then
				focusMode.show()
			end

			-- Custom open logic
			if config.onOpen then
				config.onOpen()
			end
		end,
		onClose = function()
			UIState.state[stateKey] = false

			-- Play popup close sound
			if UIFramework.SoundManager then
				UIFramework.SoundManager.playPopupClose()
			end

			-- Hide focus mode (background overlay + zoom out)
			if focusMode then
				focusMode.hide()
			end

			-- Custom close logic
			if config.onClose then
				config.onClose()
			end
		end,
	})

	-- 11. Create MenuManager API
	local api = MenuManager.createAPI(config.id)

	-- 12. Viewport responsive listener
	UIFramework.onViewportChanged(config.id, function()
		BaseMenu.applyGridPosition(frame, config.grid)
	end)

	-- 13. Cleanup function
	local function cleanup()
		-- Disconnect all connections
		for name, conn in pairs(connections) do
			if conn and typeof(conn) == "RBXScriptConnection" then
				conn:Disconnect()
			end
		end

		-- Unregister viewport callback
		UIFramework.offViewportChanged(config.id)

		-- Destroy focus mode
		if focusMode then
			focusMode.destroy()
		end
	end

	-- Return menu handle
	return {
		frame = frame,
		focusMode = focusMode,
		open = api.open,
		close = api.close,
		toggle = api.toggle,
		isOpen = api.isOpen,
		cleanup = cleanup,
		-- Expose connections for custom additions
		connections = connections,
	}
end

-- ============================================================================
-- HELPER: Apply Grid Position
-- ============================================================================
function BaseMenu.applyGridPosition(frame, grid)
	local position, size = Grid.gridTopCentered(grid.colSpan, grid.rowSpan, grid.topOffset)
	frame.Position = position
	frame.Size = size
	frame.AnchorPoint = Vector2.new(0.5, 0)
end

-- ============================================================================
-- HELPER: Wire Close Button (standalone, for custom headers)
-- ============================================================================
function BaseMenu.wireCloseButton(frame, closeCallback, connections)
	connections = connections or {}

	local closeBtn = SceneUI.findByPath(frame, "Header.CloseButton")
	if closeBtn then
		connections.closeClick = closeBtn.MouseButton1Click:Connect(function()
			if UIFramework.SoundManager then
				UIFramework.SoundManager.playButtonClick()
			end
			if closeCallback then
				closeCallback()
			end
		end)

		-- Hover effects
		connections.closeEnter = closeBtn.MouseEnter:Connect(function()
			UIFramework.smoothTween(closeBtn, { ImageTransparency = 0.3 }, 0.15):Play()
		end)
		connections.closeLeave = closeBtn.MouseLeave:Connect(function()
			UIFramework.smoothTween(closeBtn, { ImageTransparency = 0 }, 0.15):Play()
		end)
	end

	return closeBtn, connections
end

-- ============================================================================
-- HELPER: Add Standard Button Hover Effect
-- ============================================================================
function BaseMenu.addButtonHover(button, connections, options)
	if not button then return end

	options = options or {}
	local normalColor = options.normalColor or button.BackgroundColor3
	local hoverColor = options.hoverColor or Color3.fromRGB(100, 180, 255)
	local name = options.name or button.Name

	connections = connections or {}

	connections[name .. "_enter"] = button.MouseEnter:Connect(function()
		UIFramework.smoothTween(button, { BackgroundColor3 = hoverColor }, 0.15):Play()
	end)

	connections[name .. "_leave"] = button.MouseLeave:Connect(function()
		UIFramework.smoothTween(button, { BackgroundColor3 = normalColor }, 0.15):Play()
	end)

	return connections
end

-- ============================================================================
-- HELPER: Create Placeholder Menu (for missing scenes)
-- ============================================================================
function BaseMenu.createPlaceholder(config)
	local UIState = config.uiState
	local ui = UIState.ui
	local Colors = UIState.Colors

	-- Use grid system for positioning
	local position, size = Grid.gridTopCentered(config.grid.colSpan, config.grid.rowSpan, config.grid.topOffset)

	local menu = Instance.new("Frame")
	menu.Name = config.id
	menu.Size = size
	menu.Position = position
	menu.AnchorPoint = Vector2.new(0.5, 0)
	menu.BackgroundColor3 = Colors.Background
	menu.BackgroundTransparency = 0.05
	menu.Visible = false
	menu.Parent = ui.screenGui

	UIFramework.addCorner(menu, 12)
	UIFramework.addStroke(menu, Colors.SlotBorder, 2)

	ui[config.id] = menu
	UIFramework.registerComponent(config.id, menu)

	-- Create focus mode
	local focusMode = nil
	if not config.noFocusMode then
		focusMode = UIFramework.createFocusMode(menu, ui.screenGui)
	end

	-- Header
	UIFramework.createPopupHeader({
		title = config.placeholderTitle or config.sceneName,
		icon = config.placeholderIcon or "?",
		headerColor = config.placeholderColor or Color3.fromRGB(100, 100, 140),
		onClose = function() MenuManager.closeMenu(config.id) end,
		parent = menu,
	})

	-- Message
	local msg = Instance.new("TextLabel")
	msg.Size = UDim2.new(1, -40, 0, 80)
	msg.Position = UDim2.new(0.5, 0, 0.5, 10)
	msg.AnchorPoint = Vector2.new(0.5, 0.5)
	msg.BackgroundTransparency = 1
	msg.Text = config.sceneName .. " UI not found!\n\nPlace your UI in:\nStarterGui/DoneScreens/" .. config.sceneName
	msg.TextColor3 = Colors.TextMuted
	msg.TextScaled = true
	msg.Font = Enum.Font.GothamMedium
	msg.TextWrapped = true
	msg.Parent = menu

	-- Viewport responsive update
	UIFramework.onViewportChanged(config.id, function()
		local newPos, newSize = Grid.gridTopCentered(config.grid.colSpan, config.grid.rowSpan, config.grid.topOffset)
		menu.Position = newPos
		menu.Size = newSize
	end)

	UIFramework.preparePopup(menu)

	-- State key
	local stateKey = config.id .. "Open"

	MenuManager.registerMenu({
		id = config.id,
		frame = menu,
		layer = config.layer or MenuManager.Layer.FLOATING_POPUP,
		onOpen = function()
			UIState.state[stateKey] = true
			if focusMode then focusMode.show() end
			if config.onOpen then config.onOpen() end
		end,
		onClose = function()
			UIState.state[stateKey] = false
			if focusMode then focusMode.hide() end
			if config.onClose then config.onClose() end
		end,
	})

	local api = MenuManager.createAPI(config.id)

	return {
		frame = menu,
		focusMode = focusMode,
		open = api.open,
		close = api.close,
		toggle = api.toggle,
		isOpen = api.isOpen,
		cleanup = function()
			UIFramework.offViewportChanged(config.id)
			if focusMode then focusMode.destroy() end
		end,
	}
end

return BaseMenu
