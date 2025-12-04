--[[
	BasePopup - Base class for creating modal popups

	Provides common functionality for all popups:
	- Modal overlay with dim background
	- Consistent styling with Theme
	- Title, content, and button areas
	- Integration with PopupManager
	- Sound effects via SoundManager
	- Animation support
	- ESC key and overlay click to close

	Usage:
		local BasePopup = require(ReplicatedStorage.UIFramework.Components.BasePopup)

		local popup = BasePopup.create({
			id = "confirmPopup",
			title = "Confirm Action",
			size = UDim2.new(0, 350, 0, 200),
			closeOnOverlayClick = true,
			closeOnEscape = true,
		}, screenGui)

		-- Add content to popup.contentContainer
		-- Add buttons to popup.buttonContainer
		popup:show()
]]

local BasePopup = {}

-- Will be set by UIFramework
BasePopup._theme = nil
BasePopup._themeOverrides = nil
BasePopup._animations = nil
BasePopup._soundManager = nil
BasePopup._popupManager = nil

-- ============================================================================
-- POPUP CREATION
-- ============================================================================

-- Create a new popup
-- @param config: Popup configuration
--   - id: Unique popup identifier
--   - title: Title text for the popup
--   - size: UDim2 size (default 350x250)
--   - variant: Style variant from ThemeOverrides.Popup (default "Default")
--   - showTitle: Show title bar (default true)
--   - showCloseButton: Show X close button (default true)
--   - closeOnOverlayClick: Close when clicking overlay (default true)
--   - closeOnEscape: Close when pressing ESC (default true)
--   - playSound: Play open/close sounds (default true)
--   - onClose: Callback when popup closes
-- @param screenGui: Parent ScreenGui
-- @return popup: Popup object with { frame, contentContainer, buttonContainer, id, config }
function BasePopup.create(config, screenGui)
	local Theme = BasePopup._theme
	local ThemeOverrides = BasePopup._themeOverrides
	local Animations = BasePopup._animations
	local PopupManager = BasePopup._popupManager

	config = config or {}

	-- Get style from overrides
	local style = {}
	if ThemeOverrides then
		style = ThemeOverrides.getStyle("Popup", config.variant or "Default")
	end

	-- Create main frame
	local frame = Instance.new("Frame")
	frame.Name = (config.id or "Popup") .. "Frame"
	frame.Size = config.size or UDim2.new(0, 350, 0, 250)
	frame.Position = UDim2.new(0.5, 0, 0.5, 0)
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundColor3 = style.BackgroundColor or (Theme and Theme.Colors.Background) or Color3.fromRGB(25, 25, 30)
	frame.BackgroundTransparency = style.BackgroundTransparency or 0.02
	frame.BorderSizePixel = 0
	frame.ZIndex = 100  -- High ZIndex for popups
	frame.Visible = false
	frame.Parent = screenGui

	-- Add corner radius
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, style.BorderRadius or 16)
	corner.Parent = frame

	-- Add border stroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = style.BorderColor or (Theme and Theme.Colors.Primary) or Color3.fromRGB(59, 130, 246)
	stroke.Thickness = style.BorderWidth or 2
	stroke.Parent = frame

	-- Calculate layout
	local padding = style.Padding or 20
	local titleHeight = config.showTitle ~= false and 45 or 0
	local buttonHeight = 50
	local contentHeight = frame.Size.Y.Offset - titleHeight - buttonHeight - padding * 2

	-- Create title bar if enabled
	if config.showTitle ~= false then
		local titleBar = Instance.new("Frame")
		titleBar.Name = "TitleBar"
		titleBar.Size = UDim2.new(1, -padding * 2, 0, titleHeight)
		titleBar.Position = UDim2.new(0, padding, 0, padding)
		titleBar.BackgroundTransparency = 1
		titleBar.Parent = frame

		local titleLabel = Instance.new("TextLabel")
		titleLabel.Name = "Title"
		titleLabel.Size = UDim2.new(1, -40, 1, 0)
		titleLabel.Position = UDim2.new(0, 0, 0, 0)
		titleLabel.BackgroundTransparency = 1
		titleLabel.Text = config.title or "Popup"
		titleLabel.TextColor3 = (Theme and Theme.Colors.TextPrimary) or Color3.new(1, 1, 1)
		titleLabel.TextSize = (Theme and Theme.Typography and Theme.Typography.Title.Size) or 20
		titleLabel.Font = Enum.Font.GothamBold
		titleLabel.TextXAlignment = Enum.TextXAlignment.Left
		titleLabel.Parent = titleBar

		-- Close button if enabled
		if config.showCloseButton ~= false then
			local closeBtn = Instance.new("TextButton")
			closeBtn.Name = "CloseButton"
			closeBtn.Size = UDim2.new(0, 32, 0, 32)
			closeBtn.Position = UDim2.new(1, 0, 0.5, 0)
			closeBtn.AnchorPoint = Vector2.new(1, 0.5)
			closeBtn.BackgroundColor3 = (Theme and Theme.Colors.Danger) or Color3.fromRGB(239, 68, 68)
			closeBtn.BackgroundTransparency = 0.85
			closeBtn.Text = "X"
			closeBtn.TextColor3 = Color3.new(1, 1, 1)
			closeBtn.TextSize = 16
			closeBtn.Font = Enum.Font.GothamBold
			closeBtn.AutoButtonColor = false
			closeBtn.Parent = titleBar

			local closeBtnCorner = Instance.new("UICorner")
			closeBtnCorner.CornerRadius = UDim.new(0, 8)
			closeBtnCorner.Parent = closeBtn

			-- Hover effect
			closeBtn.MouseEnter:Connect(function()
				closeBtn.BackgroundTransparency = 0.5
			end)

			closeBtn.MouseLeave:Connect(function()
				closeBtn.BackgroundTransparency = 0.85
			end)
		end
	end

	-- Create content container
	local contentContainer = Instance.new("Frame")
	contentContainer.Name = "Content"
	contentContainer.Size = UDim2.new(1, -padding * 2, 0, contentHeight)
	contentContainer.Position = UDim2.new(0, padding, 0, titleHeight + padding)
	contentContainer.BackgroundTransparency = 1
	contentContainer.Parent = frame

	-- Create button container
	local buttonContainer = Instance.new("Frame")
	buttonContainer.Name = "Buttons"
	buttonContainer.Size = UDim2.new(1, -padding * 2, 0, buttonHeight - 10)
	buttonContainer.Position = UDim2.new(0, padding, 1, -buttonHeight)
	buttonContainer.BackgroundTransparency = 1
	buttonContainer.Parent = frame

	-- Add horizontal layout to buttons
	local buttonLayout = Instance.new("UIListLayout")
	buttonLayout.FillDirection = Enum.FillDirection.Horizontal
	buttonLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	buttonLayout.Padding = UDim.new(0, 10)
	buttonLayout.SortOrder = Enum.SortOrder.LayoutOrder
	buttonLayout.Parent = buttonContainer

	-- Prepare popup animation
	if Animations then
		Animations.preparePopup(frame)
	end

	-- Create popup object
	local popup = {
		id = config.id,
		frame = frame,
		contentContainer = contentContainer,
		buttonContainer = buttonContainer,
		config = config,
		_isOpen = false,
	}

	-- Wire up close button
	local closeBtn = frame:FindFirstChild("TitleBar") and frame.TitleBar:FindFirstChild("CloseButton")
	if closeBtn then
		closeBtn.MouseButton1Click:Connect(function()
			popup:hide()
		end)
	end

	-- Show popup
	function popup:show()
		if self._isOpen then return end
		self._isOpen = true

		if PopupManager then
			PopupManager.showPopup(self.frame, {
				closeOnOverlayClick = config.closeOnOverlayClick ~= false,
				closeOnEscape = config.closeOnEscape ~= false,
				playSound = config.playSound,
				onClose = function()
					self._isOpen = false
					if config.onClose then
						config.onClose()
					end
				end,
			})
		elseif Animations then
			Animations.playPopupOpen(self.frame)
		else
			self.frame.Visible = true
		end
	end

	-- Hide popup
	function popup:hide()
		if not self._isOpen then return end

		if PopupManager then
			PopupManager.hidePopup(self.frame)
		elseif Animations then
			Animations.playPopupClose(self.frame, function()
				self._isOpen = false
				if config.onClose then
					config.onClose()
				end
			end)
		else
			self.frame.Visible = false
			self._isOpen = false
			if config.onClose then
				config.onClose()
			end
		end
	end

	-- Toggle popup
	function popup:toggle()
		if self._isOpen then
			self:hide()
		else
			self:show()
		end
	end

	-- Check if open
	function popup:isOpen()
		return self._isOpen
	end

	-- Set title
	function popup:setTitle(newTitle)
		local titleLabel = self.frame:FindFirstChild("TitleBar") and self.frame.TitleBar:FindFirstChild("Title")
		if titleLabel then
			titleLabel.Text = newTitle
		end
	end

	return popup
