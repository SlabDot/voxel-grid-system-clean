--[[
	MenuBuilderPlugin - Visual menu builder for creating configurable UI menus

	Features:
	- Create menu layouts with common components
	- Configure headers, toggles, sliders, buttons, player rows
	- Export to DoneScreens folder for use with SceneUI
	- Consistent styling from theme configuration

	Usage:
	1. Click "Menu Builder" in the Plugins tab
	2. Enter menu name (e.g., "SaveMenu", "ManageMenu")
	3. Add components using the UI
	4. Click "Build" to generate the menu
	5. Menu appears in StarterGui/DoneScreens folder
]]

local Selection = game:GetService("Selection")
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local StarterGui = game:GetService("StarterGui")

-- ============================================================================
-- ASSET IDS (matches Styling.lua)
-- ============================================================================
local ASSETS = {
	-- Buttons
	BigButton = "rbxassetid://130171986672749",
	SmallButton = "rbxassetid://119601912436648",
	PurpleButton = "rbxassetid://72824158287959",
	GiftButton = "rbxassetid://100086585539179",
	GreenButton = "rbxassetid://88398046154552",

	-- Close/Icons
	CloseButton = "rbxassetid://92829368191485",
	PersonIcon = "rbxassetid://108760303044230",
	RobuxIcon = "rbxassetid://135764795315007",
	GiftIcon = "rbxassetid://133508944304100",
	CoinIcon = "rbxassetid://100721858477927",

	-- Backgrounds
	MenuBackground = "rbxassetid://82829396012495",
	ProfileFrame = "rbxassetid://138873119924064",
	QuestFrame = "rbxassetid://137557430187207",
	RebirthFrame = "rbxassetid://87839332505195",
	CheckMark = "rbxassetid://97286604387225",
	StarIcon = "rbxassetid://107365270394884",
}

-- ============================================================================
-- THEME CONFIGURATION (matches Settings UI structure)
-- ============================================================================
local THEME = {
	-- Main background (from Settings: MainBG)
	MainBgColor = Color3.fromRGB(0, 0, 0),
	MainBgTransparency = 0.65,
	MainBgStroke = 5,

	-- Element background (from Settings: ElementBG)
	ElementBgColor = Color3.fromRGB(0, 0, 0),
	ElementBgTransparency = 0.5,

	-- Legacy aliases (for backwards compatibility)
	ContainerBg = Color3.fromRGB(0, 0, 0),
	Background = Color3.fromRGB(28, 28, 35),
	Panel = Color3.fromRGB(38, 38, 48),
	SlotBorder = Color3.fromRGB(65, 65, 80),

	-- Strokes
	StrokeBlack = Color3.fromRGB(0, 0, 0),
	StrokeWhite = Color3.fromRGB(255, 255, 255),

	-- Text colors
	TextWhite = Color3.fromRGB(255, 255, 255),
	TextBlack = Color3.fromRGB(0, 0, 0),
	TextPrimary = Color3.fromRGB(255, 255, 255),
	TextSecondary = Color3.fromRGB(200, 200, 210),
	TextMuted = Color3.fromRGB(140, 140, 155),

	-- Accent colors
	Primary = Color3.fromRGB(88, 101, 242),
	Success = Color3.fromRGB(87, 242, 135),
	Warning = Color3.fromRGB(254, 231, 92),
	Danger = Color3.fromRGB(237, 66, 69),

	-- Toggle colors
	ToggleOn = Color3.fromRGB(87, 242, 135),
	ToggleOff = Color3.fromRGB(60, 60, 75),

	-- Fonts
	FontBold = Enum.Font.GothamBold,
	FontBlack = Enum.Font.GothamBlack,
	FontMedium = Enum.Font.GothamMedium,
	FontRegular = Enum.Font.Gotham,
}

-- ============================================================================
-- MENU TEMPLATES
-- ============================================================================
local MENU_TEMPLATES = {
	-- Save Menu template (matches Settings structure)
	SaveMenu = {
		name = "SaveMenu",
		size = UDim2.new(0.36, 0, 0.54, 0),  -- Scale-based like Settings
		aspectRatio = 1.18,
		header = {
			title = "Saved Builds",
			icon = ASSETS.StarIcon,
		},
		components = {
			{ type = "scrollList", name = "SlotList" },
			{ type = "styledButtonRow", buttons = {
				{ name = "SaveBtn", text = "Save Build", style = "green" },
				{ name = "ClearBtn", text = "Clear Plot", style = "big" },
			}},
		},
	},

	-- Manage Menu template (matches Settings structure)
	ManageMenu = {
		name = "ManageMenu",
		size = UDim2.new(0.36, 0, 0.54, 0),
		aspectRatio = 1.18,
		header = {
			title = "Manage Players",
			icon = ASSETS.PersonIcon,
		},
		components = {
			{ type = "labelRow", labels = {"Hide", "Restrict", "Build"}, colors = {
				Color3.fromRGB(239, 68, 68),
				Color3.fromRGB(251, 191, 36),
				Color3.fromRGB(34, 197, 94),
			}},
			{ type = "scrollList", name = "PlayerList" },
		},
	},

	-- Settings Menu template (exact match to Settings file)
	SettingsMenu = {
		name = "Settings",
		size = UDim2.new(0.36, 0, 0.54, 0),
		aspectRatio = 1.18,
		header = {
			title = "Settings",
			icon = "rbxassetid://73575856034117",
		},
		components = {
			{ type = "slider", name = "Element02", label = "Music", value = 100 },
			{ type = "slider", name = "Container01", label = "Sound Effects", value = 100 },
			{ type = "toggle", name = "Container03", label = "VFX", default = true },
			{ type = "toggle", name = "Container04", label = "Low Quality Mode", default = false },
		},
	},

	-- Empty template
	Empty = {
		name = "CustomMenu",
		size = UDim2.new(0.36, 0, 0.54, 0),
		aspectRatio = 1.18,
		header = {
			title = "Custom Menu",
			icon = "",
		},
		components = {},
	},
}

-- ============================================================================
-- COMPONENT BUILDERS
-- ============================================================================
local ComponentBuilders = {}

-- Add corner radius to a frame
local function addCorner(frame, radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius or 8)
	corner.Parent = frame
	return corner
end

-- Add stroke to a frame
local function addStroke(frame, color, thickness)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color or THEME.SlotBorder
	stroke.Thickness = thickness or 2
	stroke.Parent = frame
	return stroke
