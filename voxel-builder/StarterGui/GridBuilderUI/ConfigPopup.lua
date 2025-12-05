--[[
	ConfigPopup - Color/Material configuration popup
	Positioned on the right side of screen
	Uses UIFramework for consistent styling
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UIFramework = require(ReplicatedStorage.UIFramework.UIFramework)
local MenuManager = UIFramework.MenuManager
local Colors = UIFramework.Colors  -- Use UIFramework theme colors
local UIState = require(script.Parent.UIState)

local ConfigPopup = {}

-- State
local selectedColorIndex = nil
local selectedMaterialIndex = nil
local defaultColorIndex = 1  -- First color is default
local defaultMaterialIndex = 1  -- First material is default

-- ============================================================================
-- HELPERS
-- ============================================================================
-- Get colors list (single source of truth)
local function getColorsList()
	local colors = {}
	local BuildingConfig = ReplicatedStorage:FindFirstChild("BuildingConfig")
	if BuildingConfig then
		local ColorsModule = BuildingConfig:FindFirstChild("Colors")
		if ColorsModule then
			local success, result = pcall(function() return require(ColorsModule) end)
			if success and result then
				colors = result
			end
		end
	end

	-- Fallback colors if module not found (matching BuildingConfig structure)
	if #colors == 0 then
		colors = {
			{id = "white", name = "White", color = Color3.fromRGB(255, 255, 255)},
			{id = "lightgray", name = "Light Gray", color = Color3.fromRGB(200, 200, 200)},
			{id = "gray", name = "Gray", color = Color3.fromRGB(128, 128, 128)},
			{id = "darkgray", name = "Dark Gray", color = Color3.fromRGB(64, 64, 64)},
			{id = "black", name = "Black", color = Color3.fromRGB(20, 20, 20)},
			{id = "red", name = "Red", color = Color3.fromRGB(220, 50, 50)},
			{id = "green", name = "Green", color = Color3.fromRGB(50, 220, 50)},
			{id = "blue", name = "Blue", color = Color3.fromRGB(50, 50, 220)},
		}
	end

	return colors
end

-- Get materials list (single source of truth)
local function getMaterialsList()
	return {
		{id = "Plastic", name = "Plastic"},
		{id = "Wood", name = "Wood"},
		{id = "Slate", name = "Slate"},
		{id = "Concrete", name = "Concrete"},
		{id = "Metal", name = "Metal"},
		{id = "Brick", name = "Brick"},
		{id = "Grass", name = "Grass"},
		{id = "Sand", name = "Sand"},
		{id = "Fabric", name = "Fabric"},
		{id = "SmoothPlastic", name = "SmoothPlastic"},
		{id = "WoodPlanks", name = "WoodPlanks"},
		{id = "Glass", name = "Glass"},
		{id = "Marble", name = "Marble"},
		{id = "Granite", name = "Granite"},
		{id = "Cobblestone", name = "Cobblestone"},
		{id = "Neon", name = "Neon"},
		{id = "Ice", name = "Ice"},
		{id = "Foil", name = "Foil"},
	}
end

local function clearContent()
	local ui = UIState.ui
	for _, child in ipairs(ui.configContent:GetChildren()) do
		if child:IsA("TextButton") or child:IsA("TextLabel") or child:IsA("Frame") then
			child:Destroy()
		end
	end
end

local function updateColorSelection(index)
	local ui = UIState.ui
	selectedColorIndex = index

	-- Update all color buttons with VISIBLE highlighting
	for _, child in ipairs(ui.configContent:GetChildren()) do
		if child:IsA("TextButton") and child.Name:match("^Color_") then
			local btnIndex = tonumber(child.Name:match("Color_(%d+)"))
			local stroke = child:FindFirstChildOfClass("UIStroke")
			if stroke then
				if btnIndex == index then
					-- SELECTED: Bright cyan/blue, very thick stroke, VERY visible
					stroke.Color = Color3.fromRGB(0, 200, 255)
					stroke.Thickness = 6
					stroke.Transparency = 0
				else
					-- UNSELECTED: Subtle border
					stroke.Color = Colors.SlotBorder
					stroke.Thickness = 2
					stroke.Transparency = 0.5
				end
			end
		end
	end
end

local function updateMaterialSelection(index)
	local ui = UIState.ui
	selectedMaterialIndex = index

	-- Update all material buttons with VISIBLE highlighting
	for _, child in ipairs(ui.configContent:GetChildren()) do
		if child:IsA("TextButton") and child.Name:match("^Material_") then
			local btnIndex = tonumber(child.Name:match("Material_(%d+)"))
			local stroke = child:FindFirstChildOfClass("UIStroke")
			if stroke then
				if btnIndex == index then
					-- SELECTED: Bright white, thick stroke
					stroke.Color = Color3.fromRGB(255, 255, 255)
					stroke.Thickness = 5
					stroke.Transparency = 0
				else
					-- UNSELECTED: Subtle border
					stroke.Color = Colors.SlotBorder
					stroke.Thickness = 1
					stroke.Transparency = 0.5
				end
			end
		end
	end
end

local function createColorButton(colorData, index, isDefault)
	local ui = UIState.ui
	local btn = Instance.new("TextButton")
	btn.Name = "Color_" .. index
	btn.Size = UDim2.new(1, 0, 1, 0)
	btn.BackgroundColor3 = colorData.color
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = false
	btn.Text = ""
	btn.ZIndex = 102
	btn.Parent = ui.configContent
	UIFramework.addCorner(btn, 6)

	-- Add stroke for selection (starts subtle)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Colors.SlotBorder
	stroke.Thickness = 2
	stroke.Transparency = 0.5
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border  -- Render on border, more visible
	stroke.Parent = btn

	-- Default indicator (small "D" badge)
	if isDefault then
		local badge = Instance.new("TextLabel")
		badge.Name = "DefaultBadge"
		badge.Size = UDim2.new(0, 14, 0, 14)
		badge.Position = UDim2.new(1, -2, 0, 2)
		badge.AnchorPoint = Vector2.new(1, 0)
		badge.BackgroundColor3 = Colors.Panel
		badge.Text = "D"
		badge.TextColor3 = Colors.TextSecondary
		badge.TextSize = 9
		badge.Font = Enum.Font.GothamBold
		badge.Parent = btn
		UIFramework.addCorner(badge, 4)
	end

	btn.MouseButton1Click:Connect(function()
		updateColorSelection(index)
		-- Apply color to block
		local block = UIState.state.configTarget
		if block then
			ConfigPopup.applyColor(block, colorData)
		end
	end)

	return btn
end

local function createMaterialButton(matData, index, isDefault)
	local ui = UIState.ui
	local btn = Instance.new("TextButton")
	btn.Name = "Material_" .. index
	btn.Size = UDim2.new(1, 0, 1, 0)
	btn.BackgroundColor3 = Colors.SlotBg
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = false
	btn.Text = matData.name:sub(1, 3)
	btn.TextColor3 = Colors.TextSecondary
	btn.TextSize = 10
	btn.Font = Enum.Font.GothamBold
	btn.ZIndex = 102
	btn.Parent = ui.configContent
	UIFramework.addCorner(btn, 6)

	-- Add stroke for selection (starts subtle)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Colors.SlotBorder
	stroke.Thickness = 1
	stroke.Transparency = 0.5
	stroke.Parent = btn

	-- Default indicator
	if isDefault then
		local badge = Instance.new("TextLabel")
		badge.Name = "DefaultBadge"
		badge.Size = UDim2.new(0, 14, 0, 14)
		badge.Position = UDim2.new(1, -2, 0, 2)
		badge.AnchorPoint = Vector2.new(1, 0)
		badge.BackgroundColor3 = Colors.Panel
		badge.Text = "D"
		badge.TextColor3 = Colors.TextSecondary
		badge.TextSize = 9
		badge.Font = Enum.Font.GothamBold
		badge.Parent = btn
		UIFramework.addCorner(badge, 4)
	end

	btn.MouseButton1Click:Connect(function()
		updateMaterialSelection(index)
		-- Apply material to block
		local block = UIState.state.configTarget
		if block then
			ConfigPopup.applyMaterial(block, matData)
		end
	end)

	return btn
end

-- Use UIFramework's 3D preview system
local previewConnections = {}
local function create3DPreview(template, parent)
	-- Clean up existing preview
	UIFramework.Preview3D.cleanupConnections(previewConnections)

	for _, child in ipairs(parent:GetChildren()) do
		if child:IsA("ViewportFrame") then
			child:Destroy()
		end
	end

	if not template then return end

	-- Create 3D preview with connection tracking
	UIFramework.create3DPreview(template, parent, UDim2.new(1, 0, 1, 0), previewConnections)
end

-- ============================================================================
-- CREATE
-- ============================================================================
function ConfigPopup.create()
	local ui = UIState.ui

	-- Main popup frame - RIGHT SIDE, MUCH BIGGER
	local popup = Instance.new("Frame")
	popup.Name = "ConfigPopup"
	popup.Size = UDim2.new(0, 550, 0, 680)
	popup.Position = UDim2.new(1, -12, 0.5, 0)
	popup.AnchorPoint = Vector2.new(1, 0.5)
	popup.BackgroundColor3 = Colors.Background
	popup.BackgroundTransparency = 0.05
	popup.ZIndex = 100  -- High ZIndex to appear above other UI
	popup.Visible = false
	popup.Parent = ui.screenGui
	UIFramework.addCorner(popup, 12)
	UIFramework.addStroke(popup, Colors.SlotBorder, 2)

	ui.configPopup = popup
	UIFramework.registerComponent("ConfigPopup", popup)

	-- Header (smaller)
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, -16, 0, 50)
	header.Position = UDim2.new(0, 8, 0, 8)
	header.BackgroundTransparency = 1
	header.ZIndex = 101
	header.Parent = popup

	-- 3D Preview icon (left side)
	local iconFrame = Instance.new("Frame")
	iconFrame.Name = "IconFrame"
	iconFrame.Size = UDim2.new(0, 44, 0, 44)
	iconFrame.Position = UDim2.new(0, 0, 0.5, 0)
	iconFrame.AnchorPoint = Vector2.new(0, 0.5)
	iconFrame.BackgroundColor3 = Colors.Panel
	iconFrame.ZIndex = 102
	iconFrame.Parent = header
	UIFramework.addCorner(iconFrame, 8)
	ui.configIconFrame = iconFrame

	-- Title & Block name (right of icon)
	local titleLabel = Instance.new("TextLabel")
	titleLabel.Name = "Title"
	titleLabel.Size = UDim2.new(1, -90, 0, 18)
	titleLabel.Position = UDim2.new(0, 52, 0, 4)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Text = "Configure"
	titleLabel.TextColor3 = Colors.TextPrimary
	titleLabel.TextSize = 14
	titleLabel.Font = Enum.Font.GothamBold
	titleLabel.TextXAlignment = Enum.TextXAlignment.Left
	titleLabel.ZIndex = 102
	titleLabel.Parent = header

	local blockNameLabel = Instance.new("TextLabel")
	blockNameLabel.Name = "BlockName"
	blockNameLabel.Size = UDim2.new(1, -90, 0, 14)
	blockNameLabel.Position = UDim2.new(0, 52, 0, 24)
	blockNameLabel.BackgroundTransparency = 1
	blockNameLabel.Text = "Block Name"
	blockNameLabel.TextColor3 = Colors.TextSecondary
	blockNameLabel.TextSize = 11
	blockNameLabel.Font = Enum.Font.Gotham
	blockNameLabel.TextXAlignment = Enum.TextXAlignment.Left
	blockNameLabel.ZIndex = 102
	blockNameLabel.Parent = header
	ui.configBlockName = blockNameLabel

	-- Close button (top right)
	local closeBtn = Instance.new("TextButton")
	closeBtn.Name = "CloseBtn"
	closeBtn.Size = UDim2.new(0, 28, 0, 28)
	closeBtn.Position = UDim2.new(1, 0, 0, 0)
	closeBtn.AnchorPoint = Vector2.new(1, 0)
	closeBtn.BackgroundColor3 = Colors.SlotBg
	closeBtn.Text = "X"
	closeBtn.TextColor3 = Colors.TextSecondary
	closeBtn.TextSize = 14
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.ZIndex = 102
	closeBtn.Parent = header
	UIFramework.addCorner(closeBtn, 6)
	closeBtn.MouseButton1Click:Connect(function()
		ConfigPopup.close()
	end)

	-- Tab container (Color | Reset | Material)
	local tabContainer = Instance.new("Frame")
	tabContainer.Name = "Tabs"
	tabContainer.Size = UDim2.new(1, -16, 0, 32)
	tabContainer.Position = UDim2.new(0, 8, 0, 64)
	tabContainer.BackgroundTransparency = 1
	tabContainer.ZIndex = 101
	tabContainer.Parent = popup

	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0, 4)
	tabLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	tabLayout.Parent = tabContainer

	-- Color tab
	local colorTab = Instance.new("TextButton")
	colorTab.Name = "ColorTab"
	colorTab.Size = UDim2.new(0, 70, 1, 0)
	colorTab.BackgroundColor3 = Color3.fromRGB(251, 191, 36)  -- Yellow/warning
	colorTab.Text = "Color"
	colorTab.TextColor3 = Color3.fromRGB(30, 30, 35)
	colorTab.TextSize = 11
	colorTab.Font = Enum.Font.GothamBold
	colorTab.LayoutOrder = 1
	colorTab.ZIndex = 102
	colorTab.Parent = tabContainer
	UIFramework.addCorner(colorTab, 6)
	colorTab.MouseButton1Click:Connect(function()
		ConfigPopup.selectTab("color")
	end)
	ui.colorTab = colorTab

	-- Reset button (MIDDLE)
	local resetBtn = Instance.new("TextButton")
	resetBtn.Name = "ResetBtn"
	resetBtn.Size = UDim2.new(0, 32, 1, 0)
	resetBtn.BackgroundColor3 = Colors.SlotBg
	resetBtn.Text = "\226\159\179"  -- Circular arrow emoji
	resetBtn.TextColor3 = Colors.TextSecondary
	resetBtn.TextSize = 16
	resetBtn.Font = Enum.Font.Gotham
	resetBtn.LayoutOrder = 2
	resetBtn.ZIndex = 102
	resetBtn.Parent = tabContainer
	UIFramework.addCorner(resetBtn, 6)
	resetBtn.MouseButton1Click:Connect(function()
		ConfigPopup.resetToDefaults()
	end)

	-- Material tab
	local materialTab = Instance.new("TextButton")
	materialTab.Name = "MaterialTab"
	materialTab.Size = UDim2.new(0, 70, 1, 0)
	materialTab.BackgroundColor3 = Colors.SlotBg
	materialTab.Text = "Material"
	materialTab.TextColor3 = Colors.TextSecondary
	materialTab.TextSize = 11
	materialTab.Font = Enum.Font.GothamBold
	materialTab.LayoutOrder = 3
	materialTab.ZIndex = 102
	materialTab.Parent = tabContainer
	UIFramework.addCorner(materialTab, 6)
	materialTab.MouseButton1Click:Connect(function()
		ConfigPopup.selectTab("material")
	end)
	ui.materialTab = materialTab

	-- Content scroll frame with grid
	local content = Instance.new("ScrollingFrame")
	content.Name = "Content"
	content.Size = UDim2.new(1, -16, 1, -110)
	content.Position = UDim2.new(0, 8, 0, 102)
	content.BackgroundColor3 = Colors.Panel
	content.BackgroundTransparency = 0.5
	content.BorderSizePixel = 0
	content.ScrollBarThickness = 4
	content.ScrollBarImageColor3 = Colors.SlotBorder
	content.CanvasSize = UDim2.new(0, 0, 0, 0)
	content.AutomaticCanvasSize = Enum.AutomaticSize.Y
	content.ZIndex = 101
	content.Parent = popup
	UIFramework.addCorner(content, 8)
	ui.configContent = content

	local contentPadding = Instance.new("UIPadding")
	contentPadding.PaddingTop = UDim.new(0, 6)
	contentPadding.PaddingLeft = UDim.new(0, 6)
	contentPadding.PaddingRight = UDim.new(0, 6)
	contentPadding.PaddingBottom = UDim.new(0, 6)
	contentPadding.Parent = content

	local contentGrid = Instance.new("UIGridLayout")
	contentGrid.CellSize = UDim2.new(0, 75, 0, 75)
	contentGrid.CellPadding = UDim2.new(0, 10, 0, 10)
	contentGrid.SortOrder = Enum.SortOrder.LayoutOrder
	contentGrid.Parent = content
	ui.configContentGrid = contentGrid

	-- Register menu
	MenuManager.registerMenu({
		id = "configPopup", frame = popup,
		layer = MenuManager.Layer.MODAL_POPUP,
		noAnimation = true,
		onOpen = function(block) ConfigPopup._doOpen(block) end,
		onClose = function() ConfigPopup._doClose() end,
	})

	local api = MenuManager.createAPI("configPopup")
	ConfigPopup.open, ConfigPopup.close, ConfigPopup.toggle, ConfigPopup.isOpen = api.open, api.close, api.toggle, api.isOpen
