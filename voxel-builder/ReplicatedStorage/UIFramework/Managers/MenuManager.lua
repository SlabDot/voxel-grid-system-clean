--[[
	MenuManager - Centralized menu state and coordination

	Features:
	- Only ONE menu open at a time (opening new menu closes current)
	- Layer system (ALWAYS_VISIBLE, SIDE_MENU, FLOATING_POPUP, MODAL_POPUP)
	- Simple menu registration with auto-animations
	- onClose callback for cleanup before menu closes
	- Toggle, query, and close operations
	- createAPI() generates open/close/toggle methods for modules
	- Submenu support via menuStack
	- Sound integration (optional)
	- Dim overlay for modal popups

	Usage:
		-- Register with auto-animations
		MenuManager.registerMenu({
			id = "buildMenu",
			frame = ui.buildMenu,
			layer = MenuManager.Layer.SIDE_MENU,
			position = "left",
			playSound = true,
			onOpen = function() ... end,
			onClose = function() ... end,  -- Called for cleanup before close
		})

		-- Get API methods for your module
		local api = MenuManager.createAPI("buildMenu")
		-- Now use: api.open(), api.close(), api.toggle(), api.isOpen()

	Note: When opening a new menu, all other menus (except ALWAYS_VISIBLE)
	are closed immediately. Submenus are also cleared.
]]

local MenuManager = {}

-- Will be set after UIFramework loads (to avoid circular dependency)
MenuManager._animations = nil
MenuManager._soundManager = nil

-- ============================================================================
-- LAYER CONSTANTS
-- ============================================================================
MenuManager.Layer = {
	ALWAYS_VISIBLE = 0,   -- Toolbar, CurrencyDisplay (never closes)
	SIDE_MENU = 1,        -- BuildMenu (left), RightMenuBar (right)
	FLOATING_POPUP = 2,   -- SaveMenu, ManageMenu (center, non-blocking)
	MODAL_POPUP = 3,      -- ConfigPopup, ConfirmDialog (blocking, dims lower)
}

-- ============================================================================
-- STATE
-- ============================================================================

-- Registry of all menus
-- Format: { menuId = { frame, layer, position, onOpen, onClose, parent, playSound } }
MenuManager.menus = {}

-- Currently open menu per layer
MenuManager.currentByLayer = {
	[MenuManager.Layer.SIDE_MENU] = nil,
	[MenuManager.Layer.FLOATING_POPUP] = nil,
	[MenuManager.Layer.MODAL_POPUP] = nil,
}

-- Legacy: single currentMenu for backwards compatibility
MenuManager.currentMenu = nil

-- Submenu support (stack of open menus for nested navigation)
MenuManager.menuStack = {}

-- Dim overlay reference (for modal popups)
MenuManager.dimOverlay = nil

-- ============================================================================
-- INTERNAL REGISTRATION
-- ============================================================================

-- Internal: Register a menu with the manager
local function registerInternal(menuId, options)
	if not menuId then
		warn("[MenuManager] Cannot register menu without menuId")
		return
	end

	options = options or {}

	MenuManager.menus[menuId] = {
		frame = options.frame,
		layer = options.layer or MenuManager.Layer.SIDE_MENU,
		position = options.position or "center",
		onOpen = options.onOpen,
		onClose = options.onClose,
		parent = options.parent,  -- For submenu support
		playSound = options.playSound ~= false,
		keybind = options.keybind,
		noAnimation = options.noAnimation,  -- Skip animations if true
	}
end

-- Unregister a menu from the manager
-- @param menuId: Menu identifier to remove
function MenuManager.unregister(menuId)
	local menu = MenuManager.menus[menuId]
	if not menu then return end

	-- Close menu if it's currently open
	local layer = menu.layer or MenuManager.Layer.SIDE_MENU
	if MenuManager.currentByLayer[layer] == menuId then
		MenuManager.close(menuId)
	end

	MenuManager.menus[menuId] = nil
end

-- ============================================================================
-- SIMPLE REGISTRATION (with auto-animations)
-- ============================================================================

