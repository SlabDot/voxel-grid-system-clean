--[[
	SettingsBuilder Plugin

	Creates a responsive Settings UI in StarterGui/DoneScreens folder.
	Features:
	- Sliders for volume controls (Music, Sound Effects)
	- Toggles for VFX/quality settings (VFX, Low Quality Mode)
	- Scale-based responsive sizing
	- Configurable settings

	Usage:
	1. Open in Roblox Studio
	2. Click "Build Settings" in the plugin toolbar
	3. Menu appears in StarterGui/DoneScreens/Settings
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local StarterGui = game:GetService("StarterGui")

-- ============================================================================
-- EMBEDDED PLUGIN HELPERS (inlined for standalone plugin)
-- ============================================================================
local Helpers = {}
Helpers.MenuPresets = {
	medium = { width = 0.35, height = 0.45, aspect = 1.05 },
}
Helpers.Radius = { None = 0, SM = 4, MD = 8, LG = 12, XL = 16, Full = 9999 }
Helpers.Stroke = { Thin = 1, Default = 2, Medium = 3, Thick = 5, HeaderText = 2.5, TitleText = 3.5 }
Helpers.Typography = {
	FontFamily = { Default = Enum.Font.Gotham, Medium = Enum.Font.GothamMedium, Bold = Enum.Font.GothamBold, Black = Enum.Font.GothamBlack },
}
Helpers.Colors = {
	Background = Color3.fromRGB(20, 20, 25), Panel = Color3.fromRGB(35, 35, 45),
	MainBg = Color3.fromRGB(0, 0, 0), MainBgTransparency = 0.65,
	ElementBg = Color3.fromRGB(0, 0, 0), ElementBgTransparency = 0.5,
	SlotBg = Color3.fromRGB(35, 35, 45), Primary = Color3.fromRGB(99, 102, 241),
	Success = Color3.fromRGB(34, 197, 94), Danger = Color3.fromRGB(239, 68, 68),
	TextPrimary = Color3.fromRGB(255, 255, 255), TextSecondary = Color3.fromRGB(180, 180, 190),
	TextMuted = Color3.fromRGB(120, 120, 135), StrokeBlack = Color3.fromRGB(0, 0, 0),
}
Helpers.HeaderGradients = {
	Settings = { Color1 = Color3.fromRGB(138, 43, 226), Color2 = Color3.fromRGB(90, 20, 150) },
}
Helpers.Assets = {
	CloseButton = "rbxassetid://92829368191485", StarIcon = "rbxassetid://107365270394884",
	SmallButton = "rbxassetid://119601912436648", NegButton = "rbxassetid://72687599363780",
}

function Helpers.addCorner(parent, radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius or Helpers.Radius.MD)
	corner.Parent = parent
	return corner
end

function Helpers.addStroke(parent, color, thickness)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color or Helpers.Colors.StrokeBlack
	stroke.Thickness = thickness or Helpers.Stroke.Default
	stroke.Parent = parent
	return stroke
end

function Helpers.addTextStroke(parent, thickness)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Helpers.Colors.StrokeBlack
	stroke.Thickness = thickness or Helpers.Stroke.Default
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.Parent = parent
	return stroke
end

function Helpers.addGradient(parent, color1, color2, rotation)
	local gradient = Instance.new("UIGradient")
	if color1 and color2 then
		gradient.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, color1), ColorSequenceKeypoint.new(1, color2) })
	end
	gradient.Rotation = rotation or 90
	gradient.Parent = parent
	return gradient
end

function Helpers.addListLayout(parent, paddingScale, direction)
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(paddingScale or 0.02, 0)
	layout.FillDirection = direction or Enum.FillDirection.Vertical
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = parent
	return layout
end

function Helpers.addAspectRatio(parent, ratio)
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = ratio or 1
	aspect.Parent = parent
	return aspect
end