end

-- Create text size constraint
local function addTextConstraint(label, minSize, maxSize)
	local constraint = Instance.new("UITextSizeConstraint")
	constraint.MinTextSize = minSize or 10
	constraint.MaxTextSize = maxSize or 16
	constraint.Parent = label
	return constraint
end

-- Add text stroke helper
local function addTextStroke(label, color, thickness)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color or THEME.StrokeBlack
	stroke.Thickness = thickness or 1.5
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.Parent = label
	return stroke
end

-- Add gradient helper
local function addGradient(parent)
	local gradient = Instance.new("UIGradient")
	gradient.Parent = parent
	return gradient
end

-- Build: Header (matches Settings: Header frame structure exactly)
function ComponentBuilders.header(parent, config)
	-- Header [Frame] - Size: Scale(1.00, 0.15)
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0.15, 0)
	header.Position = UDim2.new(0, 0, 0, 0)
	header.BackgroundTransparency = 1
	header.Parent = parent

	-- HeaderBG [Frame] with UIGradient + UIStroke
	local headerBG = Instance.new("Frame")
	headerBG.Name = "HeaderBG"
	headerBG.Size = UDim2.new(1, 0, 1, 0)
	headerBG.Position = UDim2.new(0, 0, 0, 0)
	headerBG.BackgroundColor3 = Color3.new(1, 1, 1)
	headerBG.Parent = header

	addGradient(headerBG)
	addStroke(headerBG, THEME.StrokeBlack, 5)

	-- Icon (optional) - SettingsIcon style
	if config.icon and config.icon ~= "" then
		local icon = Instance.new("ImageLabel")
		icon.Name = "Icon"
		icon.Size = UDim2.new(0.08, 0, 0.62, 0)
		icon.Position = UDim2.new(0.03, 0, 0.19, 0)
		icon.BackgroundTransparency = 1
		icon.Image = config.icon
		icon.Parent = header
	end

	-- HeaderTxT [Frame] container
	local titleFrame = Instance.new("Frame")
	titleFrame.Name = "HeaderTxT"
	titleFrame.Size = UDim2.new(0.32, 0, 0.71, 0)
	titleFrame.Position = UDim2.new(0.13, 0, 0.16, 0)
	titleFrame.BackgroundTransparency = 1
	titleFrame.Parent = header

	-- TxT [TextLabel] - white text with black stroke (visible one)
	local titleWhite = Instance.new("TextLabel")
	titleWhite.Name = "TxT"
	titleWhite.Size = UDim2.new(1, 0, 0.95, 0)
	titleWhite.Position = UDim2.new(0, 0, 0, 0)
	titleWhite.BackgroundTransparency = 1
	titleWhite.Text = config.title or "Menu"
	titleWhite.TextColor3 = THEME.TextWhite
	titleWhite.TextScaled = true
	titleWhite.Font = THEME.FontBlack
	titleWhite.TextXAlignment = Enum.TextXAlignment.Left
	titleWhite.Parent = titleFrame
	addTextStroke(titleWhite, THEME.StrokeBlack, 2.5)

	-- TxT [TextLabel] - black text with stroke (shadow, slightly offset)
	local titleBlack = Instance.new("TextLabel")
	titleBlack.Name = "TxT"
	titleBlack.Size = UDim2.new(1, 0, 0.95, 0)
	titleBlack.Position = UDim2.new(0, 0, 0.05, 0)
	titleBlack.BackgroundTransparency = 1
	titleBlack.Text = config.title or "Menu"
	titleBlack.TextColor3 = THEME.TextBlack
	titleBlack.TextScaled = true
	titleBlack.Font = THEME.FontBlack
	titleBlack.TextXAlignment = Enum.TextXAlignment.Left
	titleBlack.Parent = titleFrame
	addTextStroke(titleBlack, THEME.StrokeBlack, 2.5)

	-- UIAspectRatioConstraint for header
	local headerAspect = Instance.new("UIAspectRatioConstraint")
	headerAspect.AspectRatio = 7.67
	headerAspect.Parent = header

	-- CloseButton [ImageButton]
	local closeBtn = Instance.new("ImageButton")
	closeBtn.Name = "CloseButton"
	closeBtn.Size = UDim2.new(0.09, 0, 0.67, 0)
	closeBtn.Position = UDim2.new(0.93, 0, 0.5, 0)
	closeBtn.AnchorPoint = Vector2.new(0.5, 0.5)
	closeBtn.BackgroundTransparency = 1
	closeBtn.Parent = header

	-- X text inside close button
	local xText = Instance.new("TextLabel")
	xText.Name = "X"
	xText.Size = UDim2.new(0.52, 0, 0.85, 0)
	xText.Position = UDim2.new(0.25, 0, 0.07, 0)
	xText.BackgroundTransparency = 1
	xText.Text = "X"
	xText.TextColor3 = THEME.TextWhite
	xText.TextScaled = true
	xText.Font = THEME.FontBlack
	xText.Parent = closeBtn
	addTextStroke(xText, THEME.StrokeBlack, 3.5)

	-- CloseButton [ImageLabel] background
	local closeBtnBg = Instance.new("ImageLabel")
	closeBtnBg.Name = "CloseButton"
	closeBtnBg.Size = UDim2.new(1, 0, 1, 0)
	closeBtnBg.Position = UDim2.new(0, 0, 0, 0)
	closeBtnBg.BackgroundTransparency = 1
	closeBtnBg.Image = ASSETS.CloseButton
	closeBtnBg.Parent = closeBtn

	return header
end

-- Build: Scroll list container (scale-based, inside Content frame)
function ComponentBuilders.scrollList(parent, config)
	local yPos = config.yPosition or 0

	local scrollList = Instance.new("ScrollingFrame")
	scrollList.Name = config.name or "ScrollList"
	scrollList.Size = UDim2.new(1, 0, 0.85 - yPos, 0)  -- Fill remaining space
	scrollList.Position = UDim2.new(0, 0, yPos, 0)
	scrollList.BackgroundColor3 = THEME.ElementBgColor
	scrollList.BackgroundTransparency = THEME.ElementBgTransparency
	scrollList.BorderSizePixel = 0
	scrollList.ScrollBarThickness = 4
	scrollList.ScrollBarImageColor3 = Color3.fromRGB(100, 100, 120)
	scrollList.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scrollList.Parent = parent

	-- List layout
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0.02, 0)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = scrollList

	-- Padding
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0.02, 0)
	padding.PaddingBottom = UDim.new(0.02, 0)
	padding.PaddingLeft = UDim.new(0.02, 0)
	padding.PaddingRight = UDim.new(0.02, 0)
	padding.Parent = scrollList

	return scrollList