end

-- ============================================================================
-- OPEN / CLOSE
-- ============================================================================
function ConfigPopup._doOpen(block)
	local Colors, ui, state = UIState.Colors, UIState.ui, UIState.state
	local BuildingConfig = UIState.BuildingConfig

	state.configTarget = block
	state.configPopupOpen = true

	local templateName = block:GetAttribute("TemplateName") or block.Name:match("^(.+)_%x+$") or block.Name
	local category = block:GetAttribute("Category")
	ui.configBlockName.Text = templateName:gsub("_", " ")

	-- Find template for 3D preview
	local template = nil
	local blocksFolder = ReplicatedStorage:FindFirstChild("Blocks")
	if blocksFolder then
		if category then
			local catFolder = blocksFolder:FindFirstChild(category)
			if catFolder then template = catFolder:FindFirstChild(templateName) end
		end
		if not template then
			for _, catFolder in ipairs(blocksFolder:GetChildren()) do
				if catFolder:IsA("Folder") then
					template = catFolder:FindFirstChild(templateName)
					if template then break end
				end
			end
		end
	end

	-- Create 3D preview
	create3DPreview(template, ui.configIconFrame)

	local supportsColors = template and template:GetAttribute("SupportMultipleColors") or false
	local supportsMaterials = template and template:GetAttribute("SupportMultipleMaterials") or false

	-- Read block's CURRENT color/material from placed block (ConfigColor/ConfigMaterial)
	-- If not set, fall back to template's default
	local currentColorName = block:GetAttribute("ConfigColor") or (template and template:GetAttribute("DefaultColor"))
	local currentMaterialName = block:GetAttribute("ConfigMaterial") or (template and template:GetAttribute("DefaultMaterial"))

	-- Find matching color index
	selectedColorIndex = 1  -- Reset to first color
	defaultColorIndex = 1

	-- First, find the template's default color for the "D" badge
	local templateDefaultColor = template and template:GetAttribute("DefaultColor")
	if templateDefaultColor then
		local colors = getColorsList()
		for i, colorData in ipairs(colors) do
			if colorData.name == templateDefaultColor then
				defaultColorIndex = i
				break
			end
		end
	end

	-- Then find the CURRENT color for selection
	if currentColorName then
		local colors = getColorsList()
		for i, colorData in ipairs(colors) do
			if colorData.name == currentColorName then
				selectedColorIndex = i
				break
			end
		end
	else
		selectedColorIndex = defaultColorIndex
	end

	-- Find matching material index
	selectedMaterialIndex = 1  -- Reset to first material
	defaultMaterialIndex = 1

	-- First, find the template's default material for the "D" badge
	local templateDefaultMaterial = template and template:GetAttribute("DefaultMaterial")
	if templateDefaultMaterial then
		local materials = getMaterialsList()
		for i, matData in ipairs(materials) do
			if matData.id == templateDefaultMaterial or matData.name == templateDefaultMaterial then
				defaultMaterialIndex = i
				break
			end
		end
	end

	-- Then find the CURRENT material for selection
	if currentMaterialName then
		local materials = getMaterialsList()
		for i, matData in ipairs(materials) do
			if matData.id == currentMaterialName or matData.name == currentMaterialName then
				selectedMaterialIndex = i
				break
			end
		end
	else
		selectedMaterialIndex = defaultMaterialIndex
	end

	if BuildingConfig then
		local cfg = BuildingConfig.getBlock(templateName)
		if cfg then
			supportsColors = supportsColors or cfg.supportMultipleColors or false
			supportsMaterials = supportsMaterials or cfg.supportMultipleMaterials or false
		end
	end

	ui.colorTab.Visible = supportsColors
	ui.materialTab.Visible = supportsMaterials

	if not supportsColors and not supportsMaterials then
		clearContent()
		local noConfigLabel = Instance.new("TextLabel")
		noConfigLabel.Name = "NoConfigLabel"
		noConfigLabel.Size = UDim2.new(1, -12, 0, 60)
		noConfigLabel.BackgroundTransparency = 1
		noConfigLabel.Text = "No customization available"
		noConfigLabel.TextColor3 = Colors.TextMuted
		noConfigLabel.TextSize = 11
		noConfigLabel.Font = Enum.Font.Gotham
		noConfigLabel.TextWrapped = true
		noConfigLabel.Parent = ui.configContent
	else
		ConfigPopup.selectTab(supportsColors and "color" or "material")
	end

	ui.configPopup.Visible = true
	ui.configPopup.BackgroundTransparency = 1
	UIFramework.smoothTween(ui.configPopup, {BackgroundTransparency = 0.05}, 0.2):Play()