function Helpers.addScalePadding(parent, scale)
	scale = scale or 0.02
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(scale, 0)
	padding.PaddingBottom = UDim.new(scale, 0)
	padding.PaddingLeft = UDim.new(scale, 0)
	padding.PaddingRight = UDim.new(scale, 0)
	padding.Parent = parent
	return padding
end

function Helpers.createMenuRoot(parent, name, preset)
	preset = preset or Helpers.MenuPresets.medium
	local menu = Instance.new("Frame")
	menu.Name = name
	menu.Size = UDim2.new(preset.width, 0, preset.height, 0)
	menu.Position = UDim2.new(0.5, 0, 0.45, 0)
	menu.AnchorPoint = Vector2.new(0.5, 0.5)
	menu.BackgroundTransparency = 1
	menu.Visible = false
	menu.Parent = parent
	Helpers.addAspectRatio(menu, preset.aspect)
	return menu
end

function Helpers.createMainBG(parent, heightScale)
	local mainBG = Instance.new("Frame")
	mainBG.Name = "MainBG"
	mainBG.Size = UDim2.new(1, 0, heightScale or 1.15, 0)
	mainBG.Position = UDim2.new(0, 0, 0, 0)
	mainBG.BackgroundColor3 = Helpers.Colors.MainBg
	mainBG.BackgroundTransparency = Helpers.Colors.MainBgTransparency
	mainBG.Parent = parent
	Helpers.addStroke(mainBG, Helpers.Colors.StrokeBlack, Helpers.Stroke.Thick)
	return mainBG
end

function Helpers.createHeader(parent, title, gradientColors, icon, aspectRatio)
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0.12, 0)
	header.Position = UDim2.new(0, 0, 0, 0)
	header.BackgroundTransparency = 1
	header.Parent = parent
	Helpers.addAspectRatio(header, aspectRatio or 10)

	local headerBG = Instance.new("Frame")
	headerBG.Name = "HeaderBG"
	headerBG.Size = UDim2.new(1, 0, 1, 0)
	headerBG.BackgroundColor3 = Color3.new(1, 1, 1)
	headerBG.Parent = header
	if gradientColors then Helpers.addGradient(headerBG, gradientColors.Color1, gradientColors.Color2) end
	Helpers.addStroke(headerBG, Helpers.Colors.StrokeBlack, Helpers.Stroke.Thick)

	if icon then
		local iconLabel = Instance.new("ImageLabel")
		iconLabel.Name = "Icon"
		iconLabel.Size = UDim2.new(0.08, 0, 0.62, 0)
		iconLabel.Position = UDim2.new(0.03, 0, 0.19, 0)
		iconLabel.BackgroundTransparency = 1
		iconLabel.Image = icon
		iconLabel.Parent = header
	end

	local headerTxT = Instance.new("Frame")
	headerTxT.Name = "HeaderTxT"
	headerTxT.Size = UDim2.new(0.50, 0, 0.71, 0)
	headerTxT.Position = UDim2.new(icon and 0.13 or 0.04, 0, 0.16, 0)
	headerTxT.BackgroundTransparency = 1
	headerTxT.Parent = header

	local titleTxt = Instance.new("TextLabel")
	titleTxt.Name = "TxT"
	titleTxt.Size = UDim2.new(1, 0, 0.95, 0)
	titleTxt.BackgroundTransparency = 1
	titleTxt.Text = title
	titleTxt.TextColor3 = Helpers.Colors.TextPrimary
	titleTxt.TextScaled = true
	titleTxt.Font = Helpers.Typography.FontFamily.Black
	titleTxt.TextXAlignment = Enum.TextXAlignment.Left
	titleTxt.Parent = headerTxT
	Helpers.addTextStroke(titleTxt, Helpers.Stroke.HeaderText)

	local closeBtn = Instance.new("ImageButton")
	closeBtn.Name = "CloseButton"
	closeBtn.Size = UDim2.new(0.09, 0, 0.67, 0)
	closeBtn.Position = UDim2.new(0.93, 0, 0.5, 0)
	closeBtn.AnchorPoint = Vector2.new(0.5, 0.5)
	closeBtn.BackgroundTransparency = 1
	closeBtn.Parent = header

	local xText = Instance.new("TextLabel")
	xText.Name = "X"
	xText.Size = UDim2.new(0.52, 0, 0.85, 0)
	xText.Position = UDim2.new(0.25, 0, 0.07, 0)
	xText.BackgroundTransparency = 1
	xText.Text = "X"
	xText.TextColor3 = Helpers.Colors.TextPrimary
	xText.TextScaled = true
	xText.Font = Helpers.Typography.FontFamily.Black
	xText.Parent = closeBtn
	Helpers.addTextStroke(xText, Helpers.Stroke.TitleText)

	local closeBtnBg = Instance.new("ImageLabel")
	closeBtnBg.Name = "CloseButtonBG"
	closeBtnBg.Size = UDim2.new(1, 0, 1, 0)
	closeBtnBg.BackgroundTransparency = 1
	closeBtnBg.Image = Helpers.Assets.CloseButton
	closeBtnBg.Parent = closeBtn

	return header, headerBG, closeBtn