end

-- Build: Label row with colored strokes (for column headers like Hide/Restrict/Build)
function ComponentBuilders.labelRow(parent, config, yPos)
	local row = Instance.new("Frame")
	row.Name = "LabelsRow"
	row.Size = UDim2.new(1, 0, 0.06, 0)
	row.Position = UDim2.new(0, 0, yPos or 0, 0)
	row.BackgroundTransparency = 1
	row.Parent = parent

	local labels = config.labels or {}
	local colors = config.colors or {}
	local labelCount = #labels

	for i, labelText in ipairs(labels) do
		local label = Instance.new("TextLabel")
		label.Name = labelText .. "Label"
		label.Size = UDim2.new(0.15, 0, 1, 0)
		label.Position = UDim2.new(0.55 + (i - 1) * 0.15, 0, 0, 0)
		label.BackgroundTransparency = 1
		label.Text = labelText
		label.TextColor3 = THEME.TextWhite
		label.TextScaled = true
		label.Font = THEME.FontBold
		label.TextXAlignment = Enum.TextXAlignment.Center
		label.Parent = row

		-- Add colored stroke
		local strokeColor = colors[i] or THEME.StrokeBlack
		addTextStroke(label, strokeColor, 2)
	end

	return row
end

-- Build: Button row (for bottom action buttons) - Legacy style
function ComponentBuilders.buttonRow(parent, config)
	local buttons = config.buttons or {}
	local buttonCount = #buttons

	for i, btnConfig in ipairs(buttons) do
		local btn = Instance.new("TextButton")
		btn.Name = btnConfig.name or ("Button" .. i)
		btn.Size = UDim2.new(1/buttonCount, -18, 0, 40)
		btn.Position = UDim2.new((i-1)/buttonCount, 12, 1, -52)
		btn.BackgroundColor3 = THEME[btnConfig.color] or THEME.Primary
		btn.Text = btnConfig.text or "Button"
		btn.TextColor3 = THEME.Background
		btn.TextScaled = true
		btn.Font = THEME.FontBold
		btn.Parent = parent
		addCorner(btn, 8)
		addTextConstraint(btn, 12, 16)
	end
end

-- Build: Styled button row (image-based, scale-based positioning)
function ComponentBuilders.styledButtonRow(parent, config)
	local buttons = config.buttons or {}
	local buttonCount = #buttons

	-- Map style names to asset IDs
	local buttonImages = {
		big = ASSETS.BigButton,
		small = ASSETS.SmallButton,
		purple = ASSETS.PurpleButton,
		green = ASSETS.GreenButton,
		gift = ASSETS.GiftButton,
	}

	for i, btnConfig in ipairs(buttons) do
		local style = btnConfig.style or "big"
		local imageId = buttonImages[style] or ASSETS.BigButton

		-- Container frame (scale-based)
		local frame = Instance.new("Frame")
		frame.Name = btnConfig.name or ("StyledButton" .. i)
		frame.Size = UDim2.new(1/buttonCount - 0.02, 0, 0.12, 0)
		frame.Position = UDim2.new((i-1)/buttonCount + 0.01, 0, 0.88, 0)
		frame.BackgroundTransparency = 1
		frame.Parent = parent

		-- Image button
		local btn = Instance.new("ImageButton")
		btn.Name = "Button"
		btn.Size = UDim2.new(1, 0, 1, 0)
		btn.BackgroundTransparency = 1
		btn.Image = imageId
		btn.ScaleType = Enum.ScaleType.Stretch
		btn.AutoButtonColor = false
		btn.Parent = frame

		-- Text label
		if btnConfig.text then
			local textLabel = Instance.new("TextLabel")
			textLabel.Name = "TxT"
			textLabel.Size = UDim2.new(0.8, 0, 0.6, 0)
			textLabel.Position = UDim2.new(0.5, 0, 0.5, 0)
			textLabel.AnchorPoint = Vector2.new(0.5, 0.5)
			textLabel.BackgroundTransparency = 1
			textLabel.Text = btnConfig.text
			textLabel.TextColor3 = THEME.TextWhite
			textLabel.Font = THEME.FontBold
			textLabel.TextScaled = true
			textLabel.Parent = btn

			-- Text stroke
			addTextStroke(textLabel, THEME.StrokeBlack, 2)
		end
	end
end

