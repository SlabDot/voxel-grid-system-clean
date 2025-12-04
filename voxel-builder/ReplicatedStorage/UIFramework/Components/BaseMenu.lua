--[[
	BaseMenu - Base class for creating consistent menus

	Provides common functionality for all menus:
	- Consistent styling with Theme
	- Header with title and close button
	- Content container
	- Integration with MenuManager
	- Sound effects via SoundManager
	- Animation support

	Usage:
		local BaseMenu = require(ReplicatedStorage.UIFramework.Components.BaseMenu)

		local menu = BaseMenu.create({
			id = "buildMenu",
			name = "Build",
			size = UDim2.new(0, 400, 0, 500),
			position = "left",  -- "left", "right", or "center"
			layer = MenuManager.Layer.SIDE_MENU,
			showHeader = true,
			showCloseButton = true,
		}, screenGui)

		-- Add content to menu.contentContainer
		local myContent = Instance.new("Frame")
		myContent.Parent = menu.contentContainer
]]

local BaseMenu = {}

-- Will be set by UIFramework
BaseMenu._theme = nil
BaseMenu._themeOverrides = nil
BaseMenu._animations = nil
BaseMenu._soundManager = nil
BaseMenu._menuManager = nil

-- ============================================================================
-- MENU CREATION
-- ============================================================================

-- Create a new menu
-- @param config: Menu configuration
--   - id: Unique menu identifier (required)
--   - name: Display name for the header
--   - size: UDim2 size (default 400x500)
--   - position: "left", "right", or "center" (default "center")
--   - layer: Menu layer from MenuManager.Layer (default SIDE_MENU)
--   - showHeader: Show header with title (default true)
--   - showCloseButton: Show close button in header (default true)
--   - variant: Style variant from ThemeOverrides.Menu (default "Default")
--   - keybind: Optional Enum.KeyCode for keyboard shortcut
--   - playSound: Play open/close sounds (default true)
-- @param screenGui: Parent ScreenGui
-- @return menu: Menu object with { frame, contentContainer, id, config }
function BaseMenu.create(config, screenGui)
	local Theme = BaseMenu._theme
	local ThemeOverrides = BaseMenu._themeOverrides
	local Animations = BaseMenu._animations
	local MenuManager = BaseMenu._menuManager

	-- Get style from overrides
	local style = {}
	if ThemeOverrides then
		style = ThemeOverrides.getStyle("Menu", config.variant or "Default")
	end

	-- Create main frame
	local frame = Instance.new("Frame")
	frame.Name = (config.id or "Menu") .. "Frame"
	frame.Size = config.size or UDim2.new(0, 400, 0, 500)
	frame.BackgroundColor3 = style.BackgroundColor or (Theme and Theme.Colors.Background) or Color3.fromRGB(20, 20, 25)
	frame.BackgroundTransparency = style.BackgroundTransparency or 0.02
	frame.BorderSizePixel = 0
	frame.Visible = false
	frame.Parent = screenGui

	-- Position based on config
	local position = config.position or "center"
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

	-- Add corner radius
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, style.BorderRadius or 12)
	corner.Parent = frame

	-- Add border stroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = style.BorderColor or (Theme and Theme.Colors.SlotBorder) or Color3.fromRGB(60, 60, 75)
	stroke.Thickness = style.BorderWidth or 2
	stroke.Parent = frame

	-- Calculate content offset based on header
	local headerHeight = config.showHeader ~= false and (style.HeaderHeight or 50) or 0
	local padding = style.Padding or 10

	-- Create content container
	local contentContainer = Instance.new("Frame")
	contentContainer.Name = "Content"
	contentContainer.Size = UDim2.new(1, -padding * 2, 1, -headerHeight - padding * 2)
	contentContainer.Position = UDim2.new(0, padding, 0, headerHeight + padding)
	contentContainer.BackgroundTransparency = 1
	contentContainer.Parent = frame

	-- Create header if enabled
	if config.showHeader ~= false then
		local header = Instance.new("Frame")
		header.Name = "Header"
		header.Size = UDim2.new(1, -padding * 2, 0, headerHeight - 10)
		header.Position = UDim2.new(0, padding, 0, padding)
		header.BackgroundColor3 = style.HeaderColor or (Theme and Theme.Colors.Panel) or Color3.fromRGB(35, 35, 45)
		header.BorderSizePixel = 0
		header.Parent = frame

		local headerCorner = Instance.new("UICorner")
		headerCorner.CornerRadius = UDim.new(0, 8)
		headerCorner.Parent = header

		-- Title
		local title = Instance.new("TextLabel")
		title.Name = "Title"
		title.Size = UDim2.new(1, -50, 1, 0)
		title.Position = UDim2.new(0, 12, 0, 0)
		title.BackgroundTransparency = 1
		title.Text = config.name or config.id or "Menu"
		title.TextColor3 = (Theme and Theme.Colors.TextPrimary) or Color3.new(1, 1, 1)
		title.TextSize = (Theme and Theme.Typography and Theme.Typography.Heading.Size) or 18
		title.Font = Enum.Font.GothamBold
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.Parent = header

		-- Close button if enabled
		if config.showCloseButton ~= false then
			local closeBtn = Instance.new("TextButton")
			closeBtn.Name = "CloseButton"
			closeBtn.Size = UDim2.new(0, 30, 0, 30)
			closeBtn.Position = UDim2.new(1, -35, 0.5, 0)
			closeBtn.AnchorPoint = Vector2.new(0, 0.5)
			closeBtn.BackgroundColor3 = (Theme and Theme.Colors.Danger) or Color3.fromRGB(239, 68, 68)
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

			-- Close button hover effect
			closeBtn.MouseEnter:Connect(function()
				closeBtn.BackgroundTransparency = 0.5
			end)

			closeBtn.MouseLeave:Connect(function()
				closeBtn.BackgroundTransparency = 0.8
			end)

			-- Close button click
			closeBtn.MouseButton1Click:Connect(function()
				if MenuManager then
					MenuManager.close(config.id)
				else
					frame.Visible = false
				end
			end)
		end
	end

	-- Prepare popup animation
	if Animations then
		Animations.preparePopup(frame)
	end

	-- Register with MenuManager if available
	if MenuManager and config.id then
		MenuManager.registerMenu({
			id = config.id,
			frame = frame,
			layer = config.layer,
			position = config.position,
			playSound = config.playSound,
			keybind = config.keybind,
		})
	end

	-- Create menu object
	local menu = {
		id = config.id,
		frame = frame,
		contentContainer = contentContainer,
		config = config,
	}

	-- Add convenience methods
	function menu:open()
		if MenuManager then
			MenuManager.open(self.id)
		elseif Animations then
			Animations.playPopupOpen(self.frame)
		else
			self.frame.Visible = true
		end
	end

	function menu:close()
		if MenuManager then
			MenuManager.close(self.id)
		elseif Animations then
			Animations.playPopupClose(self.frame)
		else
			self.frame.Visible = false
		end
	end

	function menu:toggle()
		if MenuManager then
			MenuManager.toggle(self.id)
		else
			if self.frame.Visible then
				self:close()
			else
				self:open()
			end
		end
	end

	function menu:isOpen()
		return self.frame.Visible
	end

	return menu