end

local Colors = Helpers.Colors
local Radius = Helpers.Radius
local Assets = Helpers.Assets
local Gradients = Helpers.HeaderGradients

-- ============================================================================
-- CONFIGURATION
-- ============================================================================
local CONFIG = {
	MenuPreset = { width = 0.38, height = 0.58, aspect = 1.05 },

	-- Settings configuration
	SETTINGS = {
		{
			id = "musicVolume",
			name = "Music",
			type = "slider",
			default = 100,
			description = "Background music volume",
		},
		{
			id = "sfxVolume",
			name = "Sound Effects",
			type = "slider",
			default = 100,
			description = "Game sound effects volume",
		},
		{
			id = "vfxEnabled",
			name = "VFX",
			type = "toggle",
			default = true,
			description = "Visual effects and particles",
		},
		{
			id = "lowQualityMode",
			name = "Low Quality Mode",
			type = "toggle",
			default = false,
			description = "Reduce graphics for performance",
		},
	},
}

-- ============================================================================
-- SETTING BUILDERS
-- ============================================================================
local function createSlider(parent, config, layoutOrder)
	local container = Instance.new("Frame")
	container.Name = config.id .. "_Container"
	container.Size = UDim2.new(1, 0, 0.18, 0)
	container.BackgroundTransparency = 1
	container.LayoutOrder = layoutOrder
	container.Parent = parent

	-- Header
	local headerTxT = Instance.new("Frame")
	headerTxT.Name = "HeaderTxT"
	headerTxT.Size = UDim2.new(0.65, 0, 0.30, 0)
	headerTxT.Position = UDim2.new(0.05, 0, 0.05, 0)
	headerTxT.BackgroundTransparency = 1
	headerTxT.Parent = container

	local headerText = Instance.new("TextLabel")
	headerText.Name = "TxT"
	headerText.Size = UDim2.new(1, 0, 1, 0)
	headerText.BackgroundTransparency = 1
	headerText.Text = config.name
	headerText.TextColor3 = Colors.TextPrimary
	headerText.TextScaled = true
	headerText.Font = Enum.Font.GothamBold
	headerText.TextXAlignment = Enum.TextXAlignment.Left
	headerText.Parent = headerTxT

	Helpers.addTextStroke(headerText, 1.5)

	-- Description
	local descText = Instance.new("TextLabel")
	descText.Name = "Description"
	descText.Size = UDim2.new(0.65, 0, 0.22, 0)
	descText.Position = UDim2.new(0.05, 0, 0.38, 0)
	descText.BackgroundTransparency = 1
	descText.Text = config.description
	descText.TextColor3 = Colors.TextMuted
	descText.TextScaled = true
	descText.Font = Enum.Font.Gotham
	descText.TextXAlignment = Enum.TextXAlignment.Left
	descText.Parent = container

	Helpers.addTextStroke(descText, 1)

	-- Slider container
	local sliderContainer = Instance.new("Frame")
	sliderContainer.Name = "Slider"
	sliderContainer.Size = UDim2.new(0.90, 0, 0.25, 0)
	sliderContainer.Position = UDim2.new(0.05, 0, 0.68, 0)
	sliderContainer.BackgroundTransparency = 1
	sliderContainer.Parent = container

	-- Slider background (track)
	local sliderBG = Instance.new("Frame")
	sliderBG.Name = "SliderBG"
	sliderBG.Size = UDim2.new(1, 0, 0.35, 0)
	sliderBG.Position = UDim2.new(0, 0, 0.5, 0)
	sliderBG.AnchorPoint = Vector2.new(0, 0.5)
	sliderBG.BackgroundColor3 = Colors.SlotBg
	sliderBG.Parent = sliderContainer

	Helpers.addCorner(sliderBG, Radius.Full)

	-- Slider knob
	local sliderKnob = Instance.new("Frame")
	sliderKnob.Name = "Knob"
	sliderKnob.Size = UDim2.new(0.25, 0, 1, 0)
	sliderKnob.Position = UDim2.new(0.75, 0, 0, 0)  -- Default at 100%
	sliderKnob.BackgroundColor3 = Colors.TextPrimary
	sliderKnob.Parent = sliderBG

	Helpers.addCorner(sliderKnob, Radius.Full)
	Helpers.addStroke(sliderKnob, Colors.StrokeBlack, 2)
	Helpers.addAspectRatio(sliderKnob, 1)

	return container