-- Build: Toggle switch (matches Settings: Container03/Container04 structure exactly)
function ComponentBuilders.toggle(parent, config)
	-- Container [Frame] - Size: Scale(1.00, 0.22)
	local container = Instance.new("Frame")
	container.Name = config.name or "ToggleContainer"
	container.Size = UDim2.new(1, 0, 0.22, 0)
	container.Position = UDim2.new(0, 0, config.yPosition or 0, 0)
	container.BackgroundTransparency = 1
	container.Parent = parent

	-- ElementBG [Frame] - black bg with 0.5 transparency
	local elementBG = Instance.new("Frame")
	elementBG.Name = "ElementBG"
	elementBG.Size = UDim2.new(1, 0, 1, 0)
	elementBG.Position = UDim2.new(0, 0, 0, 0)
	elementBG.BackgroundColor3 = THEME.ElementBgColor
	elementBG.BackgroundTransparency = THEME.ElementBgTransparency
	elementBG.Parent = container

	-- HeaderTxT [TextLabel] with UIGradient + UIStroke
	local headerTxt = Instance.new("TextLabel")
	headerTxt.Name = "HeaderTxT"
	headerTxt.Size = UDim2.new(0.52, 0, 0.43, 0)
	headerTxt.Position = UDim2.new(0.03, 0, 0.12, 0)
	headerTxt.BackgroundTransparency = 1
	headerTxt.Text = config.label or "Toggle Option"
	headerTxt.TextColor3 = THEME.TextWhite
	headerTxt.TextScaled = true
	headerTxt.Font = THEME.FontBold
	headerTxt.TextXAlignment = Enum.TextXAlignment.Left
	headerTxt.Parent = container

	addGradient(headerTxt)
	addTextStroke(headerTxt, THEME.StrokeBlack, 3)

	-- TxT [TextLabel] - description text
	local descTxt = Instance.new("TextLabel")
	descTxt.Name = "TxT"
	descTxt.Size = UDim2.new(0.56, 0, 0.30, 0)
	descTxt.Position = UDim2.new(0.03, 0, 0.55, 0)
	descTxt.BackgroundTransparency = 1
	descTxt.Text = "Lorem ipsum dolor sit amet"
	descTxt.TextColor3 = THEME.TextWhite
	descTxt.TextScaled = true
	descTxt.Font = THEME.FontRegular
	descTxt.TextXAlignment = Enum.TextXAlignment.Left
	descTxt.Parent = container
	addTextStroke(descTxt, THEME.StrokeBlack, 2)

	-- OnButton or OffButton [ImageButton]
	local toggleBtn = Instance.new("ImageButton")
	toggleBtn.Name = config.default and "OnButton" or "OffButton"
	toggleBtn.Size = UDim2.new(0.23, 0, 0.60, 0)
	toggleBtn.Position = UDim2.new(0.85, 0, 0.5, 0)
	toggleBtn.AnchorPoint = Vector2.new(0.5, 0.5)
	toggleBtn.BackgroundTransparency = 1
	toggleBtn.Parent = container

	-- TxT inside toggle button
	local toggleText = Instance.new("TextLabel")
	toggleText.Name = "TxT"
	toggleText.Size = config.default and UDim2.new(0.36, 0, 0.67, 0) or UDim2.new(0.47, 0, 0.67, 0)
	toggleText.Position = config.default and UDim2.new(0.32, 0, 0.17, 0) or UDim2.new(0.26, 0, 0.17, 0)
	toggleText.BackgroundTransparency = 1
	toggleText.Text = config.default and "ON" or "OFF"
	toggleText.TextColor3 = THEME.TextWhite
	toggleText.TextScaled = true
	toggleText.Font = THEME.FontBold
	toggleText.Parent = toggleBtn
	addTextStroke(toggleText, THEME.StrokeBlack, 2.5)

	-- SmallButton or NegButton [ImageLabel] - button background
	local buttonBg = Instance.new("ImageLabel")
	buttonBg.Name = config.default and "SmallButton" or "NegButton"
	buttonBg.Size = UDim2.new(1, 0, 1, 0)
	buttonBg.Position = UDim2.new(0, 0, 0, 0)
	buttonBg.BackgroundTransparency = 1
	buttonBg.Image = config.default and ASSETS.SmallButton or "rbxassetid://72687599363780"
	buttonBg.Parent = toggleBtn

	return container
end

-- Build: Slider (matches Settings: Element02/Container01 structure exactly)
function ComponentBuilders.slider(parent, config)
	-- Container [Frame] - Size: Scale(1.00, 0.22)
	local container = Instance.new("Frame")
	container.Name = config.name or "SliderContainer"
	container.Size = UDim2.new(1, 0, 0.22, 0)
	container.Position = UDim2.new(0, 0, config.yPosition or 0, 0)
	container.BackgroundTransparency = 1
	container.Parent = parent

	-- ElementBG [Frame] - black bg with 0.5 transparency
	local elementBG = Instance.new("Frame")
	elementBG.Name = "ElementBG"
	elementBG.Size = UDim2.new(1, 0, 1, 0)
	elementBG.Position = UDim2.new(0, 0, 0, 0)
	elementBG.BackgroundColor3 = THEME.ElementBgColor
	elementBG.BackgroundTransparency = THEME.ElementBgTransparency
	elementBG.Parent = container

	-- HeaderTxT [TextLabel] with UIGradient + UIStroke
	local headerTxt = Instance.new("TextLabel")
	headerTxt.Name = "HeaderTxT"
	headerTxt.Size = UDim2.new(0.40, 0, 0.43, 0)
	headerTxt.Position = UDim2.new(0.03, 0, 0.12, 0)
	headerTxt.BackgroundTransparency = 1
	headerTxt.Text = config.label or "Slider Option"
	headerTxt.TextColor3 = THEME.TextWhite
	headerTxt.TextScaled = true
	headerTxt.Font = THEME.FontBold
	headerTxt.TextXAlignment = Enum.TextXAlignment.Left
	headerTxt.Parent = container

	addGradient(headerTxt)
	addTextStroke(headerTxt, THEME.StrokeBlack, 3)

	-- TxT [TextLabel] - description text
	local descTxt = Instance.new("TextLabel")
	descTxt.Name = "TxT"
	descTxt.Size = UDim2.new(0.56, 0, 0.30, 0)
	descTxt.Position = UDim2.new(0.03, 0, 0.55, 0)
	descTxt.BackgroundTransparency = 1
	descTxt.Text = "Lorem ipsum dolor sit amet"
	descTxt.TextColor3 = THEME.TextWhite
	descTxt.TextScaled = true
	descTxt.Font = THEME.FontRegular
	descTxt.TextXAlignment = Enum.TextXAlignment.Left
	descTxt.Parent = container
	addTextStroke(descTxt, THEME.StrokeBlack, 2)

	-- Slider [Frame] container
	local sliderFrame = Instance.new("Frame")
	sliderFrame.Name = "Slider"
	sliderFrame.Size = UDim2.new(0.31, 0, 0.50, 0)
	sliderFrame.Position = UDim2.new(0.66, 0, 0.25, 0)
	sliderFrame.BackgroundTransparency = 1
	sliderFrame.Parent = container

	-- SliderBG [Frame] - white bg with 0.78 transparency
	local sliderBG = Instance.new("Frame")
	sliderBG.Name = "SliderBG"
	sliderBG.Size = UDim2.new(1, 0, 0.40, 0)
	sliderBG.Position = UDim2.new(0, 0, 0.30, 0)
	sliderBG.BackgroundColor3 = Color3.new(1, 1, 1)
	sliderBG.BackgroundTransparency = 0.78
	sliderBG.Parent = sliderFrame
	addCorner(sliderBG, 50)

	-- Slider [Frame] - the draggable knob
	local knob = Instance.new("Frame")
	knob.Name = "Slider"
	knob.Size = UDim2.new(0.25, 0, 1, 0)
	knob.Position = UDim2.new((config.value or 100) / 100 * 0.75, 0, 0, 0)
	knob.BackgroundColor3 = Color3.new(1, 1, 1)
	knob.Parent = sliderFrame

	addGradient(knob)
	addCorner(knob, 2)
	addStroke(knob, THEME.StrokeBlack, 3)

	return container