end

-- ============================================================================
-- SCROLLING CONTENT
-- ============================================================================

-- Add a scrolling frame to a menu's content container
-- @param menu: Menu object returned by BaseMenu.create
-- @param config: Scroll configuration
--   - scrollDirection: "Y", "X", or "XY" (default "Y")
--   - padding: Padding around content (default 5)
-- @return scrollFrame: The ScrollingFrame
function BaseMenu.addScrollingContent(menu, config)
	config = config or {}

	local scrollFrame = Instance.new("ScrollingFrame")
	scrollFrame.Name = "ScrollContent"
	scrollFrame.Size = UDim2.new(1, 0, 1, 0)
	scrollFrame.Position = UDim2.new(0, 0, 0, 0)
	scrollFrame.BackgroundTransparency = 1
	scrollFrame.BorderSizePixel = 0
	scrollFrame.ScrollBarThickness = 4
	scrollFrame.ScrollBarImageColor3 = Color3.fromRGB(100, 100, 120)
	scrollFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
	scrollFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scrollFrame.Parent = menu.contentContainer

	-- Configure scroll direction
	local direction = config.scrollDirection or "Y"
	if direction == "X" then
		scrollFrame.AutomaticCanvasSize = Enum.AutomaticSize.X
	elseif direction == "XY" then
		scrollFrame.AutomaticCanvasSize = Enum.AutomaticSize.XY
	end

	-- Add list layout for easy content organization
	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, config.padding or 5)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Parent = scrollFrame

	return scrollFrame
end

-- ============================================================================
-- GRID CONTENT
-- ============================================================================

-- Add a grid layout to a menu's content container
-- @param menu: Menu object returned by BaseMenu.create
-- @param config: Grid configuration
--   - cellSize: UDim2 cell size (default 80x80)
--   - cellPadding: UDim2 cell padding (default 5x5)
--   - fillDirection: Enum.FillDirection (default Horizontal)
-- @return gridContainer: Frame with UIGridLayout
function BaseMenu.addGridContent(menu, config)
	config = config or {}

	local scrollFrame = Instance.new("ScrollingFrame")
	scrollFrame.Name = "GridContent"
	scrollFrame.Size = UDim2.new(1, 0, 1, 0)
	scrollFrame.Position = UDim2.new(0, 0, 0, 0)
	scrollFrame.BackgroundTransparency = 1
	scrollFrame.BorderSizePixel = 0
	scrollFrame.ScrollBarThickness = 4
	scrollFrame.ScrollBarImageColor3 = Color3.fromRGB(100, 100, 120)
	scrollFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
	scrollFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scrollFrame.Parent = menu.contentContainer

	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellSize = config.cellSize or UDim2.new(0, 80, 0, 80)
	gridLayout.CellPadding = config.cellPadding or UDim2.new(0, 5, 0, 5)
	gridLayout.FillDirection = config.fillDirection or Enum.FillDirection.Horizontal
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = scrollFrame

	return scrollFrame
end

return BaseMenu