end

local function createToggle(parent, config, layoutOrder)
	local container = Instance.new("Frame")
	container.Name = config.id .. "_Container"
	container.Size = UDim2.new(1, 0, 0.18, 0)
	container.BackgroundTransparency = 1
	container.LayoutOrder = layoutOrder
	container.Parent = parent

	-- Header
	local headerTxT = Instance.new("Frame")
	headerTxT.Name = "HeaderTxT"
	headerTxT.Size = UDim2.new(0.65, 0, 0.30, 0)
	headerTxT.Position = UDim2.new(0.05, 0, 0.05, 0)
	headerTxT.BackgroundTransparency = 1
	headerTxT.Parent = container

	local headerText = Instance.new("TextLabel")
	headerText.Name = "TxT"
	headerText.Size = UDim2.new(1, 0, 1, 0)
	headerText.BackgroundTransparency = 1
	headerText.Text = config.name
	headerText.TextColor3 = Colors.TextPrimary
	headerText.TextScaled = true
	headerText.Font = Enum.Font.GothamBold
	headerText.TextXAlignment = Enum.TextXAlignment.Left
	headerText.Parent = headerTxT

	Helpers.addTextStroke(headerText, 1.5)

	-- Description
	local descText = Instance.new("TextLabel")
	descText.Name = "Description"
	descText.Size = UDim2.new(0.65, 0, 0.22, 0)
	descText.Position = UDim2.new(0.05, 0, 0.38, 0)
	descText.BackgroundTransparency = 1
	descText.Text = config.description
	descText.TextColor3 = Colors.TextMuted
	descText.TextScaled = true
	descText.Font = Enum.Font.Gotham
	descText.TextXAlignment = Enum.TextXAlignment.Left
	descText.Parent = container

	Helpers.addTextStroke(descText, 1)

	-- Toggle button
	local toggleButton = Instance.new("ImageButton")
	toggleButton.Name = config.default and "OnButton" or "OffButton"
	toggleButton.Size = UDim2.new(0.18, 0, 0.42, 0)
	toggleButton.Position = UDim2.new(0.77, 0, 0.52, 0)
	toggleButton.AnchorPoint = Vector2.new(0.5, 0.5)
	toggleButton.BackgroundTransparency = 1
	toggleButton.Image = config.default and Assets.SmallButton or Assets.NegButton
	toggleButton.Parent = container

	Helpers.addAspectRatio(toggleButton, 2.5)

	-- Toggle text
	local toggleText = Instance.new("TextLabel")
	toggleText.Name = "TxT"
	toggleText.Size = UDim2.new(0.70, 0, 0.60, 0)
	toggleText.Position = UDim2.new(0.5, 0, 0.5, 0)
	toggleText.AnchorPoint = Vector2.new(0.5, 0.5)
	toggleText.BackgroundTransparency = 1
	toggleText.Text = config.default and "ON" or "OFF"
	toggleText.TextColor3 = Colors.TextPrimary
	toggleText.Font = Enum.Font.GothamBold
	toggleText.TextScaled = true
	toggleText.Parent = toggleButton

	Helpers.addTextStroke(toggleText, 2)

	-- Button image overlay
	local buttonImage = Instance.new("ImageLabel")
	buttonImage.Name = config.default and "SmallButton" or "NegButton"
	buttonImage.Size = UDim2.new(1, 0, 1, 0)
	buttonImage.BackgroundTransparency = 1
	buttonImage.Image = config.default and Assets.SmallButton or Assets.NegButton
	buttonImage.Parent = toggleButton

	return container