end

-- Build: Slot card (for save menu, uses ElementBG pattern)
function ComponentBuilders.slotCard(parent, config)
	local card = Instance.new("Frame")
	card.Name = config.name or "Slot_Template"
	card.Size = UDim2.new(1, 0, 0, 85)
	card.BackgroundColor3 = THEME.ElementBgColor
	card.BackgroundTransparency = THEME.ElementBgTransparency
	card.LayoutOrder = config.index or 1
	card.Parent = parent

	-- Icon area
	local iconFrame = Instance.new("Frame")
	iconFrame.Name = "Icon"
	iconFrame.Size = UDim2.new(0, 60, 0, 60)
	iconFrame.Position = UDim2.new(0, 10, 0.5, 0)
	iconFrame.AnchorPoint = Vector2.new(0, 0.5)
	iconFrame.BackgroundColor3 = THEME.Panel
	iconFrame.Parent = card
	addCorner(iconFrame, 6)

	local iconText = Instance.new("TextLabel")
	iconText.Name = "IconText"
	iconText.Size = UDim2.new(1, 0, 1, 0)
	iconText.BackgroundTransparency = 1
	iconText.Text = tostring(config.index or 1)
	iconText.TextColor3 = THEME.TextMuted
	iconText.TextScaled = true
	iconText.Font = THEME.FontBold
	iconText.Parent = iconFrame
	addTextConstraint(iconText, 16, 32)

	-- Name label
	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "Name"
	nameLabel.Size = UDim2.new(1, -140, 0, 20)
	nameLabel.Position = UDim2.new(0, 78, 0, 10)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Text = config.slotName or ("Slot " .. (config.index or 1))
	nameLabel.TextColor3 = THEME.TextPrimary
	nameLabel.TextScaled = true
	nameLabel.Font = THEME.FontBold
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	nameLabel.Parent = card
	addTextConstraint(nameLabel, 11, 14)

	-- Object count label
	local countLabel = Instance.new("TextLabel")
	countLabel.Name = "ObjectCount"
	countLabel.Size = UDim2.new(1, -140, 0, 16)
	countLabel.Position = UDim2.new(0, 78, 0, 32)
	countLabel.BackgroundTransparency = 1
	countLabel.Text = "0 blocks"
	countLabel.TextColor3 = THEME.TextMuted
	countLabel.TextScaled = true
	countLabel.Font = THEME.FontRegular
	countLabel.TextXAlignment = Enum.TextXAlignment.Left
	countLabel.Parent = card
	addTextConstraint(countLabel, 9, 11)

	-- Date label
	local dateLabel = Instance.new("TextLabel")
	dateLabel.Name = "Date"
	dateLabel.Size = UDim2.new(1, -140, 0, 14)
	dateLabel.Position = UDim2.new(0, 78, 0, 50)
	dateLabel.BackgroundTransparency = 1
	dateLabel.Text = ""
	dateLabel.TextColor3 = THEME.TextMuted
	dateLabel.TextScaled = true
	dateLabel.Font = THEME.FontRegular
	dateLabel.TextXAlignment = Enum.TextXAlignment.Left
	dateLabel.Parent = card
	addTextConstraint(dateLabel, 8, 10)

	-- Action button
	local actionBtn = Instance.new("TextButton")
	actionBtn.Name = "ActionBtn"
	actionBtn.Size = UDim2.new(0, 36, 0, 36)
	actionBtn.Position = UDim2.new(1, -10, 0.5, 0)
	actionBtn.AnchorPoint = Vector2.new(1, 0.5)
	actionBtn.BackgroundColor3 = THEME.Panel
	actionBtn.Text = "..."
	actionBtn.TextColor3 = THEME.TextSecondary
	actionBtn.TextScaled = true
	actionBtn.Font = THEME.FontMedium
	actionBtn.ZIndex = 3
	actionBtn.Parent = card
	addCorner(actionBtn, 6)
	addTextConstraint(actionBtn, 14, 20)

	-- Click area
	local clickArea = Instance.new("TextButton")
	clickArea.Name = "ClickArea"
	clickArea.Size = UDim2.new(1, -50, 1, 0)
	clickArea.BackgroundTransparency = 1
	clickArea.Text = ""
	clickArea.ZIndex = 1
	clickArea.Parent = card

	return card
end