end

-- ============================================================================
-- BUTTON HELPERS
-- ============================================================================

-- Add a button to popup's button container
-- @param popup: Popup object returned by BasePopup.create
-- @param config: Button configuration
--   - text: Button text
--   - variant: "primary", "secondary", "danger", "success" (default "secondary")
--   - onClick: Click callback
--   - closeOnClick: Close popup after click (default true for non-primary)
-- @return button: The TextButton
function BasePopup.addButton(popup, config)
	local Theme = BasePopup._theme
	local ThemeOverrides = BasePopup._themeOverrides
	local SoundManager = BasePopup._soundManager

	config = config or {}

	-- Get style based on variant
	local buttonStyle = {}
	if ThemeOverrides then
		local variantMap = {
			primary = "Primary",
			secondary = "Secondary",
			danger = "Danger",
			success = "Success",
		}
		local variant = variantMap[config.variant] or "Default"
		buttonStyle = ThemeOverrides.getStyle("Button", variant)
	end

	local button = Instance.new("TextButton")
	button.Name = (config.text or "Button") .. "Button"
	button.Size = UDim2.new(0, 100, 0, 36)
	button.BackgroundColor3 = buttonStyle.BackgroundColor or (Theme and Theme.Colors.Panel) or Color3.fromRGB(50, 50, 60)
	button.Text = config.text or "Button"
	button.TextColor3 = buttonStyle.TextColor or (Theme and Theme.Colors.TextPrimary) or Color3.new(1, 1, 1)
	button.TextSize = 14
	button.Font = Enum.Font.GothamMedium
	button.AutoButtonColor = false
	button.LayoutOrder = config.layoutOrder or 0
	button.Parent = popup.buttonContainer

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, buttonStyle.BorderRadius or 8)
	corner.Parent = button

	-- Auto-size based on text
	button.Size = UDim2.new(0, button.TextBounds.X + 30, 0, 36)

	-- Hover effect
	local originalColor = button.BackgroundColor3
	local hoverColor = buttonStyle.HoverColor or Color3.fromRGB(70, 70, 85)

	button.MouseEnter:Connect(function()
		button.BackgroundColor3 = hoverColor
	end)

	button.MouseLeave:Connect(function()
		button.BackgroundColor3 = originalColor
	end)

	-- Click handler
	button.MouseButton1Click:Connect(function()
		if SoundManager then
			SoundManager.playButtonClick()
		end

		if config.onClick then
			config.onClick()
		end

		-- Close popup after click (default true for non-primary buttons)
		local shouldClose = config.closeOnClick
		if shouldClose == nil then
			shouldClose = config.variant ~= "primary"
		end

		if shouldClose then
			popup:hide()
		end
	end)

	return button
