--[[
	MenuRegistry - Plugin-like menu registration system

	Allows menus to be registered and created dynamically.
	Makes it easy to add new menus without modifying core code.

	Usage:
		local MenuRegistry = require(ReplicatedStorage.UIFramework.Managers.MenuRegistry)

		-- Register a menu definition
		MenuRegistry.register({
			id = "buildMenu",
			name = "Build",
			layer = MenuManager.Layer.SIDE_MENU,
			position = "left",
			size = UDim2.new(0, 500, 0, 400),
			keybind = Enum.KeyCode.B,
			contentModule = require(path.to.BuildMenuContent),
		})

		-- Initialize all registered menus
		MenuRegistry.initializeAll(screenGui)
]]

local MenuRegistry = {}

-- Will be set by UIFramework
MenuRegistry._menuManager = nil
MenuRegistry._theme = nil
MenuRegistry._animations = nil

-- ============================================================================
-- STATE
-- ============================================================================

local menuDefinitions = {}
local initializedMenus = {}

-- ============================================================================
-- MENU REGISTRATION
-- ============================================================================

-- Register a menu definition
-- @param definition: Menu configuration
--   - id: Unique menu identifier (required)
--   - name: Display name for the menu
--   - layer: Menu layer (from MenuManager.Layer)
--   - position: "left", "right", or "center"
--   - size: UDim2 size
--   - keybind: Optional keyboard shortcut (Enum.KeyCode)
--   - icon: Optional icon asset ID
--   - contentModule: Module that creates menu content (must have create(container, menu) function)
--   - showHeader: Show menu header (default true)
--   - showCloseButton: Show close button (default true)
--   - closeOnSelect: Close menu when item is selected (default false)
--   - playSound: Play open/close sounds (default true)
function MenuRegistry.register(definition)
	if not definition.id then
		warn("[MenuRegistry] Menu registration requires 'id'")
		return
	end

	if menuDefinitions[definition.id] then
		warn("[MenuRegistry] Menu already registered: " .. definition.id)
		return
	end

	menuDefinitions[definition.id] = definition
end

-- Unregister a menu
-- @param id: Menu identifier
function MenuRegistry.unregister(id)
	menuDefinitions[id] = nil

	-- Also remove from initialized menus
	if initializedMenus[id] then
		local menu = initializedMenus[id]
		if menu.frame then
			menu.frame:Destroy()
		end
		initializedMenus[id] = nil
	end

	-- Unregister from MenuManager
	if MenuRegistry._menuManager then
		MenuRegistry._menuManager.unregister(id)
	end
end

-- ============================================================================
-- MENU CREATION
-- ============================================================================