-- Build: Player row (for manage menu, uses ElementBG pattern)
function ComponentBuilders.playerRow(parent, config)
	local row = Instance.new("Frame")
	row.Name = config.name or "Player_Template"
	row.Size = UDim2.new(1, 0, 0, 72)
	row.BackgroundColor3 = THEME.ElementBgColor
	row.BackgroundTransparency = THEME.ElementBgTransparency
	row.LayoutOrder = config.index or 1
	row.Parent = parent

	-- Avatar frame
	local avatarFrame = Instance.new("Frame")
	avatarFrame.Name = "Avatar"
	avatarFrame.Size = UDim2.new(0, 50, 0, 50)
	avatarFrame.Position = UDim2.new(0, 10, 0.5, 0)
	avatarFrame.AnchorPoint = Vector2.new(0, 0.5)
	avatarFrame.BackgroundColor3 = THEME.Panel
	avatarFrame.Parent = row
	addCorner(avatarFrame, 25)

	local avatarImage = Instance.new("ImageLabel")
	avatarImage.Name = "Image"
	avatarImage.Size = UDim2.new(1, 0, 1, 0)
	avatarImage.BackgroundTransparency = 1
	avatarImage.Image = ""
	avatarImage.Parent = avatarFrame
	addCorner(avatarImage, 25)

	-- Display name
	local displayName = Instance.new("TextLabel")
	displayName.Name = "DisplayName"
	displayName.Size = UDim2.new(0, 140, 0, 22)
	displayName.Position = UDim2.new(0, 68, 0, 14)
	displayName.BackgroundTransparency = 1
	displayName.Text = config.displayName or "Player Name"
	displayName.TextColor3 = THEME.TextPrimary
	displayName.TextScaled = true
	displayName.Font = THEME.FontBold
	displayName.TextXAlignment = Enum.TextXAlignment.Left
	displayName.Parent = row
	addTextConstraint(displayName, 12, 14)

	-- Username
	local username = Instance.new("TextLabel")
	username.Name = "Username"
	username.Size = UDim2.new(0, 140, 0, 18)
	username.Position = UDim2.new(0, 68, 0, 38)
	username.BackgroundTransparency = 1
	username.Text = "@" .. (config.username or "username")
	username.TextColor3 = THEME.TextMuted
	username.TextScaled = true
	username.Font = THEME.FontRegular
	username.TextXAlignment = Enum.TextXAlignment.Left
	username.Parent = row
	addTextConstraint(username, 10, 12)

	-- Toggle container
	local toggleContainer = Instance.new("Frame")
	toggleContainer.Name = "Toggles"
	toggleContainer.Size = UDim2.new(0, 160, 0, 20)
	toggleContainer.Position = UDim2.new(1, -10, 0.5, 0)
	toggleContainer.AnchorPoint = Vector2.new(1, 0.5)
	toggleContainer.BackgroundTransparency = 1
	toggleContainer.Parent = row

	-- Create toggle templates
	local toggleTypes = {"Hide", "Restrict", "Build"}
	local toggleColors = {THEME.Danger, THEME.Warning, THEME.Success}

	for i, toggleType in ipairs(toggleTypes) do
		local toggle = Instance.new("Frame")
		toggle.Name = toggleType .. "Toggle"
		toggle.Size = UDim2.new(0, 40, 0, 20)
		toggle.Position = UDim2.new(0, (i - 1) * 55, 0.5, 0)
		toggle.AnchorPoint = Vector2.new(0, 0.5)
		toggle.BackgroundColor3 = THEME.ToggleOff
		toggle.Parent = toggleContainer
		addCorner(toggle, 10)

		-- Knob
		local knob = Instance.new("Frame")
		knob.Name = "Knob"
		knob.Size = UDim2.new(0, 16, 0, 16)
		knob.Position = UDim2.new(0, 2, 0.5, 0)
		knob.AnchorPoint = Vector2.new(0, 0.5)
		knob.BackgroundColor3 = Color3.new(1, 1, 1)
		knob.Parent = toggle
		addCorner(knob, 8)

		-- Click area
		local clickArea = Instance.new("TextButton")
		clickArea.Name = "ClickArea"
		clickArea.Size = UDim2.new(1, 0, 1, 0)
		clickArea.BackgroundTransparency = 1
		clickArea.Text = ""
		clickArea.Parent = toggle
	end

	return row
end

-- Build: Popup (confirmation dialogs, uses MainBG pattern)
function ComponentBuilders.popup(parent, config)
	local popup = Instance.new("Frame")
	popup.Name = config.name or "Popup"
	popup.Size = config.size or UDim2.new(0.4, 0, 0.3, 0)
	popup.Position = UDim2.new(0.5, 0, 0.5, 0)
	popup.AnchorPoint = Vector2.new(0.5, 0.5)
	popup.BackgroundColor3 = THEME.MainBgColor
	popup.BackgroundTransparency = THEME.MainBgTransparency
	popup.Visible = false
	popup.ZIndex = 10
	popup.Parent = parent
	addStroke(popup, THEME.StrokeBlack, THEME.MainBgStroke)

	-- Title
	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Size = UDim2.new(0.9, 0, 0.2, 0)
	title.Position = UDim2.new(0.05, 0, 0.1, 0)
	title.BackgroundTransparency = 1
	title.Text = config.title or "Confirm"
	title.TextColor3 = THEME.TextWhite
	title.TextScaled = true
	title.Font = THEME.FontBold
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = popup
	addTextStroke(title, THEME.StrokeBlack, 2)

	-- Description
	if config.description then
		local desc = Instance.new("TextLabel")
		desc.Name = "Desc"
		desc.Size = UDim2.new(0.9, 0, 0.15, 0)
		desc.Position = UDim2.new(0.05, 0, 0.32, 0)
		desc.BackgroundTransparency = 1
		desc.Text = config.description
		desc.TextColor3 = THEME.TextWhite
		desc.TextScaled = true
		desc.Font = THEME.FontRegular
		desc.TextXAlignment = Enum.TextXAlignment.Left
		desc.Parent = popup
		addTextStroke(desc, THEME.StrokeBlack, 1.5)
	end

	-- Buttons
	if config.buttons then
		for i, btnConfig in ipairs(config.buttons) do
			local btn = Instance.new("TextButton")
			btn.Name = btnConfig.name or ("Button" .. i)
			btn.Size = btnConfig.size or UDim2.new(0.45, 0, 0.18, 0)
			btn.Position = btnConfig.position or UDim2.new((i-1) * 0.5 + 0.025, 0, 0.75, 0)
			btn.BackgroundColor3 = THEME.ElementBgColor
			btn.BackgroundTransparency = THEME.ElementBgTransparency
			btn.Text = btnConfig.text or "Button"
			btn.TextColor3 = THEME.TextWhite
			btn.TextScaled = true
			btn.Font = THEME.FontMedium
			btn.ZIndex = 11
			btn.Parent = popup
			addTextStroke(btn, THEME.StrokeBlack, 1.5)
		end
	end

	return popup
end

-- ============================================================================
-- MENU BUILDER
-- ============================================================================
local MenuBuilder = {}

-- Get or create DoneScreens folder
function MenuBuilder.getDoneScreensFolder()
	local folder = StarterGui:FindFirstChild("DoneScreens")
	if not folder then
		folder = Instance.new("ScreenGui")
		folder.Name = "DoneScreens"
		folder.ResetOnSpawn = false
		folder.IgnoreGuiInset = true
		folder.Parent = StarterGui
	end
	return folder
end