end

-- ============================================================================
-- PRESET POPUPS
-- ============================================================================

-- Create a confirmation popup
-- @param config: Configuration
--   - title: Popup title
--   - message: Confirmation message
--   - confirmText: Confirm button text (default "Confirm")
--   - cancelText: Cancel button text (default "Cancel")
--   - onConfirm: Callback when confirmed
--   - onCancel: Callback when cancelled
--   - variant: "danger" or "primary" (default "primary")
-- @param screenGui: Parent ScreenGui
-- @return popup: Popup object
function BasePopup.createConfirmation(config, screenGui)
	local Theme = BasePopup._theme

	config = config or {}

	local popup = BasePopup.create({
		id = config.id or "confirmPopup",
		title = config.title or "Confirm",
		size = UDim2.new(0, 380, 0, 180),
		closeOnOverlayClick = true,
		closeOnEscape = true,
	}, screenGui)

	-- Add message
	local message = Instance.new("TextLabel")
	message.Name = "Message"
	message.Size = UDim2.new(1, 0, 1, 0)
	message.BackgroundTransparency = 1
	message.Text = config.message or "Are you sure?"
	message.TextColor3 = (Theme and Theme.Colors.TextSecondary) or Color3.fromRGB(180, 180, 190)
	message.TextSize = 14
	message.Font = Enum.Font.Gotham
	message.TextWrapped = true
	message.TextYAlignment = Enum.TextYAlignment.Top
	message.Parent = popup.contentContainer

	-- Add cancel button
	BasePopup.addButton(popup, {
		text = config.cancelText or "Cancel",
		variant = "secondary",
		layoutOrder = 1,
		onClick = config.onCancel,
		closeOnClick = true,
	})

	-- Add confirm button
	BasePopup.addButton(popup, {
		text = config.confirmText or "Confirm",
		variant = config.variant or "primary",
		layoutOrder = 2,
		onClick = config.onConfirm,
		closeOnClick = true,
	})

	return popup