end

-- ============================================================================
-- BUILD SETTINGS MENU
-- ============================================================================
local function buildSettings()
	-- Get or create DoneScreens folder
	local doneScreens = StarterGui:FindFirstChild("DoneScreens")
	if not doneScreens then
		doneScreens = Instance.new("Folder")
		doneScreens.Name = "DoneScreens"
		doneScreens.Parent = StarterGui
	end

	-- Remove existing
	local existing = doneScreens:FindFirstChild("Settings")
	if existing then
		existing:Destroy()
	end

	-- Root frame
	local settings = Helpers.createMenuRoot(doneScreens, "Settings", CONFIG.MenuPreset)

	-- Main background
	local mainBG = Helpers.createMainBG(settings, 1.0)
	Helpers.addCorner(mainBG, Radius.LG)

	-- Header
	Helpers.createHeader(settings, "Settings", Gradients.Settings, Assets.StarIcon, 11.5)

	-- Content
	local content = Instance.new("Frame")
	content.Name = "Content"
	content.Size = UDim2.new(0.94, 0, 0.82, 0)
	content.Position = UDim2.new(0.03, 0, 0.15, 0)
	content.BackgroundColor3 = Colors.ElementBg
	content.BackgroundTransparency = Colors.ElementBgTransparency
	content.Parent = settings

	Helpers.addCorner(content, Radius.MD)
	Helpers.addScalePadding(content, 0.03)
	Helpers.addListLayout(content, 0.02)

	-- Create settings
	for i, config in ipairs(CONFIG.SETTINGS) do
		if config.type == "slider" then
			createSlider(content, config, i)
		elseif config.type == "toggle" then
			createToggle(content, config, i)
		end
	end

	ChangeHistoryService:SetWaypoint("Built Settings")

	print("[SettingsBuilder] Created responsive Settings in StarterGui/DoneScreens")
	print("[SettingsBuilder] Settings configuration:")
	for _, config in ipairs(CONFIG.SETTINGS) do
		print(string.format("  - %s (%s): %s - Default: %s",
			config.id, config.type, config.name, tostring(config.default)))
	end

	return settings
end

-- ============================================================================
-- PLUGIN SETUP
-- ============================================================================
local toolbar = plugin:CreateToolbar("Menu Builders")
local buildButton = toolbar:CreateButton(
	"Build Settings",
	"Create responsive Settings in DoneScreens",
	"rbxassetid://6031280882"
)

buildButton.Click:Connect(function()
	buildSettings()
end)

print("[SettingsBuilder] Plugin loaded - Click 'Build Settings' to generate")