-- Build a menu from template
function MenuBuilder.buildFromTemplate(templateName)
	local template = MENU_TEMPLATES[templateName]
	if not template then
		warn("[MenuBuilder] Unknown template: " .. tostring(templateName))
		return nil
	end

	local folder = MenuBuilder.getDoneScreensFolder()

	-- Remove existing if present
	local existing = folder:FindFirstChild(template.name)
	if existing then
		existing:Destroy()
	end

	-- Create root frame (matches Settings structure exactly)
	local menu = Instance.new("Frame")
	menu.Name = template.name
	menu.Size = template.size
	menu.Position = UDim2.new(0.5, 0, 0.5, 0)
	menu.AnchorPoint = Vector2.new(0.5, 0.5)
	menu.BackgroundTransparency = 1
	menu.Visible = false
	menu.Parent = folder

	-- UIAspectRatioConstraint (from Settings)
	if template.aspectRatio then
		local aspect = Instance.new("UIAspectRatioConstraint")
		aspect.AspectRatio = template.aspectRatio
		aspect.Parent = menu
	end

	-- MainBG [Frame] - black background with stroke (from Settings)
	local mainBG = Instance.new("Frame")
	mainBG.Name = "MainBG"
	mainBG.Size = UDim2.new(1, 0, 1, 0)
	mainBG.Position = UDim2.new(0, 0, 0, 0)
	mainBG.BackgroundColor3 = THEME.MainBgColor
	mainBG.BackgroundTransparency = THEME.MainBgTransparency
	mainBG.Parent = menu

	addStroke(mainBG, THEME.StrokeBlack, THEME.MainBgStroke)

	-- Content [Frame] - positioned after header (from Settings: Scale(0.94, 0.76) at Scale(0.03, 0.20))
	local content = Instance.new("Frame")
	content.Name = "Content"
	content.Size = UDim2.new(0.94, 0, 0.76, 0)
	content.Position = UDim2.new(0.03, 0, 0.20, 0)
	content.BackgroundTransparency = 1
	content.Parent = menu

	-- Build header
	if template.header then
		ComponentBuilders.header(menu, template.header)
	end

	-- Track Y position for stacking components (within Content frame)
	local yPosition = 0
	local hasLabelRow = false

	-- Build components inside Content frame
	for _, comp in ipairs(template.components or {}) do
		if comp.type == "labelRow" then
			ComponentBuilders.labelRow(content, comp, yPosition)
			hasLabelRow = true
			yPosition = yPosition + 0.08
		elseif comp.type == "scrollList" then
			comp.hasLabelRow = hasLabelRow
			comp.yPosition = yPosition
			local scrollList = ComponentBuilders.scrollList(content, comp)

			-- Add template items based on menu type
			if template.name == "SaveMenu" then
				for i = 1, 3 do
					ComponentBuilders.slotCard(scrollList, { index = i, name = "Slot_" .. i })
				end
			elseif template.name == "ManageMenu" then
				ComponentBuilders.playerRow(scrollList, { index = 1, name = "Player_Template" })
			end
		elseif comp.type == "buttonRow" then
			ComponentBuilders.buttonRow(content, comp)
		elseif comp.type == "styledButtonRow" then
			ComponentBuilders.styledButtonRow(content, comp)
		elseif comp.type == "toggle" then
			comp.yPosition = yPosition
			ComponentBuilders.toggle(content, comp)
			yPosition = yPosition + 0.26
		elseif comp.type == "slider" then
			comp.yPosition = yPosition
			ComponentBuilders.slider(content, comp)
			yPosition = yPosition + 0.26
		end
	end

	-- Add standard popups for SaveMenu
	if template.name == "SaveMenu" then
		-- Switch confirmation popup
		ComponentBuilders.popup(folder, {
			name = "SwitchConfirmPopup",
			title = "Save before switching?",
			description = "Your current build will be lost if not saved.",
			buttons = {
				{ name = "SaveAndSwitch", text = "Save & Switch", color = "Success", textColor = "Background", size = UDim2.new(1, -20, 0, 32), position = UDim2.new(0, 10, 0, 75) },
				{ name = "SwitchOnly", text = "Don't Save", color = "Danger", position = UDim2.new(0, 10, 0, 112) },
				{ name = "Cancel", text = "Cancel", position = UDim2.new(0.52, 0, 0, 112) },
			},
		})

		-- Slot actions popup
		local actionsPopup = Instance.new("Frame")
		actionsPopup.Name = "SlotActionsPopup"
		actionsPopup.Size = UDim2.new(0, 140, 0, 90)
		actionsPopup.BackgroundColor3 = THEME.ContainerBg
		actionsPopup.BackgroundTransparency = 0.15
		actionsPopup.Visible = false
		actionsPopup.ZIndex = 10
		actionsPopup.Parent = menu
		addCorner(actionsPopup, 8)
		addStroke(actionsPopup, THEME.StrokeBlack, 2)

		local actionsLayout = Instance.new("UIListLayout")
		actionsLayout.Padding = UDim.new(0, 4)
		actionsLayout.Parent = actionsPopup

		local actionsPadding = Instance.new("UIPadding")
		actionsPadding.PaddingTop = UDim.new(0, 6)
		actionsPadding.PaddingBottom = UDim.new(0, 6)
		actionsPadding.PaddingLeft = UDim.new(0, 6)
		actionsPadding.PaddingRight = UDim.new(0, 6)
		actionsPadding.Parent = actionsPopup

		local renameBtn = Instance.new("TextButton")
		renameBtn.Name = "RenameBtn"
		renameBtn.Size = UDim2.new(1, 0, 0, 36)
		renameBtn.BackgroundColor3 = THEME.ContainerBg
		renameBtn.BackgroundTransparency = 0.3
		renameBtn.Text = "Rename"
		renameBtn.TextColor3 = THEME.TextPrimary
		renameBtn.TextSize = 13
		renameBtn.Font = THEME.FontMedium
		renameBtn.ZIndex = 11
		renameBtn.Parent = actionsPopup
		addCorner(renameBtn, 6)
		addStroke(renameBtn, THEME.StrokeBlack, 1)

		local deleteBtn = Instance.new("TextButton")
		deleteBtn.Name = "DeleteBtn"
		deleteBtn.Size = UDim2.new(1, 0, 0, 36)
		deleteBtn.BackgroundColor3 = THEME.Danger
		deleteBtn.Text = "Delete"
		deleteBtn.TextColor3 = THEME.TextPrimary
		deleteBtn.TextSize = 13
		deleteBtn.Font = THEME.FontMedium
		deleteBtn.ZIndex = 11
		deleteBtn.Parent = actionsPopup
		addCorner(deleteBtn, 6)
		addStroke(deleteBtn, THEME.StrokeBlack, 1)

		-- Rename popup
		ComponentBuilders.popup(folder, {
			name = "RenamePopup",
			size = UDim2.new(0, 280, 0, 120),
			title = "Rename Slot",
			buttons = {
				{ name = "ConfirmBtn", text = "Rename", color = "Success", textColor = "Background" },
				{ name = "CancelBtn", text = "Cancel", position = UDim2.new(0.52, 0, 1, -42) },
			},
		})

		-- Add input field to rename popup
		local renamePopup = folder:FindFirstChild("RenamePopup")
		if renamePopup then
			local input = Instance.new("TextBox")
			input.Name = "Input"
			input.Size = UDim2.new(1, -20, 0, 36)
			input.Position = UDim2.new(0, 10, 0, 40)
			input.BackgroundColor3 = THEME.ContainerBg
			input.BackgroundTransparency = 0.3
			input.Text = ""
			input.PlaceholderText = "Enter new name..."
			input.TextColor3 = THEME.TextPrimary
			input.PlaceholderColor3 = THEME.TextMuted
			input.TextSize = 14
			input.Font = THEME.FontRegular
			input.ClearTextOnFocus = false
			input.ZIndex = 16
			input.Parent = renamePopup
			addCorner(input, 6)
			addStroke(input, THEME.StrokeBlack, 2)
		end
	end

	ChangeHistoryService:SetWaypoint("Built " .. template.name .. " menu")

	return menu