end

-- Create an input popup
-- @param config: Configuration
--   - title: Popup title
--   - placeholder: Input placeholder text
--   - defaultValue: Default input value
--   - submitText: Submit button text (default "Submit")
--   - cancelText: Cancel button text (default "Cancel")
--   - onSubmit: Callback with input value when submitted
--   - onCancel: Callback when cancelled
-- @param screenGui: Parent ScreenGui
-- @return popup: Popup object with .inputBox reference
function BasePopup.createInput(config, screenGui)
	local Theme = BasePopup._theme

	config = config or {}

	local popup = BasePopup.create({
		id = config.id or "inputPopup",
		title = config.title or "Input",
		size = UDim2.new(0, 380, 0, 180),
		closeOnOverlayClick = false,
		closeOnEscape = true,
	}, screenGui)

	-- Add input box
	local inputBox = Instance.new("TextBox")
	inputBox.Name = "InputBox"
	inputBox.Size = UDim2.new(1, 0, 0, 40)
	inputBox.Position = UDim2.new(0, 0, 0.5, -20)
	inputBox.BackgroundColor3 = (Theme and Theme.Colors.Panel) or Color3.fromRGB(35, 35, 45)
	inputBox.Text = config.defaultValue or ""
	inputBox.PlaceholderText = config.placeholder or "Enter value..."
	inputBox.PlaceholderColor3 = (Theme and Theme.Colors.TextMuted) or Color3.fromRGB(100, 100, 120)
	inputBox.TextColor3 = (Theme and Theme.Colors.TextPrimary) or Color3.new(1, 1, 1)
	inputBox.TextSize = 14
	inputBox.Font = Enum.Font.Gotham
	inputBox.ClearTextOnFocus = false
	inputBox.Parent = popup.contentContainer

	local inputCorner = Instance.new("UICorner")
	inputCorner.CornerRadius = UDim.new(0, 8)
	inputCorner.Parent = inputBox

	local inputPadding = Instance.new("UIPadding")
	inputPadding.PaddingLeft = UDim.new(0, 12)
	inputPadding.PaddingRight = UDim.new(0, 12)
	inputPadding.Parent = inputBox

	popup.inputBox = inputBox

	-- Add cancel button
	BasePopup.addButton(popup, {
		text = config.cancelText or "Cancel",
		variant = "secondary",
		layoutOrder = 1,
		onClick = config.onCancel,
		closeOnClick = true,
	})

	-- Add submit button
	BasePopup.addButton(popup, {
		text = config.submitText or "Submit",
		variant = "primary",
		layoutOrder = 2,
		onClick = function()
			if config.onSubmit then
				config.onSubmit(inputBox.Text)
			end
		end,
		closeOnClick = true,
	})

	-- Focus input on show
	local originalShow = popup.show
	function popup:show()
		originalShow(self)
		task.defer(function()
			inputBox:CaptureFocus()
		end)
	end

	return popup
end

return BasePopup