end

function ConfigPopup._doClose()
	local ui, state = UIState.ui, UIState.state
	state.configPopupOpen = false
	state.configTarget = nil

	-- Clean up preview connections
	UIFramework.Preview3D.cleanupConnections(previewConnections)

	UIFramework.smoothTween(ui.configPopup, {BackgroundTransparency = 1}, 0.15):Play()
	task.delay(0.15, function() ui.configPopup.Visible = false end)
end

-- ============================================================================
-- TABS
-- ============================================================================
function ConfigPopup.selectTab(tab)
	local ui = UIState.ui

	if tab == "color" then
		ui.colorTab.BackgroundColor3 = Colors.Warning  -- Yellow for color tab
		ui.colorTab.TextColor3 = Colors.Background
		ui.materialTab.BackgroundColor3 = Colors.SlotBg
		ui.materialTab.TextColor3 = Colors.TextSecondary
		ConfigPopup.populateColors()
	else
		ui.materialTab.BackgroundColor3 = Colors.Success  -- Green for material tab
		ui.materialTab.TextColor3 = Colors.Background
		ui.colorTab.BackgroundColor3 = Colors.SlotBg
		ui.colorTab.TextColor3 = Colors.TextSecondary
		ConfigPopup.populateMaterials()
	end
end

function ConfigPopup.populateColors()
	clearContent()

	local colors = getColorsList()
	for i, colorData in ipairs(colors) do
		local isDefault = (i == defaultColorIndex)
		createColorButton(colorData, i, isDefault)
	end

	-- Apply current selection
	local indexToSelect = selectedColorIndex or defaultColorIndex
	task.defer(function()
		updateColorSelection(indexToSelect)
	end)