end

-- Build all standard menus
function MenuBuilder.buildAllMenus()
	local menus = {}
	for name, _ in pairs(MENU_TEMPLATES) do
		if name ~= "Empty" then
			menus[name] = MenuBuilder.buildFromTemplate(name)
		end
	end
	return menus
end

-- ============================================================================
-- PLUGIN UI
-- ============================================================================
local function createPluginUI(plugin)
	local toolbar = plugin:CreateToolbar("Menu Builder")
	local button = toolbar:CreateButton(
		"Menu Builder",
		"Build configurable menus for SceneUI",
		"rbxassetid://6031280882"
	)

	local widgetInfo = DockWidgetPluginGuiInfo.new(
		Enum.InitialDockState.Float,
		false,
		false,
		300,
		400,
		250,
		300
	)

	local widget = plugin:CreateDockWidgetPluginGui("MenuBuilderWidget", widgetInfo)
	widget.Title = "Menu Builder"

	-- Main container
	local container = Instance.new("Frame")
	container.Size = UDim2.new(1, 0, 1, 0)
	container.BackgroundColor3 = Color3.fromRGB(40, 40, 50)
	container.BorderSizePixel = 0
	container.Parent = widget

	-- Title
	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -20, 0, 30)
	title.Position = UDim2.new(0, 10, 0, 10)
	title.BackgroundTransparency = 1
	title.Text = "Menu Builder"
	title.TextColor3 = Color3.new(1, 1, 1)
	title.TextSize = 18
	title.Font = Enum.Font.GothamBold
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = container

	-- Description
	local desc = Instance.new("TextLabel")
	desc.Size = UDim2.new(1, -20, 0, 40)
	desc.Position = UDim2.new(0, 10, 0, 40)
	desc.BackgroundTransparency = 1
	desc.Text = "Build menus for use with SceneUI. Menus are created in StarterGui/DoneScreens."
	desc.TextColor3 = Color3.fromRGB(180, 180, 190)
	desc.TextSize = 12
	desc.Font = Enum.Font.Gotham
	desc.TextWrapped = true
	desc.TextXAlignment = Enum.TextXAlignment.Left
	desc.TextYAlignment = Enum.TextYAlignment.Top
	desc.Parent = container

	-- Template buttons
	local yPos = 90
	for name, _ in pairs(MENU_TEMPLATES) do
		if name ~= "Empty" then
			local btn = Instance.new("TextButton")
			btn.Size = UDim2.new(1, -20, 0, 36)
			btn.Position = UDim2.new(0, 10, 0, yPos)
			btn.BackgroundColor3 = Color3.fromRGB(60, 60, 80)
			btn.Text = "Build " .. name
			btn.TextColor3 = Color3.new(1, 1, 1)
			btn.TextSize = 14
			btn.Font = Enum.Font.GothamMedium
			btn.Parent = container

			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0, 6)
			corner.Parent = btn

			btn.MouseButton1Click:Connect(function()
				local menu = MenuBuilder.buildFromTemplate(name)
				if menu then
					Selection:Set({menu})
					print("[MenuBuilder] Built " .. name .. " in StarterGui/DoneScreens")
				end
			end)

			yPos = yPos + 44
		end
	end

	-- Build All button
	local buildAllBtn = Instance.new("TextButton")
	buildAllBtn.Size = UDim2.new(1, -20, 0, 40)
	buildAllBtn.Position = UDim2.new(0, 10, 0, yPos + 10)
	buildAllBtn.BackgroundColor3 = THEME.Primary
	buildAllBtn.Text = "Build All Menus"
	buildAllBtn.TextColor3 = Color3.new(1, 1, 1)
	buildAllBtn.TextSize = 15
	buildAllBtn.Font = Enum.Font.GothamBold
	buildAllBtn.Parent = container

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = buildAllBtn

	buildAllBtn.MouseButton1Click:Connect(function()
		local menus = MenuBuilder.buildAllMenus()
		local count = 0
		for _ in pairs(menus) do count = count + 1 end
		print("[MenuBuilder] Built " .. count .. " menus in StarterGui/DoneScreens")
	end)

	-- Status label
	local status = Instance.new("TextLabel")
	status.Size = UDim2.new(1, -20, 0, 60)
	status.Position = UDim2.new(0, 10, 1, -70)
	status.BackgroundTransparency = 1
	status.Text = "Tip: After building, the menu appears in StarterGui/DoneScreens. Use SceneUI.clone() to load it in your menu script."
	status.TextColor3 = Color3.fromRGB(140, 140, 150)
	status.TextSize = 11
	status.Font = Enum.Font.Gotham
	status.TextWrapped = true
	status.TextXAlignment = Enum.TextXAlignment.Left
	status.TextYAlignment = Enum.TextYAlignment.Top
	status.Parent = container

	button.Click:Connect(function()
		widget.Enabled = not widget.Enabled
	end)

	return widget
end

-- ============================================================================
-- PLUGIN INITIALIZATION
-- ============================================================================
if plugin then
	createPluginUI(plugin)
	print("[MenuBuilderPlugin] Loaded! Click 'Menu Builder' in Plugins tab.")
else
	-- Running in non-plugin context (for testing)
	return MenuBuilder
end
