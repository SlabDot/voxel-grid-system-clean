--[[
	ConfigPopup - Color/Material configuration popup

	Loads pre-built ConfigPopup UI from DoneScreens folder and wires up logic.
	Features: Color/Material tabs, grid of options, reset button.

	Framework Integration:
	- Uses SceneUI to load from DoneScreens/ConfigPopup
	- Uses MenuManager for registration and lifecycle
	- Uses UIFramework for animations and effects

	Scene UI Structure (in StarterGui/DoneScreens/ConfigPopup):
	- ConfigPopup [Frame]
	  - Header [Frame]
	    - IconFrame [Frame] - 3D preview
	    - Title [TextLabel] - "Configure"
	    - BlockName [TextLabel]
	    - CloseButton [ImageButton]
	  - Tabs [Frame]
	    - ColorTab [TextButton]
	    - ResetBtn [TextButton]
	    - MaterialTab [TextButton]
	  - Content [ScrollingFrame]
	    - Color_Template [TextButton] - Hidden template
	    - Material_Template [TextButton] - Hidden template
	    - NoConfigLabel [TextLabel] - Hidden by default
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UIFramework = require(ReplicatedStorage.UIFramework.UIFramework)
local SceneUI = UIFramework.SceneUI
local MenuManager = UIFramework.MenuManager
local Colors = UIFramework.Colors
local UIState = require(script.Parent.UIState)

local ConfigPopup = {}

-- Internal state
local state = {
	frame = nil,           -- Cloned ConfigPopup frame
	iconFrame = nil,       -- 3D preview frame
	blockNameLabel = nil,  -- Block name label
	colorTab = nil,        -- Color tab button
	materialTab = nil,     -- Material tab button
	resetBtn = nil,        -- Reset button
	content = nil,         -- Content scroll frame
	colorTemplate = nil,   -- Color button template
	materialTemplate = nil,-- Material button template
	noConfigLabel = nil,   -- No config message
}

-- Selection state
local selectedColorIndex = nil
local selectedMaterialIndex = nil
local defaultColorIndex = 1
local defaultMaterialIndex = 1

-- Connections for cleanup
local connections = {}
local previewConnections = {}

-- ============================================================================
-- CONFIGURATION
-- ============================================================================
local CONFIG = {
	-- Scene UI name (in DoneScreens folder)
	SCENE_NAME = "ConfigPopup",
}

-- ============================================================================
-- DATA HELPERS
-- ============================================================================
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

	-- Fallback colors if module not found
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

-- ============================================================================
-- SELECTION HELPERS
-- ============================================================================
local function clearContent()
	if not state.content then return end

	-- Collect items to destroy
	local toDestroy = {}
	for _, child in ipairs(state.content:GetChildren()) do
		if child:IsA("TextButton") and child.Name ~= "Color_Template" and child.Name ~= "Material_Template" then
			table.insert(toDestroy, child)
		end
	end

	for _, item in ipairs(toDestroy) do
		item:Destroy()
	end
end

local function updateColorSelection(index)
	selectedColorIndex = index
	if not state.content then return end

	for _, child in ipairs(state.content:GetChildren()) do
		if child:IsA("TextButton") and child.Name:match("^Color_%d+$") then
			local btnIndex = tonumber(child.Name:match("Color_(%d+)"))
			local stroke = child:FindFirstChild("SelectionStroke")
			if stroke then
				if btnIndex == index then
					stroke.Color = Color3.fromRGB(0, 200, 255)
					stroke.Thickness = 6
					stroke.Transparency = 0
				else
					stroke.Color = Colors.SlotBorder
					stroke.Thickness = 2
					stroke.Transparency = 0.5
				end
			end
		end
	end
end

local function updateMaterialSelection(index)
	selectedMaterialIndex = index
	if not state.content then return end

	for _, child in ipairs(state.content:GetChildren()) do
		if child:IsA("TextButton") and child.Name:match("^Material_%d+$") then
			local btnIndex = tonumber(child.Name:match("Material_(%d+)"))
			local stroke = child:FindFirstChild("SelectionStroke")
			if stroke then
				if btnIndex == index then
					stroke.Color = Color3.fromRGB(255, 255, 255)
					stroke.Thickness = 5
					stroke.Transparency = 0
				else
					stroke.Color = Colors.SlotBorder
					stroke.Thickness = 1
					stroke.Transparency = 0.5
				end
			end
		end
	end
end

-- ============================================================================
-- 3D PREVIEW
-- ============================================================================
local function create3DPreview(template, parent)
	UIFramework.Preview3D.cleanupConnections(previewConnections)

	for _, child in ipairs(parent:GetChildren()) do
		if child:IsA("ViewportFrame") then
			child:Destroy()
		end
	end

	-- Hide placeholder
	local placeholder = parent:FindFirstChild("IconPlaceholder")
	if placeholder then
		placeholder.Visible = template == nil
	end

	if not template then return end

	UIFramework.create3DPreview(template, parent, UDim2.new(1, 0, 1, 0), previewConnections)
end

-- ============================================================================
-- POPULATE COLORS/MATERIALS
-- ============================================================================
function ConfigPopup.populateColors()
	clearContent()

	-- Re-find template if lost
	if not state.colorTemplate or not state.colorTemplate.Parent then
		state.colorTemplate = state.content:FindFirstChild("Color_Template")
	end

	if not state.colorTemplate then
		warn("[ConfigPopup] Color_Template not found - please run ConfigPopupBuilder plugin")
		return
	end

	local colors = getColorsList()
	for i, colorData in ipairs(colors) do
		local isDefault = (i == defaultColorIndex)

		local btn = state.colorTemplate:Clone()
		if not btn then continue end

		btn.Name = "Color_" .. i
		btn.Visible = true
		btn.BackgroundColor3 = colorData.color
		btn.LayoutOrder = i
		btn.Parent = state.content

		-- Reset transparencies
		btn.BackgroundTransparency = 0
		local stroke = btn:FindFirstChild("SelectionStroke")
		if stroke then
			stroke.Transparency = 0.5
		end

		-- Show/hide default badge
		local badge = btn:FindFirstChild("DefaultBadge")
		if badge then
			badge.Visible = isDefault
		end

		btn.MouseButton1Click:Connect(function()
			updateColorSelection(i)
			local block = UIState.state.configTarget
			if block then
				ConfigPopup.applyColor(block, colorData)
			end
		end)
	end

	-- Apply current selection
	task.defer(function()
		updateColorSelection(selectedColorIndex or defaultColorIndex)
	end)
end

function ConfigPopup.populateMaterials()
	clearContent()

	-- Re-find template if lost
	if not state.materialTemplate or not state.materialTemplate.Parent then
		state.materialTemplate = state.content:FindFirstChild("Material_Template")
	end

	if not state.materialTemplate then
		warn("[ConfigPopup] Material_Template not found - please run ConfigPopupBuilder plugin")
		return
	end

	local materials = getMaterialsList()
	for i, matData in ipairs(materials) do
		local isDefault = (i == defaultMaterialIndex)

		local btn = state.materialTemplate:Clone()
		if not btn then continue end

		btn.Name = "Material_" .. i
		btn.Visible = true
		btn.Text = matData.name:sub(1, 3)
		btn.LayoutOrder = i
		btn.Parent = state.content

		-- Reset transparencies
		btn.BackgroundTransparency = 0
		btn.TextTransparency = 0
		local stroke = btn:FindFirstChild("SelectionStroke")
		if stroke then
			stroke.Transparency = 0.5
		end

		-- Show/hide default badge
		local badge = btn:FindFirstChild("DefaultBadge")
		if badge then
			badge.Visible = isDefault
		end

		btn.MouseButton1Click:Connect(function()
			updateMaterialSelection(i)
			local block = UIState.state.configTarget
			if block then
				ConfigPopup.applyMaterial(block, matData)
			end
		end)
	end

	-- Apply current selection
	task.defer(function()
		updateMaterialSelection(selectedMaterialIndex or defaultMaterialIndex)
	end)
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
			ConfigPopup.close()
		end)

		connections.closeEnter = closeButton.MouseEnter:Connect(function()
			UIFramework.smoothTween(closeButton, { ImageTransparency = 0.3 }, 0.15):Play()
		end)
		connections.closeLeave = closeButton.MouseLeave:Connect(function()
			UIFramework.smoothTween(closeButton, { ImageTransparency = 0 }, 0.15):Play()
		end)
	end

	-- Get header elements
	local header = state.frame:FindFirstChild("Header", true)
	if header then
		state.iconFrame = header:FindFirstChild("IconFrame", true)
		state.blockNameLabel = header:FindFirstChild("BlockName", true)
	end

	-- Get tabs
	local tabs = state.frame:FindFirstChild("Tabs", true)
	if tabs then
		state.colorTab = tabs:FindFirstChild("ColorTab")
		state.materialTab = tabs:FindFirstChild("MaterialTab")
		state.resetBtn = tabs:FindFirstChild("ResetBtn")
	end

	-- Wire tabs
	if state.colorTab then
		connections.colorTabClick = state.colorTab.MouseButton1Click:Connect(function()
			ConfigPopup.selectTab("color")
		end)
	end

	if state.materialTab then
		connections.materialTabClick = state.materialTab.MouseButton1Click:Connect(function()
			ConfigPopup.selectTab("material")
		end)
	end

	if state.resetBtn then
		connections.resetClick = state.resetBtn.MouseButton1Click:Connect(function()
			ConfigPopup.resetToDefaults()
		end)
	end

	-- Get content and templates
	state.content = state.frame:FindFirstChild("Content", true)
	if state.content then
		state.colorTemplate = state.content:FindFirstChild("Color_Template")
		state.materialTemplate = state.content:FindFirstChild("Material_Template")
		state.noConfigLabel = state.content:FindFirstChild("NoConfigLabel")
	end
end

-- ============================================================================
-- CREATE
-- ============================================================================
function ConfigPopup.create()
	local ui = UIState.ui

	-- Check if scene UI exists
	if not SceneUI.exists(CONFIG.SCENE_NAME) then
		warn("[ConfigPopup] Scene UI '" .. CONFIG.SCENE_NAME .. "' not found in DoneScreens folder")
		warn("[ConfigPopup] Please run ConfigPopupBuilder plugin to generate the UI")
		return
	end

	-- Clone the scene UI
	state.frame = SceneUI.cloneAndHideOriginal(CONFIG.SCENE_NAME, ui.screenGui)
	if not state.frame then
		warn("[ConfigPopup] Failed to clone ConfigPopup")
		return
	end

	-- Position halfway to the right
	state.frame.Position = UDim2.new(0.75, 0, 0.5, 0)
	state.frame.AnchorPoint = Vector2.new(0.5, 0.5)

	-- No background overlay for ConfigPopup

	-- Store reference
	ui.configPopup = state.frame
	UIFramework.registerComponent("ConfigPopup", state.frame)

	-- Wire up all UI elements
	wireUIElements()

	-- Prepare popup animations
	UIFramework.preparePopup(state.frame)

	-- Register with MenuManager
	MenuManager.registerMenu({
		id = "configPopup",
		frame = state.frame,
		layer = MenuManager.Layer.MODAL_POPUP,
		onOpen = function(block) ConfigPopup._doOpen(block) end,
		onClose = function() ConfigPopup._doClose() end,
	})

	-- Use MenuManager API
	local api = MenuManager.createAPI("configPopup")
	ConfigPopup.open = api.open
	ConfigPopup.close = api.close
	ConfigPopup.toggle = api.toggle
	ConfigPopup.isOpen = api.isOpen

	print("[ConfigPopup] Initialized with scene UI and framework integration")
end

-- ============================================================================
-- OPEN / CLOSE
-- ============================================================================
function ConfigPopup._doOpen(block)
	local uiState = UIState.state
	local BuildingConfig = UIState.BuildingConfig

	uiState.configTarget = block
	uiState.configPopupOpen = true

	-- Play sound
	if UIFramework.SoundManager then
		UIFramework.SoundManager.playPopupOpen()
	end

	local templateName = block:GetAttribute("TemplateName") or block.Name:match("^(.+)_%x+$") or block.Name
	local category = block:GetAttribute("Category")

	if state.blockNameLabel then
		state.blockNameLabel.Text = templateName:gsub("_", " ")
	end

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
	if state.iconFrame then
		create3DPreview(template, state.iconFrame)
	end

	local supportsColors = template and template:GetAttribute("SupportMultipleColors") or false
	local supportsMaterials = template and template:GetAttribute("SupportMultipleMaterials") or false

	-- Read block's current color/material
	local currentColorName = block:GetAttribute("ConfigColor") or (template and template:GetAttribute("DefaultColor"))
	local currentMaterialName = block:GetAttribute("ConfigMaterial") or (template and template:GetAttribute("DefaultMaterial"))

	-- Find default and current color index
	selectedColorIndex = 1
	defaultColorIndex = 1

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

	-- Find default and current material index
	selectedMaterialIndex = 1
	defaultMaterialIndex = 1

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

	-- Show/hide tabs
	if state.colorTab then state.colorTab.Visible = supportsColors end
	if state.materialTab then state.materialTab.Visible = supportsMaterials end

	-- Show no config message or populate
	if not supportsColors and not supportsMaterials then
		clearContent()
		if state.noConfigLabel then
			state.noConfigLabel.Visible = true
		end
	else
		if state.noConfigLabel then
			state.noConfigLabel.Visible = false
		end
		ConfigPopup.selectTab(supportsColors and "color" or "material")
	end

	-- Frame visibility is handled by MenuManager animations
end

function ConfigPopup._doClose()
	local uiState = UIState.state
	uiState.configPopupOpen = false
	uiState.configTarget = nil

	-- Play sound
	if UIFramework.SoundManager then
		UIFramework.SoundManager.playPopupClose()
	end

	-- Clean up preview connections
	UIFramework.Preview3D.cleanupConnections(previewConnections)
end

-- ============================================================================
-- TABS
-- ============================================================================
function ConfigPopup.selectTab(tab)
	if tab == "color" then
		if state.colorTab then
			state.colorTab.BackgroundColor3 = Colors.Warning
			state.colorTab.TextColor3 = Colors.Background
		end
		if state.materialTab then
			state.materialTab.BackgroundColor3 = Colors.SlotBg
			state.materialTab.TextColor3 = Colors.TextSecondary
		end
		ConfigPopup.populateColors()
	else
		if state.materialTab then
			state.materialTab.BackgroundColor3 = Colors.Success
			state.materialTab.TextColor3 = Colors.Background
		end
		if state.colorTab then
			state.colorTab.BackgroundColor3 = Colors.SlotBg
			state.colorTab.TextColor3 = Colors.TextSecondary
		end
		ConfigPopup.populateMaterials()
	end
end

function ConfigPopup.resetToDefaults()
	selectedColorIndex = defaultColorIndex
	selectedMaterialIndex = defaultMaterialIndex

	-- Refresh current tab
	if state.colorTab and state.colorTab.BackgroundColor3 == Colors.Warning then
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
	UIState.state.hasUnsavedChanges = true

	-- Send to server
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

	local material = Enum.Material[matData.id]
	if not material then
		warn("[ConfigPopup] Invalid material:", matData.id)
		return
	end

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
	UIState.state.hasUnsavedChanges = true

	-- Send to server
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

-- ============================================================================
-- CLEANUP
-- ============================================================================
function ConfigPopup.cleanup()
	for name, conn in pairs(connections) do
		if conn and typeof(conn) == "RBXScriptConnection" then
			conn:Disconnect()
		end
	end
	connections = {}

	UIFramework.Preview3D.cleanupConnections(previewConnections)
end

return ConfigPopup