-- Register a menu with simplified config and automatic popup animations
-- @param config: Configuration table
--   - id: Menu identifier (required)
--   - frame: The UI frame (required)
--   - layer: Menu layer (default SIDE_MENU)
--   - position: "left", "right", or "center" (default "center")
--   - playSound: Play open/close sounds (default true)
--   - keybind: Optional keyboard shortcut (e.g., Enum.KeyCode.B)
--   - onOpen: Custom function called after animation starts (optional, receives varargs)
--   - onClose: Custom function called before animation (optional)
--   - noAnimation: Skip popup animations if true (optional)
function MenuManager.registerMenu(config)
	if not config.id then
		warn("[MenuManager] registerMenu requires 'id' in config")
		return
	end
	if not config.frame then
		warn("[MenuManager] registerMenu requires 'frame' in config")
		return
	end

	local menuId = config.id
	local frame = config.frame
	local layer = config.layer or MenuManager.Layer.SIDE_MENU
	local playSound = config.playSound ~= false

	registerInternal(menuId, {
		frame = frame,
		layer = layer,
		position = config.position,
		playSound = playSound,
		keybind = config.keybind,
		parent = config.parent,
		noAnimation = config.noAnimation,
		onOpen = function(...)
			-- Play sound
			if playSound and MenuManager._soundManager then
				MenuManager._soundManager.playMenuOpen()
			end
			-- Custom callback
			if config.onOpen then
				config.onOpen(...)
			end
			-- Auto popup animation (also makes frame visible)
			if not config.noAnimation and MenuManager._animations then
				MenuManager._animations.playPopupOpen(frame)
			else
				frame.Visible = true
			end
		end,
		onClose = function(immediate)
			-- Custom callback first (for cleanup)
			if config.onClose then
				config.onClose(immediate)
			end
			-- Play sound
			if playSound and MenuManager._soundManager then
				MenuManager._soundManager.playMenuClose()
			end
			-- Auto popup animation (or immediate hide)
			if immediate then
				-- Skip animation, hide immediately
				frame.Visible = false
			elseif not config.noAnimation and MenuManager._animations then
				MenuManager._animations.playPopupClose(frame)
			else
				frame.Visible = false
			end
		end,
	})
end

-- ============================================================================
-- CREATE API (generates open/close/toggle methods)
-- ============================================================================

-- Create API methods for a menu module
-- @param menuId: Menu identifier
-- @return table: { open, close, toggle, isOpen }
function MenuManager.createAPI(menuId)
	return {
		open = function(...)
			MenuManager.open(menuId, ...)
		end,
		close = function()
			MenuManager.close(menuId)
		end,
		toggle = function(...)
			MenuManager.toggle(menuId, ...)
		end,
		isOpen = function()
			return MenuManager.isOpen(menuId)
		end,
	}
end

-- ============================================================================
-- OPEN / CLOSE
-- ============================================================================

-- Open a menu (closes ALL other menus first, except ALWAYS_VISIBLE)
-- @param menuId: Menu identifier to open
-- @param ...: Additional arguments passed to onOpen callback
function MenuManager.open(menuId, ...)
	local menu = MenuManager.menus[menuId]
	if not menu then
		warn("[MenuManager] Cannot open unregistered menu: " .. tostring(menuId))
		return
	end

	local layer = menu.layer or MenuManager.Layer.SIDE_MENU

	-- Don't reopen if already open
	if MenuManager.currentByLayer[layer] == menuId then
		return
	end

	-- Close ALL open menus (except ALWAYS_VISIBLE) before opening new one
	-- This ensures only one menu is ever open at a time
	-- Use immediate=true to skip close animations (new menu will open right away)
	for layerKey, openMenuId in pairs(MenuManager.currentByLayer) do
		if openMenuId and layerKey ~= MenuManager.Layer.ALWAYS_VISIBLE then
			MenuManager.close(openMenuId, true)  -- immediate close
		end
	end

	-- Clear any open submenus
	MenuManager.menuStack = {}

	-- Set as current menu in layer
	MenuManager.currentByLayer[layer] = menuId

	-- Update legacy currentMenu for backwards compatibility
	MenuManager.currentMenu = menuId

	-- If this is a modal popup, show dim overlay
	if layer == MenuManager.Layer.MODAL_POPUP then
		MenuManager.showDimOverlay()
	end

	-- Call open callback
	if menu.onOpen then
		menu.onOpen(...)
	end
end

-- Close a specific menu
-- @param menuId: Menu identifier to close (optional, closes current if nil)
-- @param immediate: If true, hide frame immediately without animation
function MenuManager.close(menuId, immediate)
	-- If no menuId provided, try to close current menu
	if not menuId then
		menuId = MenuManager.currentMenu
	end

	if not menuId then
		return  -- Nothing to close
	end

	local menu = MenuManager.menus[menuId]
	if not menu then return end

	local layer = menu.layer or MenuManager.Layer.SIDE_MENU

	-- Only close if this menu is actually open in its layer
	if MenuManager.currentByLayer[layer] ~= menuId then
		return
	end

	-- Clear current menu in layer first (prevents callback loops)
	MenuManager.currentByLayer[layer] = nil

	-- Update legacy currentMenu
	if MenuManager.currentMenu == menuId then
		MenuManager.currentMenu = nil
	end

	-- If this was a modal popup, hide dim overlay
	if layer == MenuManager.Layer.MODAL_POPUP then
		MenuManager.hideDimOverlay()
	end

	-- Call close callback (for cleanup + animation/hide)
	-- Pass immediate flag so callback knows to skip animation
	if menu.onClose then
		menu.onClose(immediate)
	end
end

-- Close all open menus
-- @param immediate: If true, skip close animations
function MenuManager.closeAll(immediate)
	for layer, menuId in pairs(MenuManager.currentByLayer) do
		if menuId and layer ~= MenuManager.Layer.ALWAYS_VISIBLE then
			MenuManager.close(menuId, immediate)
		end
	end

	-- Clear legacy state
	MenuManager.currentMenu = nil

	-- Clear menu stack for submenu support
	MenuManager.menuStack = {}

	-- Hide dim overlay
	MenuManager.hideDimOverlay()