end

function ConfigPopup.populateMaterials()
	clearContent()

	local materials = getMaterialsList()
	for i, matData in ipairs(materials) do
		local isDefault = (i == defaultMaterialIndex)
		createMaterialButton(matData, i, isDefault)
	end

	-- Apply current selection
	local indexToSelect = selectedMaterialIndex or defaultMaterialIndex
	task.defer(function()
		updateMaterialSelection(indexToSelect)
	end)
end

function ConfigPopup.resetToDefaults()
	selectedColorIndex = defaultColorIndex
	selectedMaterialIndex = defaultMaterialIndex

	-- Refresh current tab to show updated selection
	local ui = UIState.ui
	if ui.colorTab.BackgroundColor3 == Colors.Warning then  -- Yellow = color tab
		ConfigPopup.populateColors()
	else
		ConfigPopup.populateMaterials()
	end

	-- Apply defaults to block
	local block = UIState.state.configTarget
	if block then
		local colors = getColorsList()
		if colors[defaultColorIndex] then
			ConfigPopup.applyColor(block, colors[defaultColorIndex])
		end

		local materials = getMaterialsList()
		if materials[defaultMaterialIndex] then
			ConfigPopup.applyMaterial(block, materials[defaultMaterialIndex])
		end
	end
end

-- ============================================================================
-- APPLY CHANGES
-- ============================================================================
function ConfigPopup.applyColor(block, colorData)
	if not block or not colorData then return end

	-- Apply color locally for immediate feedback
	local function applyToBlock(obj)
		if obj:IsA("BasePart") then
			obj.Color = colorData.color
		end
		for _, child in ipairs(obj:GetDescendants()) do
			if child:IsA("BasePart") then
				child.Color = colorData.color
			end
		end
	end

	applyToBlock(block)

	-- Mark as having unsaved changes
	UIState.state.hasUnsavedChanges = true

	-- Send to server for replication (server will set attribute and broadcast to all clients)
	local Remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if Remotes then
		local configureRemote = Remotes:FindFirstChild("ConfigureBlock")
		if configureRemote then
			local objectId = block:GetAttribute("ObjectId")
			if objectId then
				configureRemote:FireServer(objectId, "color", colorData.name)
			end
		end
	end
end

function ConfigPopup.applyMaterial(block, matData)
	if not block or not matData then return end

	-- Get material enum
	local material = Enum.Material[matData.id]
	if not material then
		warn("[ConfigPopup] Invalid material:", matData.id)
		return
	end

	-- Apply material locally for immediate feedback
	local function applyToBlock(obj)
		if obj:IsA("BasePart") then
			obj.Material = material
		end
		for _, child in ipairs(obj:GetDescendants()) do
			if child:IsA("BasePart") then
				child.Material = material
			end
		end
	end

	applyToBlock(block)

	-- Mark as having unsaved changes
	UIState.state.hasUnsavedChanges = true

	-- Send to server for replication (server will set attribute and broadcast to all clients)
	local Remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if Remotes then
		local configureRemote = Remotes:FindFirstChild("ConfigureBlock")
		if configureRemote then
			local objectId = block:GetAttribute("ObjectId")
			if objectId then
				configureRemote:FireServer(objectId, "material", matData.id)
			end
		end
	end
end

return ConfigPopup