-- Create a menu from a definition
-- @param definition: Menu definition
-- @param screenGui: Parent ScreenGui
-- @return menu: Created menu data
function MenuRegistry.createMenu(definition, screenGui)
	local MenuManager = MenuRegistry._menuManager
	local Theme = MenuRegistry._theme

	if not MenuManager then
		warn("[MenuRegistry] MenuManager not set")
		return nil
	end

	-- Create menu frame
	local frame = Instance.new("Frame")
	frame.Name = definition.id .. "Menu"
	frame.Size = definition.size or UDim2.new(0, 400, 0, 500)
	frame.BackgroundColor3 = Theme and Theme.Colors.Background or Color3.fromRGB(20, 20, 25)
	frame.BackgroundTransparency = 0.02
	frame.BorderSizePixel = 0
	frame.Visible = false
	frame.Parent = screenGui

	-- Position based on definition
	local position = definition.position or "center"
	if position == "left" then
		frame.Position = UDim2.new(0, 10, 0.5, 0)
		frame.AnchorPoint = Vector2.new(0, 0.5)
	elseif position == "right" then
		frame.Position = UDim2.new(1, -10, 0.5, 0)
		frame.AnchorPoint = Vector2.new(1, 0.5)
	else  -- center
		frame.Position = UDim2.new(0.5, 0, 0.5, 0)
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
	end

	-- Add corner
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = frame

	-- Add stroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = Theme and Theme.Colors.SlotBorder or Color3.fromRGB(60, 60, 75)
	stroke.Thickness = 2
	stroke.Parent = frame

	-- Create content container
	local contentContainer = Instance.new("Frame")
	contentContainer.Name = "Content"
	contentContainer.Size = UDim2.new(1, -20, 1, -20)
	contentContainer.Position = UDim2.new(0, 10, 0, 10)
	contentContainer.BackgroundTransparency = 1
	contentContainer.Parent = frame

	-- Add header if enabled
	if definition.showHeader ~= false then
		local header = Instance.new("Frame")
		header.Name = "Header"
		header.Size = UDim2.new(1, 0, 0, 40)
		header.BackgroundColor3 = Theme and Theme.Colors.Panel or Color3.fromRGB(35, 35, 45)
		header.BorderSizePixel = 0
		header.Parent = contentContainer

		local headerCorner = Instance.new("UICorner")
		headerCorner.CornerRadius = UDim.new(0, 8)
		headerCorner.Parent = header

		-- Title
		local title = Instance.new("TextLabel")
		title.Name = "Title"
		title.Size = UDim2.new(1, -50, 1, 0)
		title.Position = UDim2.new(0, 10, 0, 0)
		title.BackgroundTransparency = 1
		title.Text = definition.name or definition.id
		title.TextColor3 = Theme and Theme.Colors.TextPrimary or Color3.new(1, 1, 1)
		title.TextSize = 16
		title.Font = Enum.Font.GothamBold
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.Parent = header

		-- Close button if enabled
		if definition.showCloseButton ~= false then
			local closeBtn = Instance.new("TextButton")
			closeBtn.Name = "CloseButton"
			closeBtn.Size = UDim2.new(0, 30, 0, 30)
			closeBtn.Position = UDim2.new(1, -35, 0.5, 0)
			closeBtn.AnchorPoint = Vector2.new(0, 0.5)
			closeBtn.BackgroundColor3 = Theme and Theme.Colors.Danger or Color3.fromRGB(239, 68, 68)
			closeBtn.BackgroundTransparency = 0.8
			closeBtn.Text = "X"
			closeBtn.TextColor3 = Color3.new(1, 1, 1)
			closeBtn.TextSize = 14
			closeBtn.Font = Enum.Font.GothamBold
			closeBtn.AutoButtonColor = false
			closeBtn.Parent = header

			local closeBtnCorner = Instance.new("UICorner")
			closeBtnCorner.CornerRadius = UDim.new(0, 6)
			closeBtnCorner.Parent = closeBtn

			closeBtn.MouseButton1Click:Connect(function()
				MenuManager.close(definition.id)
			end)
		end

		-- Adjust content container to account for header
		contentContainer.Size = UDim2.new(1, -20, 1, -70)
		contentContainer.Position = UDim2.new(0, 10, 0, 50)
	end

	-- Prepare popup animation
	if MenuRegistry._animations then
		MenuRegistry._animations.preparePopup(frame)
	end

	-- Create menu data object
	local menu = {
		id = definition.id,
		frame = frame,
		contentContainer = contentContainer,
		definition = definition,
	}

	-- Let content module populate the menu
	if definition.contentModule and definition.contentModule.create then
		definition.contentModule.create(contentContainer, menu)
	end

	-- Register with MenuManager
	MenuManager.registerMenu({
		id = definition.id,
		frame = frame,
		layer = definition.layer,
		position = definition.position,
		playSound = definition.playSound,
		keybind = definition.keybind,
	})

	-- Store in initialized menus
	initializedMenus[definition.id] = menu

	return menu
end

-- Initialize all registered menus
-- @param screenGui: Parent ScreenGui
function MenuRegistry.initializeAll(screenGui)
	for id, definition in pairs(menuDefinitions) do
		if not initializedMenus[id] then
			MenuRegistry.createMenu(definition, screenGui)
		end
	end
end

-- ============================================================================
-- QUERIES
-- ============================================================================

-- Get a menu definition
-- @param id: Menu identifier
-- @return definition or nil
function MenuRegistry.getDefinition(id)
	return menuDefinitions[id]
end

-- Get all menu definitions
-- @return table
function MenuRegistry.getAllDefinitions()
	return menuDefinitions
end

-- Get an initialized menu
-- @param id: Menu identifier
-- @return menu data or nil
function MenuRegistry.getMenu(id)
	return initializedMenus[id]
end

-- Get all initialized menus
-- @return table
function MenuRegistry.getAllMenus()
	return initializedMenus
end

-- Check if a menu is registered
-- @param id: Menu identifier
-- @return boolean
function MenuRegistry.isRegistered(id)
	return menuDefinitions[id] ~= nil
end

-- Check if a menu is initialized
-- @param id: Menu identifier
-- @return boolean
function MenuRegistry.isInitialized(id)
	return initializedMenus[id] ~= nil
end

return MenuRegistry