end

-- Close all menus in a specific layer
-- @param layer: Layer to close menus in
function MenuManager.closeLayer(layer)
	local menuId = MenuManager.currentByLayer[layer]
	if menuId then
		MenuManager.close(menuId)
	end
end

-- Toggle a menu open/closed
-- @param menuId: Menu identifier to toggle
-- @param ...: Additional arguments passed to onOpen callback (if opening)
function MenuManager.toggle(menuId, ...)
	if MenuManager.isOpen(menuId) then
		MenuManager.close(menuId)
	else
		MenuManager.open(menuId, ...)
	end
end

-- ============================================================================
-- SUBMENU SUPPORT
-- ============================================================================

-- Open a submenu (pushes parent to stack)
-- @param parentId: Parent menu identifier
-- @param childId: Child menu identifier to open
-- @param ...: Arguments for child menu
function MenuManager.openSubmenu(parentId, childId, ...)
	local parent = MenuManager.menus[parentId]
	local child = MenuManager.menus[childId]

	if not parent or not child then
		warn("[MenuManager] Cannot open submenu: parent or child not registered")
		return
	end

	-- Push parent to stack
	table.insert(MenuManager.menuStack, parentId)

	-- Close parent (without full close animation for smoothness)
	if parent.frame then
		parent.frame.Visible = false
	end

	-- Open child
	MenuManager.open(childId, ...)
end

-- Close submenu and return to parent
function MenuManager.closeSubmenu()
	if #MenuManager.menuStack == 0 then
		return
	end

	-- Get parent from stack
	local parentId = table.remove(MenuManager.menuStack)
	local parent = MenuManager.menus[parentId]

	-- Close current submenu
	if MenuManager.currentMenu then
		MenuManager.close(MenuManager.currentMenu)
	end

	-- Reopen parent
	if parent then
		MenuManager.open(parentId)
	end
end

-- ============================================================================
-- DIM OVERLAY (for modal popups)
-- ============================================================================

-- Show dim overlay behind modal popups
function MenuManager.showDimOverlay()
	-- Implementation depends on where the overlay frame is
	-- This will be set up by the UI system
	if MenuManager.dimOverlay then
		MenuManager.dimOverlay.Visible = true
		if MenuManager._animations then
			MenuManager._animations.smoothTween(MenuManager.dimOverlay, {
				BackgroundTransparency = 0.5
			}):Play()
		else
			MenuManager.dimOverlay.BackgroundTransparency = 0.5
		end
	end
end

-- Hide dim overlay
function MenuManager.hideDimOverlay()
	if MenuManager.dimOverlay then
		if MenuManager._animations then
			local tween = MenuManager._animations.smoothTween(MenuManager.dimOverlay, {
				BackgroundTransparency = 1
			})
			tween:Play()
			tween.Completed:Once(function()
				if MenuManager.dimOverlay then
					MenuManager.dimOverlay.Visible = false
				end
			end)
		else
			MenuManager.dimOverlay.BackgroundTransparency = 1
			MenuManager.dimOverlay.Visible = false
		end
	end
end

-- Set the dim overlay frame
-- @param frame: Frame to use as dim overlay
function MenuManager.setDimOverlay(frame)
	MenuManager.dimOverlay = frame
end

-- ============================================================================
-- QUERIES
-- ============================================================================

-- Check if a specific menu is open
-- @param menuId: Menu identifier to check
-- @return boolean: True if the menu is open
function MenuManager.isOpen(menuId)
	local menu = MenuManager.menus[menuId]
	if not menu then return false end

	local layer = menu.layer or MenuManager.Layer.SIDE_MENU
	return MenuManager.currentByLayer[layer] == menuId
end

-- Get the currently open menu ID (legacy support)
-- @return string|nil: Currently open menu ID, or nil if none open
function MenuManager.getCurrentMenu()
	return MenuManager.currentMenu
end

-- Get the currently open menu in a specific layer
-- @param layer: Layer to check
-- @return string|nil: Menu ID or nil
function MenuManager.getCurrentInLayer(layer)
	return MenuManager.currentByLayer[layer]
end

-- Check if any menu is open
-- @return boolean: True if any menu is open
function MenuManager.isAnyOpen()
	for _, menuId in pairs(MenuManager.currentByLayer) do
		if menuId then
			return true
		end
	end
	return false
end

-- Get a registered menu's data
-- @param menuId: Menu identifier
-- @return table|nil: Menu data or nil if not registered
function MenuManager.getMenu(menuId)
	return MenuManager.menus[menuId]
end

-- Get all registered menu IDs
-- @return table: Array of menu IDs
function MenuManager.getRegisteredMenus()
	local ids = {}
	for menuId, _ in pairs(MenuManager.menus) do
		table.insert(ids, menuId)
	end
	return ids
end

return MenuManager
