--[[
	3D Footprint Configurator Plugin
	Version: 4.0 (Full 3D Visual Editor)

	Features:
	- 3D viewport showing the actual object
	- Layer-by-layer voxel editing (paint in 3D!)
	- Manual width/height/depth control
	- Visual voxel preview cubes
	- No forced auto-detection
	- Proper bug fixes
]]

local toolbar = plugin:CreateToolbar("Grid Builder")
local button = toolbar:CreateButton(
	"3D Footprint Editor",
	"Configure 3D voxel footprints with visual editor",
	"rbxassetid://4458901886"
)

-- Constants
local GRID_SIZE = 4  -- 4 studs per voxel
local VOXEL_PREVIEW_SIZE = 3.8  -- Slightly smaller than grid for visibility

-- State
local state = {
	selectedObject = nil,
	voxels = {},  -- [x][y][z] = true/false
	currentLayer = 0,  -- Y layer being edited
	maxWidth = 5,   -- Grid dimensions (5x5 for proper centering)
	maxHeight = 5,
	maxDepth = 5,
	previewFolder = nil,  -- Folder containing preview voxel cubes
	cameraAngle = 0,  -- For rotating 3D view
	startFromBottom = false,  -- For slabs/half-blocks - align to bottom of grid cell
	originOffsetX = 0,  -- Manual offset adjustment for non-standard sizes
	originOffsetY = 0,
	originOffsetZ = 0,
	showBorders = false,  -- Toggle for showing borders instead of transparent object (P key)
	-- Block metadata
	displayName = "",
	category = "Basic",
	priceMode = "Coins",  -- "None", "Coins", or "Amount"
	price = 10,  -- Used for Coins mode
	amountCost = 1,  -- Used for Amount mode (costs X of this block type from inventory)
	supportMultipleColors = false,
	supportMultipleMaterials = false,
	defaultColorName = "White",  -- Name of the color from Colors array (defaults to White)
	defaultColor = Color3.fromRGB(248, 248, 248),  -- Color3 value (White default)
	defaultMaterial = Enum.Material.Plastic,  -- Default material
}

-- Services
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- UI References
local widget = nil
local viewportFrame = nil

-- Categories (loaded from BuildingConfig)
local Categories = nil

-- Helper to get categories from BuildingConfig
local function getCategories()
	if Categories then
		return Categories
	end

	-- Try to load from BuildingConfig
	local BuildingConfig = ReplicatedStorage:FindFirstChild("BuildingConfig")
	if BuildingConfig then
		local CategoriesModule = BuildingConfig:FindFirstChild("Categories")
		if CategoriesModule then
			local success, result = pcall(function()
				return require(CategoriesModule)
			end)
			if success and result then
				-- Extract just the category IDs
				Categories = {}
				for _, cat in ipairs(result) do
					table.insert(Categories, cat.id)
				end
				return Categories
			end
		end
	end

	-- Fallback to defaults if BuildingConfig not found
	Categories = {"Basic", "Defense", "Advanced", "Farming", "Furniture", "Decor"}
	return Categories
end

-- Colors (loaded from ReplicatedStorage)
local Colors = nil

-- Helper to get colors from ReplicatedStorage
local function getColors()
	if Colors then
		return Colors
	end

	-- Try to load from ReplicatedStorage/Colors
	local ColorsModule = ReplicatedStorage:FindFirstChild("Colors")
	if ColorsModule then
		local success, result = pcall(function()
			return require(ColorsModule)
		end)
		if success and result then
			Colors = result
			return Colors
		end
	end

	-- Fallback to default colors if Colors module not found
	Colors = {
		{name = "White", color = Color3.fromRGB(248, 248, 248)},
		{name = "Light gray", color = Color3.fromRGB(163, 162, 165)},
		{name = "Dark gray", color = Color3.fromRGB(99, 95, 98)},
		{name = "Really black", color = Color3.fromRGB(17, 17, 17)},
		{name = "Really red", color = Color3.fromRGB(255, 0, 0)},
		{name = "Really blue", color = Color3.fromRGB(0, 0, 255)},
		{name = "Bright green", color = Color3.fromRGB(75, 151, 75)},
		{name = "Bright yellow", color = Color3.fromRGB(245, 205, 48)},
		{name = "Bright orange", color = Color3.fromRGB(218, 133, 65)},
		{name = "Brick yellow", color = Color3.fromRGB(215, 197, 154)},
		{name = "Earth green", color = Color3.fromRGB(39, 70, 45)},
		{name = "Brown", color = Color3.fromRGB(124, 92, 70)},
	}
	return Colors
end

-- GridFootprint module (lazy loaded)
local GridFootprint = nil

-- Helper to get GridFootprint module (lazy load)
local function getGridFootprint()
	if GridFootprint then
		return GridFootprint
	end

	-- Look in ReplicatedStorage/GridSystem/GridFootprint (new location)
	local GridSystem = ReplicatedStorage:FindFirstChild("GridSystem")
	local GridFootprintModule = GridSystem and GridSystem:FindFirstChild("GridFootprint")

	-- Fallback to ReplicatedStorage/GridFootprint (legacy location)
	if not GridFootprintModule then
		GridFootprintModule = ReplicatedStorage:FindFirstChild("GridFootprint")
	end

	if not GridFootprintModule then
		return nil
	end

	GridFootprint = require(GridFootprintModule)
	return GridFootprint
end

-- Initialize empty voxel grid
local function initVoxels()
	state.voxels = {}
	for x = 0, state.maxWidth - 1 do
		state.voxels[x] = {}
		for y = 0, state.maxHeight - 1 do
			state.voxels[x][y] = {}
			for z = 0, state.maxDepth - 1 do
				state.voxels[x][y][z] = false
			end
		end
	end
end

-- Create 3D preview voxels in viewport
local function updatePreviewVoxels()
	-- Clear old preview
	if state.previewFolder then
		state.previewFolder:Destroy()
	end

	state.previewFolder = Instance.new("Folder")
	state.previewFolder.Name = "VoxelPreview"

	-- First pass: find bounds of painted voxels
	local minX, maxX = math.huge, -math.huge
	local minY, maxY = math.huge, -math.huge
	local minZ, maxZ = math.huge, -math.huge
	local hasPaintedVoxels = false

	for x = 0, state.maxWidth - 1 do
		for y = 0, state.maxHeight - 1 do
			for z = 0, state.maxDepth - 1 do
				if state.voxels[x][y][z] then
					hasPaintedVoxels = true
					minX = math.min(minX, x)
					maxX = math.max(maxX, x)
					minY = math.min(minY, y)
					maxY = math.max(maxY, y)
					minZ = math.min(minZ, z)
					maxZ = math.max(maxZ, z)
				end
			end
		end
	end

	-- Calculate center of painted voxels (for viewport centering)
	local centerX = hasPaintedVoxels and (minX + maxX) / 2 or 0
	local centerZ = hasPaintedVoxels and (minZ + maxZ) / 2 or 0

	-- Create preview cubes for each painted voxel
	for x = 0, state.maxWidth - 1 do
		for y = 0, state.maxHeight - 1 do
			for z = 0, state.maxDepth - 1 do
				if state.voxels[x][y][z] then
					local voxel = Instance.new("Part")
					voxel.Name = string.format("Voxel_%d_%d_%d", x, y, z)
					voxel.Size = Vector3.new(VOXEL_PREVIEW_SIZE, VOXEL_PREVIEW_SIZE, VOXEL_PREVIEW_SIZE)

					-- Position relative to center of PAINTED voxels (not grid size)
					-- This ensures the preview is always centered regardless of which cells are painted
					voxel.Position = Vector3.new(
						(x - centerX) * GRID_SIZE,
						y * GRID_SIZE + GRID_SIZE / 2,  -- Offset so voxel center aligns properly
						(z - centerZ) * GRID_SIZE
					)

					voxel.Anchored = true
					voxel.CanCollide = false

					-- Color based on layer (grid visualization - always green/blue)
					if y == state.currentLayer then
						voxel.Color = Color3.fromRGB(0, 255, 100)  -- Green for current layer
						voxel.Transparency = 0.3
					else
						voxel.Color = Color3.fromRGB(100, 150, 255)  -- Blue for other layers
						voxel.Transparency = 0.6
					end

					voxel.Material = Enum.Material.Neon  -- Always Neon for grid visibility
					voxel.Parent = state.previewFolder
				end
			end
		end
	end

	-- Update viewport if it exists
	if viewportFrame then
		-- Clear old children
		for _, child in ipairs(viewportFrame:GetChildren()) do
			if child:IsA("Model") or child:IsA("Folder") or child:IsA("Camera") then
				child:Destroy()
			end
		end

		state.previewFolder.Parent = viewportFrame

		-- Add original object for reference with bottom aligned at y=0
		if state.selectedObject then
			local objClone = state.selectedObject:Clone()

			-- Get bounding box to calculate position
			local cf, size
			if objClone:IsA("Model") then
				cf, size = objClone:GetBoundingBox()
			elseif objClone:IsA("BasePart") then
				cf = objClone.CFrame
				size = objClone.Size
			end

			-- Calculate target position: center at (0,0,0) with bottom at y=0
			local currentCenter = cf.Position
			local currentBottom = currentCenter.Y - size.Y / 2

			-- Target position (plus manual origin offset)
			local targetCenter = Vector3.new(
				state.originOffsetX,
				size.Y / 2 + state.originOffsetY,
				state.originOffsetZ
			)  -- Center X/Z at 0, bottom at y=0, plus offsets
			local offset = targetCenter - currentCenter

			-- Apply positioning by moving all parts
			if objClone:IsA("Model") then
				for _, part in ipairs(objClone:GetDescendants()) do
					if part:IsA("BasePart") then
						part.CFrame = part.CFrame + offset
					end
				end
			elseif objClone:IsA("BasePart") then
				objClone.CFrame = objClone.CFrame + offset
			end

			-- Apply visual style based on showBorders flag
			if state.showBorders then
				-- BORDER MODE: Make fully transparent and add borders
				if objClone:IsA("Model") then
					for _, part in ipairs(objClone:GetDescendants()) do
						if part:IsA("BasePart") then
							part.Transparency = 1
							part.CanCollide = false

							-- Add SelectionBox to each part
							local selectionBox = Instance.new("SelectionBox")
							selectionBox.Name = "BorderBox"
							selectionBox.Adornee = part
							selectionBox.LineThickness = 0.02
							selectionBox.Color3 = Color3.fromRGB(255, 255, 255)
							selectionBox.SurfaceColor3 = Color3.fromRGB(255, 255, 255)
							selectionBox.SurfaceTransparency = 1
							selectionBox.Transparency = 0
							selectionBox.Parent = part
						end
					end
				elseif objClone:IsA("BasePart") then
					objClone.Transparency = 1
					objClone.CanCollide = false

					local selectionBox = Instance.new("SelectionBox")
					selectionBox.Name = "BorderBox"
					selectionBox.Adornee = objClone
					selectionBox.LineThickness = 0.02
					selectionBox.Color3 = Color3.fromRGB(255, 255, 255)
					selectionBox.SurfaceColor3 = Color3.fromRGB(255, 255, 255)
					selectionBox.SurfaceTransparency = 1
					selectionBox.Transparency = 0
					selectionBox.Parent = objClone
				end

				-- Add Highlight for better visibility
				local highlight = Instance.new("Highlight")
				highlight.Name = "BorderHighlight"
				highlight.Adornee = objClone
				highlight.FillTransparency = 1
				highlight.OutlineTransparency = 0
				highlight.OutlineColor = Color3.fromRGB(255, 255, 255)
				highlight.Parent = objClone
			else
				-- NORMAL MODE: Make semi-transparent with selected color and material
				if objClone:IsA("Model") then
					for _, part in ipairs(objClone:GetDescendants()) do
						if part:IsA("BasePart") then
							part.Transparency = 0.4
							part.CanCollide = false
							-- Apply selected default color and material
							part.Color = state.defaultColor
							part.Material = state.defaultMaterial
						end
					end
				elseif objClone:IsA("BasePart") then
					objClone.Transparency = 0.4
					objClone.CanCollide = false
					-- Apply selected default color and material to the part itself
					objClone.Color = state.defaultColor
					objClone.Material = state.defaultMaterial
				end
			end
			objClone.Parent = viewportFrame
		end

		-- Setup camera - ORBITS around center (0,0,0) based on angle
		local camera = Instance.new("Camera")
		local distance = 18  -- Distance from center (zoomed in for 4x4 grid)
		local height = 12     -- Height above center

		-- Calculate camera position orbiting around center
		local angle = math.rad(state.cameraAngle)
		local camX = math.sin(angle) * distance
		local camZ = math.cos(angle) * distance
		local camPos = Vector3.new(camX, height, camZ)

		-- Point camera at center (0,0,0)
		camera.CFrame = CFrame.new(camPos, Vector3.new(0, 0, 0))
		camera.Parent = viewportFrame
		viewportFrame.CurrentCamera = camera

		-- Add lighting to make materials visible
		viewportFrame.Ambient = Color3.fromRGB(200, 200, 200)
		viewportFrame.LightColor = Color3.fromRGB(255, 255, 255)
		viewportFrame.LightDirection = Vector3.new(-1, -1, -1).Unit
	end
end

-- Toggle voxel at position
local function toggleVoxel(x, y, z)
	if x >= 0 and x < state.maxWidth and
	   y >= 0 and y < state.maxHeight and
	   z >= 0 and z < state.maxDepth then
		state.voxels[x][y][z] = not state.voxels[x][y][z]
		updatePreviewVoxels()
		createUI()
	end
end

-- Count total voxels
local function countVoxels()
	local count = 0
	for x = 0, state.maxWidth - 1 do
		for y = 0, state.maxHeight - 1 do
			for z = 0, state.maxDepth - 1 do
				if state.voxels[x][y][z] then
					count = count + 1
				end
			end
		end
	end
	return count
end

-- Helper to ensure folder exists
local function ensureFolder(parent, name)
	local folder = parent:FindFirstChild(name)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = name
		folder.Parent = parent
	end
	return folder
end

-- Save footprint to object and copy to Blocks folder
local function saveFootprint()
	if not state.selectedObject then
		warn("⚠️ No object selected!")
		return
	end

	local GF = getGridFootprint()
	if not GF then
		warn("⚠️ GridFootprint module not found in ReplicatedStorage! Please add it to save footprints.")
		return
	end

	-- Convert voxels to cells array
	-- First collect all painted voxels
	local rawCells = {}
	local minX, minY, minZ = math.huge, math.huge, math.huge

	for x = 0, state.maxWidth - 1 do
		for y = 0, state.maxHeight - 1 do
			for z = 0, state.maxDepth - 1 do
				if state.voxels[x][y][z] then
					table.insert(rawCells, {x = x, y = y, z = z})
					minX = math.min(minX, x)
					minY = math.min(minY, y)
					minZ = math.min(minZ, z)
				end
			end
		end
	end

	-- Normalize cells so minimum is at {0,0,0}
	-- This ensures placement works correctly regardless of where you clicked in the grid
	local cells = {}
	for _, cell in ipairs(rawCells) do
		table.insert(cells, {
			x = cell.x - minX,
			y = cell.y - minY,
			z = cell.z - minZ
		})
	end

	if #cells == 0 then
		warn("⚠️ No voxels selected! Click cells in the grid to paint voxels.")
		return
	end

	-- Determine the object name (use DisplayName if set, otherwise original name)
	local objectName = state.displayName ~= "" and state.displayName or state.selectedObject.Name
	-- Clean name for use as instance name (remove spaces, special chars)
	local cleanName = objectName:gsub("[^%w_]", "_")

	-- Create folder structure: ReplicatedStorage/Blocks/{Category}/
	local blocksFolder = ensureFolder(ReplicatedStorage, "Blocks")
	local categoryFolder = ensureFolder(blocksFolder, state.category)

	-- Check if object already exists in the target folder
	local existingInFolder = categoryFolder:FindFirstChild(cleanName)
	local targetObject

	if existingInFolder then
		-- Update the existing object in place
		targetObject = existingInFolder
		print(string.format("[Updating] %s in Blocks/%s/", cleanName, state.category))
	else
		-- Check if object is already in a Blocks folder (maybe different category)
		local currentParent = state.selectedObject.Parent
		local isInBlocksFolder = currentParent and currentParent.Parent and currentParent.Parent.Name == "Blocks"

		if isInBlocksFolder then
			-- Move from old category to new category
			state.selectedObject.Name = cleanName
			state.selectedObject.Parent = categoryFolder
			targetObject = state.selectedObject
			print(string.format("[Moved] %s to Blocks/%s/", cleanName, state.category))
		else
			-- Clone the object to Blocks folder
			targetObject = state.selectedObject:Clone()
			targetObject.Name = cleanName
			targetObject.Parent = categoryFolder
			print(string.format("[Copied] %s to Blocks/%s/", cleanName, state.category))
		end
	end

	-- Create and save footprint to the target object
	local originOffset = Vector3.new(state.originOffsetX, state.originOffsetY, state.originOffsetZ)
	local footprint = GF.newCustom(cells, originOffset, state.startFromBottom)
	GF.saveToObject(targetObject, footprint)

	-- Save block metadata attributes to target object
	targetObject:SetAttribute("DisplayName", objectName)
	targetObject:SetAttribute("Category", state.category)
	targetObject:SetAttribute("PriceMode", state.priceMode)  -- "None", "Coins", or "Amount"
	targetObject:SetAttribute("Price", state.priceMode == "Coins" and state.price or 0)
	targetObject:SetAttribute("AmountCost", state.priceMode == "Amount" and state.amountCost or 0)
	targetObject:SetAttribute("SupportMultipleColors", state.supportMultipleColors)
	targetObject:SetAttribute("SupportMultipleMaterials", state.supportMultipleMaterials)

	-- Save default color as name (from Colors array)
	targetObject:SetAttribute("DefaultColor", state.defaultColorName)

	-- Save default material as string
	targetObject:SetAttribute("DefaultMaterial", state.defaultMaterial.Name)

	-- Update selection to the saved object (so further edits go to the right place)
	state.selectedObject = targetObject
	game:GetService("Selection"):Set({targetObject})

	print(string.format("✓ Saved %s | %d voxels | Category: %s | Price: %d | Colors: %s | Materials: %s",
		objectName, #cells, state.category, state.price,
		state.supportMultipleColors and "Yes" or "No",
		state.supportMultipleMaterials and "Yes" or "No"))
	print(string.format("  → Default Color: %s | Default Material: %s", state.defaultColorName, state.defaultMaterial.Name))
	print(string.format("  → Location: ReplicatedStorage/Blocks/%s/%s", state.category, cleanName))
end

-- Load object
local function loadObject(obj)
	if not obj then return end

	state.selectedObject = obj
	initVoxels()

	-- Try to load existing footprint (only if GridFootprint module exists)
	local GF = getGridFootprint()
	local existingFootprint = GF and GF.loadFromObject(obj) or nil
	if existingFootprint and existingFootprint.Cells and #existingFootprint.Cells > 0 then
		-- Load voxels from cells (corner-anchored, NO centering offset)
		-- Cells are stored as-is: {0,0,0}, {1,0,0}, etc.
		for _, cell in ipairs(existingFootprint.Cells) do
			local x = cell.x
			local y = cell.y
			local z = cell.z

			if x >= 0 and x < state.maxWidth and
			   y >= 0 and y < state.maxHeight and
			   z >= 0 and z < state.maxDepth then
				state.voxels[x][y][z] = true
			end
		end

		-- Debug: Check attribute value directly
		local attributeValue = obj:GetAttribute("StartFromBottom")
		print(string.format("[DEBUG] Loading - Direct attribute: %s (type: %s), Footprint.StartFromBottom: %s",
			tostring(attributeValue), type(attributeValue), tostring(existingFootprint.StartFromBottom)))

		-- Load StartFromBottom setting
		state.startFromBottom = existingFootprint.StartFromBottom or false

		-- Load OriginOffset
		local offset = existingFootprint.OriginOffset or Vector3.new(0, 0, 0)
		state.originOffsetX = offset.X
		state.originOffsetY = offset.Y
		state.originOffsetZ = offset.Z

		print(string.format("[Loaded] %s | %d voxels | Offset: (%g, %g, %g) | StartFromBottom: %s",
			obj.Name, #existingFootprint.Cells, state.originOffsetX, state.originOffsetY, state.originOffsetZ, tostring(state.startFromBottom)))
	else
		-- Reset to default for new objects
		state.startFromBottom = false
		state.originOffsetX = 0
		state.originOffsetY = 0
		state.originOffsetZ = 0
		print(string.format("[New Object] %s | Ready to configure", obj.Name))
	end

	-- Load block metadata (or defaults)
	state.displayName = obj:GetAttribute("DisplayName") or ""
	state.category = obj:GetAttribute("Category") or "Basic"
	state.priceMode = obj:GetAttribute("PriceMode") or "Coins"
	state.price = obj:GetAttribute("Price") or 10
	state.amountCost = obj:GetAttribute("AmountCost") or 1
	state.supportMultipleColors = obj:GetAttribute("SupportMultipleColors") or false
	state.supportMultipleMaterials = obj:GetAttribute("SupportMultipleMaterials") or false

	-- Load default color (stored as color name from Colors array)
	local colorName = obj:GetAttribute("DefaultColor")
	local colors = getColors()

	-- Helper function to find and set color by name
	local function setColorByName(name)
		for _, colorData in ipairs(colors) do
			if colorData.name == name then
				state.defaultColorName = colorData.name
				state.defaultColor = colorData.color
				return true
			end
		end
		return false
	end

	-- Try to load saved color, or default to White
	if colorName and type(colorName) == "string" then
		if not setColorByName(colorName) then
			-- If saved color not found, try White, else use first color
			if not setColorByName("White") and #colors > 0 then
				state.defaultColorName = colors[1].name
				state.defaultColor = colors[1].color
			end
		end
	else
		-- No saved color - default to White, or first color if White not found
		if not setColorByName("White") and #colors > 0 then
			state.defaultColorName = colors[1].name
			state.defaultColor = colors[1].color
		elseif #colors == 0 then
			-- Fallback if no colors at all
			state.defaultColorName = "White"
			state.defaultColor = Color3.fromRGB(248, 248, 248)
		end
	end

	-- Load default material (stored as material name string)
	local materialStr = obj:GetAttribute("DefaultMaterial")
	if materialStr and type(materialStr) == "string" then
		state.defaultMaterial = Enum.Material[materialStr] or Enum.Material.Plastic
	else
		state.defaultMaterial = Enum.Material.Plastic
	end

	-- Validate category
	local validCategory = false
	for _, cat in ipairs(getCategories()) do
		if cat == state.category then
			validCategory = true
			break
		end
	end
	if not validCategory then
		state.category = "Basic"
	end

	updatePreviewVoxels()
	createUI()
end

-- Create UI
function createUI()
	if not widget then return end

	-- Clear existing
	for _, child in ipairs(widget:GetChildren()) do
		child:Destroy()
	end

	local mainFrame = Instance.new("ScrollingFrame")
	mainFrame.Size = UDim2.new(1, 0, 1, 0)
	mainFrame.CanvasSize = UDim2.new(0, 0, 0, 2200)  -- Increased to accommodate color and material sections
	mainFrame.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
	mainFrame.BorderSizePixel = 0
	mainFrame.ScrollBarThickness = 8
	mainFrame.Parent = widget

	local yPos = 10

	-- Title
	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -20, 0, 30)
	title.Position = UDim2.new(0, 10, 0, yPos)
	title.BackgroundTransparency = 1
	local titleText = "3D Voxel Footprint Editor"
	if state.showBorders then
		titleText = titleText .. " [BORDER MODE]"
	end
	title.Text = titleText
	title.TextColor3 = state.showBorders and Color3.fromRGB(255, 200, 0) or Color3.fromRGB(255, 255, 255)
	title.Font = Enum.Font.Code
	title.TextSize = 18
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = mainFrame
	yPos = yPos + 40

	-- Object selection
	local objLabel = Instance.new("TextLabel")
	objLabel.Size = UDim2.new(1, -20, 0, 20)
	objLabel.Position = UDim2.new(0, 10, 0, yPos)
	objLabel.BackgroundTransparency = 1
	objLabel.Text = state.selectedObject and ("Selected: " .. state.selectedObject.Name) or "No object selected"
	objLabel.TextColor3 = state.selectedObject and Color3.fromRGB(0, 255, 100) or Color3.fromRGB(150, 150, 150)
	objLabel.Font = Enum.Font.Gotham
	objLabel.TextSize = 12
	objLabel.TextXAlignment = Enum.TextXAlignment.Left
	objLabel.Parent = mainFrame
	yPos = yPos + 25

	if not state.selectedObject then
		local hint = Instance.new("TextLabel")
		hint.Size = UDim2.new(1, -40, 0, 60)
		hint.Position = UDim2.new(0, 20, 0, yPos)
		hint.BackgroundTransparency = 1
		hint.Text = "Click any Model or Part in Workspace to start configuring its 3D footprint"
		hint.TextColor3 = Color3.fromRGB(200, 200, 200)
		hint.Font = Enum.Font.Code
		hint.TextSize = 11
		hint.TextWrapped = true
		hint.TextXAlignment = Enum.TextXAlignment.Left
		hint.Parent = mainFrame
		return
	end

	-- 3D Viewport
	local viewportLabel = Instance.new("TextLabel")
	viewportLabel.Size = UDim2.new(1, -20, 0, 20)
	viewportLabel.Position = UDim2.new(0, 10, 0, yPos)
	viewportLabel.BackgroundTransparency = 1
	viewportLabel.Text = "3D Preview:"
	viewportLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
	viewportLabel.Font = Enum.Font.Code
	viewportLabel.TextSize = 12
	viewportLabel.TextXAlignment = Enum.TextXAlignment.Left
	viewportLabel.Parent = mainFrame
	yPos = yPos + 25

	viewportFrame = Instance.new("ViewportFrame")
	viewportFrame.Size = UDim2.new(1, -20, 0, 250)
	viewportFrame.Position = UDim2.new(0, 10, 0, yPos)
	viewportFrame.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
	viewportFrame.BorderSizePixel = 1
	viewportFrame.BorderColor3 = Color3.fromRGB(80, 80, 80)
	viewportFrame.Parent = mainFrame
	yPos = yPos + 260

	updatePreviewVoxels()

	-- Camera rotation buttons
	local rotateLabel = Instance.new("TextLabel")
	rotateLabel.Size = UDim2.new(0.4, 0, 0, 25)
	rotateLabel.Position = UDim2.new(0, 10, 0, yPos)
	rotateLabel.BackgroundTransparency = 1
	rotateLabel.Text = "Rotate View:"
	rotateLabel.TextColor3 = Color3.fromRGB(180, 180, 180)
	rotateLabel.Font = Enum.Font.Gotham
	rotateLabel.TextSize = 11
	rotateLabel.TextXAlignment = Enum.TextXAlignment.Left
	rotateLabel.Parent = mainFrame

	local rotateLeft = Instance.new("TextButton")
	rotateLeft.Size = UDim2.new(0.25, -5, 0, 25)
	rotateLeft.Position = UDim2.new(0.4, 0, 0, yPos)
	rotateLeft.BackgroundColor3 = Color3.fromRGB(60, 60, 60)
	rotateLeft.BorderSizePixel = 0
	rotateLeft.Text = "◄"
	rotateLeft.TextColor3 = Color3.fromRGB(255, 255, 255)
	rotateLeft.Font = Enum.Font.Code
	rotateLeft.TextSize = 16
	rotateLeft.Parent = mainFrame

	local rotateRight = Instance.new("TextButton")
	rotateRight.Size = UDim2.new(0.25, -5, 0, 25)
	rotateRight.Position = UDim2.new(0.7, 0, 0, yPos)
	rotateRight.BackgroundColor3 = Color3.fromRGB(60, 60, 60)
	rotateRight.BorderSizePixel = 0
	rotateRight.Text = "►"
	rotateRight.TextColor3 = Color3.fromRGB(255, 255, 255)
	rotateRight.Font = Enum.Font.Code
	rotateRight.TextSize = 16
	rotateRight.Parent = mainFrame

	rotateLeft.MouseButton1Click:Connect(function()
		state.cameraAngle = state.cameraAngle - 45
		updatePreviewVoxels()
	end)

	rotateRight.MouseButton1Click:Connect(function()
		state.cameraAngle = state.cameraAngle + 45
		updatePreviewVoxels()
	end)

	yPos = yPos + 35

	-- Layer controls
	local layerLabel = Instance.new("TextLabel")
	layerLabel.Size = UDim2.new(1, -20, 0, 20)
	layerLabel.Position = UDim2.new(0, 10, 0, yPos)
	layerLabel.BackgroundTransparency = 1
	layerLabel.Text = "Layer Controls (Y-axis):"
	layerLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
	layerLabel.Font = Enum.Font.Code
	layerLabel.TextSize = 12
	layerLabel.TextXAlignment = Enum.TextXAlignment.Left
	layerLabel.Parent = mainFrame
	yPos = yPos + 25

	local layerContainer = Instance.new("Frame")
	layerContainer.Size = UDim2.new(1, -20, 0, 40)
	layerContainer.Position = UDim2.new(0, 10, 0, yPos)
	layerContainer.BackgroundTransparency = 1
	layerContainer.Parent = mainFrame

	local layerDown = Instance.new("TextButton")
	layerDown.Size = UDim2.new(0, 40, 0, 40)
	layerDown.Position = UDim2.new(0, 0, 0, 0)
	layerDown.BackgroundColor3 = state.currentLayer > 0 and Color3.fromRGB(60, 60, 60) or Color3.fromRGB(30, 30, 30)
	layerDown.BorderSizePixel = 0
	layerDown.Text = "▼"
	layerDown.TextColor3 = state.currentLayer > 0 and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(100, 100, 100)
	layerDown.Font = Enum.Font.Code
	layerDown.TextSize = 20
	layerDown.Parent = layerContainer

	local layerDisplay = Instance.new("TextLabel")
	layerDisplay.Size = UDim2.new(1, -100, 0, 40)
	layerDisplay.Position = UDim2.new(0, 50, 0, 0)
	layerDisplay.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
	layerDisplay.BorderSizePixel = 0
	layerDisplay.Text = string.format("Layer %d (Height: %d studs)", state.currentLayer, state.currentLayer * GRID_SIZE)
	layerDisplay.TextColor3 = Color3.fromRGB(0, 255, 100)
	layerDisplay.Font = Enum.Font.Code
	layerDisplay.TextSize = 14
	layerDisplay.Parent = layerContainer

	local layerUp = Instance.new("TextButton")
	layerUp.Size = UDim2.new(0, 40, 0, 40)
	layerUp.Position = UDim2.new(1, -40, 0, 0)
	layerUp.BackgroundColor3 = state.currentLayer < state.maxHeight - 1 and Color3.fromRGB(60, 60, 60) or Color3.fromRGB(30, 30, 30)
	layerUp.BorderSizePixel = 0
	layerUp.Text = "▲"
	layerUp.TextColor3 = state.currentLayer < state.maxHeight - 1 and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(100, 100, 100)
	layerUp.Font = Enum.Font.Code
	layerUp.TextSize = 20
	layerUp.Parent = layerContainer

	layerDown.MouseButton1Click:Connect(function()
		if state.currentLayer > 0 then
			state.currentLayer = state.currentLayer - 1
			updatePreviewVoxels()
			createUI()
		end
	end)

	layerUp.MouseButton1Click:Connect(function()
		if state.currentLayer < state.maxHeight - 1 then
			state.currentLayer = state.currentLayer + 1
			updatePreviewVoxels()
			createUI()
		end
	end)

	yPos = yPos + 50

	-- Grid editor
	local gridLabel = Instance.new("TextLabel")
	gridLabel.Size = UDim2.new(1, -20, 0, 20)
	gridLabel.Position = UDim2.new(0, 10, 0, yPos)
	gridLabel.BackgroundTransparency = 1
	gridLabel.Text = string.format("Click to Paint Voxels (Layer %d):", state.currentLayer)
	gridLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
	gridLabel.Font = Enum.Font.Code
	gridLabel.TextSize = 12
	gridLabel.TextXAlignment = Enum.TextXAlignment.Left
	gridLabel.Parent = mainFrame
	yPos = yPos + 25

	-- Grid (top-down view of current layer)
	local cellSize = 30  -- Smaller cells for 4x4 grid
	local gridSize = math.max(state.maxWidth, state.maxDepth)
	local gridContainer = Instance.new("Frame")
	gridContainer.Size = UDim2.new(0, cellSize * gridSize, 0, cellSize * gridSize)
	gridContainer.Position = UDim2.new(0.5, -(cellSize * gridSize) / 2, 0, yPos)
	gridContainer.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
	gridContainer.BorderSizePixel = 1
	gridContainer.BorderColor3 = Color3.fromRGB(80, 80, 80)
	gridContainer.Parent = mainFrame

	-- Create grid cells
	for x = 0, state.maxWidth - 1 do
		for z = 0, state.maxDepth - 1 do
			local cell = Instance.new("TextButton")
			cell.Size = UDim2.new(0, cellSize - 2, 0, cellSize - 2)
			cell.Position = UDim2.new(0, x * cellSize + 1, 0, z * cellSize + 1)

			local isActive = state.voxels[x][state.currentLayer][z]
			cell.BackgroundColor3 = isActive and Color3.fromRGB(0, 200, 100) or Color3.fromRGB(50, 50, 50)

			cell.BorderSizePixel = 1
			cell.BorderColor3 = Color3.fromRGB(80, 80, 80)
			cell.Text = ""
			cell.Parent = gridContainer

			cell.MouseButton1Click:Connect(function()
				toggleVoxel(x, state.currentLayer, z)
			end)
		end
	end

	yPos = yPos + cellSize * gridSize + 15

	-- Info
	local infoLabel = Instance.new("TextLabel")
	infoLabel.Size = UDim2.new(1, -20, 0, 30)
	infoLabel.Position = UDim2.new(0, 10, 0, yPos)
	infoLabel.BackgroundTransparency = 1
	infoLabel.Text = string.format("Total voxels: %d | Current layer: %d voxels",
		countVoxels(),
		(function()
			local count = 0
			for x = 0, state.maxWidth - 1 do
				for z = 0, state.maxDepth - 1 do
					if state.voxels[x][state.currentLayer][z] then
						count = count + 1
					end
				end
			end
			return count
		end)())
	infoLabel.TextColor3 = Color3.fromRGB(150, 150, 150)
	infoLabel.Font = Enum.Font.Gotham
	infoLabel.TextSize = 11
	infoLabel.TextXAlignment = Enum.TextXAlignment.Left
	infoLabel.Parent = mainFrame
	yPos = yPos + 35

	-- StartFromBottom checkbox
	local slabContainer = Instance.new("Frame")
	slabContainer.Size = UDim2.new(1, -20, 0, 50)
	slabContainer.Position = UDim2.new(0, 10, 0, yPos)
	slabContainer.BackgroundColor3 = Color3.fromRGB(35, 35, 35)
	slabContainer.BorderSizePixel = 1
	slabContainer.BorderColor3 = Color3.fromRGB(80, 80, 80)
	slabContainer.Parent = mainFrame

	local slabCheckbox = Instance.new("TextButton")
	slabCheckbox.Size = UDim2.new(0, 30, 0, 30)
	slabCheckbox.Position = UDim2.new(0, 10, 0, 10)
	slabCheckbox.BackgroundColor3 = state.startFromBottom and Color3.fromRGB(0, 200, 100) or Color3.fromRGB(60, 60, 60)
	slabCheckbox.BorderSizePixel = 1
	slabCheckbox.BorderColor3 = Color3.fromRGB(100, 100, 100)
	slabCheckbox.Text = state.startFromBottom and "✓" or ""
	slabCheckbox.TextColor3 = Color3.fromRGB(255, 255, 255)
	slabCheckbox.Font = Enum.Font.Code
	slabCheckbox.TextSize = 20
	slabCheckbox.Parent = slabContainer

	local slabLabel = Instance.new("TextLabel")
	slabLabel.Size = UDim2.new(1, -50, 0, 30)
	slabLabel.Position = UDim2.new(0, 50, 0, 10)
	slabLabel.BackgroundTransparency = 1
	slabLabel.Text = "Start From Bottom (for slabs/half-blocks)"
	slabLabel.TextColor3 = Color3.fromRGB(220, 220, 220)
	slabLabel.Font = Enum.Font.Gotham
	slabLabel.TextSize = 12
	slabLabel.TextXAlignment = Enum.TextXAlignment.Left
	slabLabel.TextWrapped = true
	slabLabel.Parent = slabContainer

	slabCheckbox.MouseButton1Click:Connect(function()
		state.startFromBottom = not state.startFromBottom
		-- Update checkbox visual without recreating UI
		slabCheckbox.BackgroundColor3 = state.startFromBottom and Color3.fromRGB(0, 200, 100) or Color3.fromRGB(60, 60, 60)
		slabCheckbox.Text = state.startFromBottom and "✓" or ""
		print(string.format("[StartFromBottom] Set to %s", tostring(state.startFromBottom)))
	end)

	yPos = yPos + 60

	-- Origin Offset Controls
	local offsetLabel = Instance.new("TextLabel")
	offsetLabel.Size = UDim2.new(1, -20, 0, 20)
	offsetLabel.Position = UDim2.new(0, 10, 0, yPos)
	offsetLabel.BackgroundTransparency = 1
	offsetLabel.Text = "Origin Offset (for non-standard sizes):"
	offsetLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
	offsetLabel.Font = Enum.Font.Code
	offsetLabel.TextSize = 12
	offsetLabel.TextXAlignment = Enum.TextXAlignment.Left
	offsetLabel.Parent = mainFrame
	yPos = yPos + 25

	-- Helper function to create offset control
	local function createOffsetControl(axis, currentValue, yPosition)
		-- First row: Label, +/- buttons, display value, reset
		local container1 = Instance.new("Frame")
		container1.Size = UDim2.new(1, -20, 0, 30)
		container1.Position = UDim2.new(0, 10, 0, yPosition)
		container1.BackgroundTransparency = 1
		container1.Parent = mainFrame

		local label = Instance.new("TextLabel")
		label.Size = UDim2.new(0, 30, 0, 30)
		label.Position = UDim2.new(0, 0, 0, 0)
		label.BackgroundTransparency = 1
		label.Text = axis .. ":"
		label.TextColor3 = Color3.fromRGB(180, 180, 180)
		label.Font = Enum.Font.Code
		label.TextSize = 14
		label.Parent = container1

		local minusBtn = Instance.new("TextButton")
		minusBtn.Size = UDim2.new(0, 40, 0, 30)
		minusBtn.Position = UDim2.new(0, 40, 0, 0)
		minusBtn.BackgroundColor3 = Color3.fromRGB(60, 60, 60)
		minusBtn.BorderSizePixel = 0
		minusBtn.Text = "-"
		minusBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		minusBtn.Font = Enum.Font.Code
		minusBtn.TextSize = 18
		minusBtn.Parent = container1

		local valueLabel = Instance.new("TextLabel")
		valueLabel.Size = UDim2.new(0, 80, 0, 30)
		valueLabel.Position = UDim2.new(0, 90, 0, 0)
		valueLabel.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
		valueLabel.BorderSizePixel = 1
		valueLabel.BorderColor3 = Color3.fromRGB(80, 80, 80)
		valueLabel.Text = string.format("%.2f", currentValue)
		valueLabel.TextColor3 = Color3.fromRGB(0, 255, 100)
		valueLabel.Font = Enum.Font.Code
		valueLabel.TextSize = 14
		valueLabel.Parent = container1

		local plusBtn = Instance.new("TextButton")
		plusBtn.Size = UDim2.new(0, 40, 0, 30)
		plusBtn.Position = UDim2.new(0, 180, 0, 0)
		plusBtn.BackgroundColor3 = Color3.fromRGB(60, 60, 60)
		plusBtn.BorderSizePixel = 0
		plusBtn.Text = "+"
		plusBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		plusBtn.Font = Enum.Font.Code
		plusBtn.TextSize = 18
		plusBtn.Parent = container1

		local resetBtn = Instance.new("TextButton")
		resetBtn.Size = UDim2.new(0, 60, 0, 30)
		resetBtn.Position = UDim2.new(0, 230, 0, 0)
		resetBtn.BackgroundColor3 = Color3.fromRGB(80, 80, 60)
		resetBtn.BorderSizePixel = 0
		resetBtn.Text = "Reset"
		resetBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		resetBtn.Font = Enum.Font.Gotham
		resetBtn.TextSize = 11
		resetBtn.Parent = container1

		-- Second row: Manual input
		local container2 = Instance.new("Frame")
		container2.Size = UDim2.new(1, -20, 0, 30)
		container2.Position = UDim2.new(0, 10, 0, yPosition + 35)
		container2.BackgroundTransparency = 1
		container2.Parent = mainFrame

		local manualLabel = Instance.new("TextLabel")
		manualLabel.Size = UDim2.new(0, 70, 0, 30)
		manualLabel.Position = UDim2.new(0, 40, 0, 0)
		manualLabel.BackgroundTransparency = 1
		manualLabel.Text = "Manual:"
		manualLabel.TextColor3 = Color3.fromRGB(150, 150, 150)
		manualLabel.Font = Enum.Font.Gotham
		manualLabel.TextSize = 11
		manualLabel.TextXAlignment = Enum.TextXAlignment.Left
		manualLabel.Parent = container2

		local manualInput = Instance.new("TextBox")
		manualInput.Size = UDim2.new(0, 100, 0, 30)
		manualInput.Position = UDim2.new(0, 110, 0, 0)
		manualInput.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
		manualInput.BorderSizePixel = 1
		manualInput.BorderColor3 = Color3.fromRGB(100, 100, 100)
		manualInput.Text = string.format("%.2f", currentValue)
		manualInput.TextColor3 = Color3.fromRGB(255, 255, 255)
		manualInput.Font = Enum.Font.GothamMedium
		manualInput.TextSize = 13
		manualInput.ClearTextOnFocus = false
		manualInput.Parent = container2

		local applyBtn = Instance.new("TextButton")
		applyBtn.Size = UDim2.new(0, 60, 0, 30)
		applyBtn.Position = UDim2.new(0, 220, 0, 0)
		applyBtn.BackgroundColor3 = Color3.fromRGB(0, 150, 80)
		applyBtn.BorderSizePixel = 0
		applyBtn.Text = "Apply"
		applyBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		applyBtn.Font = Enum.Font.Code
		applyBtn.TextSize = 11
		applyBtn.Parent = container2

		-- Helper to get current value
		local function getCurrentValue()
			if axis == "X" then return state.originOffsetX
			elseif axis == "Y" then return state.originOffsetY
			else return state.originOffsetZ end
		end

		-- Helper to update display without recreating UI
		local function updateDisplay()
			local val = getCurrentValue()
			valueLabel.Text = string.format("%.2f", val)
			manualInput.Text = string.format("%.2f", val)
			updatePreviewVoxels()
		end

		-- Connect buttons
		minusBtn.MouseButton1Click:Connect(function()
			if axis == "X" then
				state.originOffsetX = state.originOffsetX - 0.5
			elseif axis == "Y" then
				state.originOffsetY = state.originOffsetY - 0.5
			elseif axis == "Z" then
				state.originOffsetZ = state.originOffsetZ - 0.5
			end
			updateDisplay()
		end)

		plusBtn.MouseButton1Click:Connect(function()
			if axis == "X" then
				state.originOffsetX = state.originOffsetX + 0.5
			elseif axis == "Y" then
				state.originOffsetY = state.originOffsetY + 0.5
			elseif axis == "Z" then
				state.originOffsetZ = state.originOffsetZ + 0.5
			end
			updateDisplay()
		end)

		resetBtn.MouseButton1Click:Connect(function()
			if axis == "X" then
				state.originOffsetX = 0
			elseif axis == "Y" then
				state.originOffsetY = 0
			elseif axis == "Z" then
				state.originOffsetZ = 0
			end
			updateDisplay()
		end)

		-- Apply manual input
		applyBtn.MouseButton1Click:Connect(function()
			local value = tonumber(manualInput.Text)
			if value then
				if axis == "X" then
					state.originOffsetX = value
				elseif axis == "Y" then
					state.originOffsetY = value
				elseif axis == "Z" then
					state.originOffsetZ = value
				end
				updateDisplay()
			else
				warn("Invalid number: " .. manualInput.Text)
				manualInput.Text = string.format("%.2f", getCurrentValue())
			end
		end)

		-- Allow Enter key to apply
		manualInput.FocusLost:Connect(function(enterPressed)
			if enterPressed then
				applyBtn.MouseButton1Click:Fire()
			end
		end)
	end

	-- Create offset controls for X, Y, Z (each takes 70px: 30px + 35px + 5px spacing)
	createOffsetControl("X", state.originOffsetX, yPos)
	yPos = yPos + 70

	createOffsetControl("Y", state.originOffsetY, yPos)
	yPos = yPos + 70

	createOffsetControl("Z", state.originOffsetZ, yPos)
	yPos = yPos + 75

	-- ============================================
	-- BLOCK METADATA SECTION
	-- ============================================
	local metadataLabel = Instance.new("TextLabel")
	metadataLabel.Size = UDim2.new(1, -20, 0, 22)
	metadataLabel.Position = UDim2.new(0, 10, 0, yPos)
	metadataLabel.BackgroundColor3 = Color3.fromRGB(60, 60, 80)
	metadataLabel.BorderSizePixel = 0
	metadataLabel.Text = "  Block Metadata"
	metadataLabel.TextColor3 = Color3.fromRGB(240, 240, 240)
	metadataLabel.Font = Enum.Font.GothamBold
	metadataLabel.TextSize = 12
	metadataLabel.TextXAlignment = Enum.TextXAlignment.Left
	metadataLabel.Parent = mainFrame
	yPos = yPos + 27

	-- Display Name input
	local nameContainer = Instance.new("Frame")
	nameContainer.Size = UDim2.new(1, -20, 0, 35)
	nameContainer.Position = UDim2.new(0, 10, 0, yPos)
	nameContainer.BackgroundTransparency = 1
	nameContainer.Parent = mainFrame

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Size = UDim2.new(0, 100, 0, 35)
	nameLabel.Position = UDim2.new(0, 0, 0, 0)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Text = "Display Name:"
	nameLabel.TextColor3 = Color3.fromRGB(180, 180, 180)
	nameLabel.Font = Enum.Font.Gotham
	nameLabel.TextSize = 12
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	nameLabel.Parent = nameContainer

	local nameInput = Instance.new("TextBox")
	nameInput.Size = UDim2.new(1, -110, 0, 30)
	nameInput.Position = UDim2.new(0, 105, 0, 2)
	nameInput.BackgroundColor3 = Color3.fromRGB(50, 50, 50)
	nameInput.BorderSizePixel = 1
	nameInput.BorderColor3 = Color3.fromRGB(100, 100, 100)
	nameInput.Text = state.displayName ~= "" and state.displayName or (state.selectedObject and state.selectedObject.Name or "")
	nameInput.PlaceholderText = "Enter display name..."
	nameInput.TextColor3 = Color3.fromRGB(255, 255, 255)
	nameInput.PlaceholderColor3 = Color3.fromRGB(120, 120, 120)
	nameInput.Font = Enum.Font.GothamMedium
	nameInput.TextSize = 13
	nameInput.ClearTextOnFocus = false
	nameInput.Parent = nameContainer

	nameInput.FocusLost:Connect(function()
		state.displayName = nameInput.Text
	end)

	yPos = yPos + 40

	-- Category dropdown (as buttons)
	local catLabel = Instance.new("TextLabel")
	catLabel.Size = UDim2.new(1, -20, 0, 20)
	catLabel.Position = UDim2.new(0, 10, 0, yPos)
	catLabel.BackgroundTransparency = 1
	catLabel.Text = "Category:"
	catLabel.TextColor3 = Color3.fromRGB(180, 180, 180)
	catLabel.Font = Enum.Font.Gotham
	catLabel.TextSize = 12
	catLabel.TextXAlignment = Enum.TextXAlignment.Left
	catLabel.Parent = mainFrame
	yPos = yPos + 25

	local catContainer = Instance.new("Frame")
	catContainer.Size = UDim2.new(1, -20, 0, 35)
	catContainer.Position = UDim2.new(0, 10, 0, yPos)
	catContainer.BackgroundTransparency = 1
	catContainer.Parent = mainFrame

	local catButtons = {}
	local categories = getCategories()
	local catBtnWidth = math.floor((widget.AbsoluteSize.X - 30) / #categories)
	for i, cat in ipairs(categories) do
		local catBtn = Instance.new("TextButton")
		catBtn.Name = cat
		catBtn.Size = UDim2.new(0, catBtnWidth - 4, 0, 30)
		catBtn.Position = UDim2.new(0, (i - 1) * catBtnWidth, 0, 0)
		catBtn.BackgroundColor3 = state.category == cat and Color3.fromRGB(0, 150, 100) or Color3.fromRGB(60, 60, 60)
		catBtn.BorderSizePixel = 0
		catBtn.Text = cat
		catBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		catBtn.Font = Enum.Font.Gotham
		catBtn.TextSize = 10
		catBtn.TextScaled = #cat > 8
		catBtn.Parent = catContainer
		catButtons[cat] = catBtn

		catBtn.MouseButton1Click:Connect(function()
			-- Update state
			state.category = cat
			-- Update button visuals without recreating UI
			for catName, btn in pairs(catButtons) do
				btn.BackgroundColor3 = catName == cat and Color3.fromRGB(0, 150, 100) or Color3.fromRGB(60, 60, 60)
			end
		end)
	end

	yPos = yPos + 40

	-- Price Mode Selection (Free / Coins / Amount)
	local priceModeLabel = Instance.new("TextLabel")
	priceModeLabel.Size = UDim2.new(1, -20, 0, 20)
	priceModeLabel.Position = UDim2.new(0, 10, 0, yPos)
	priceModeLabel.BackgroundTransparency = 1
	priceModeLabel.Text = "Cost Type:"
	priceModeLabel.TextColor3 = Color3.fromRGB(180, 180, 180)
	priceModeLabel.Font = Enum.Font.Gotham
	priceModeLabel.TextSize = 12
	priceModeLabel.TextXAlignment = Enum.TextXAlignment.Left
	priceModeLabel.Parent = mainFrame
	yPos = yPos + 25

	local priceModeContainer = Instance.new("Frame")
	priceModeContainer.Size = UDim2.new(1, -20, 0, 30)
	priceModeContainer.Position = UDim2.new(0, 10, 0, yPos)
	priceModeContainer.BackgroundTransparency = 1
	priceModeContainer.Parent = mainFrame

	local priceModes = {"None", "Coins", "Amount"}
	local priceModeButtons = {}
	local modeBtnWidth = math.floor((widget.AbsoluteSize.X - 30) / 3)

	for i, mode in ipairs(priceModes) do
		local modeBtn = Instance.new("TextButton")
		modeBtn.Name = mode
		modeBtn.Size = UDim2.new(0, modeBtnWidth - 4, 0, 28)
		modeBtn.Position = UDim2.new(0, (i - 1) * modeBtnWidth, 0, 0)
		modeBtn.BackgroundColor3 = state.priceMode == mode and Color3.fromRGB(0, 150, 100) or Color3.fromRGB(60, 60, 60)
		modeBtn.BorderSizePixel = 0
		modeBtn.Text = mode == "None" and "Free" or mode
		modeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		modeBtn.Font = Enum.Font.GothamBold
		modeBtn.TextSize = 11
		modeBtn.Parent = priceModeContainer
		priceModeButtons[mode] = modeBtn

		modeBtn.MouseButton1Click:Connect(function()
			state.priceMode = mode
			-- Recreate UI to show/hide appropriate inputs
			createUI()
		end)
	end

	yPos = yPos + 35

	-- Show Coins input only if priceMode is "Coins"
	if state.priceMode == "Coins" then
		local priceContainer = Instance.new("Frame")
		priceContainer.Size = UDim2.new(1, -20, 0, 35)
		priceContainer.Position = UDim2.new(0, 10, 0, yPos)
		priceContainer.BackgroundTransparency = 1
		priceContainer.Parent = mainFrame

		local priceLabel = Instance.new("TextLabel")
		priceLabel.Size = UDim2.new(0, 60, 0, 35)
		priceLabel.Position = UDim2.new(0, 0, 0, 0)
		priceLabel.BackgroundTransparency = 1
		priceLabel.Text = "Price:"
		priceLabel.TextColor3 = Color3.fromRGB(180, 180, 180)
		priceLabel.Font = Enum.Font.Gotham
		priceLabel.TextSize = 12
		priceLabel.TextXAlignment = Enum.TextXAlignment.Left
		priceLabel.Parent = priceContainer

		local priceInput = Instance.new("TextBox")
		priceInput.Size = UDim2.new(0, 80, 0, 30)
		priceInput.Position = UDim2.new(0, 60, 0, 2)
		priceInput.BackgroundColor3 = Color3.fromRGB(50, 50, 50)
		priceInput.BorderSizePixel = 1
		priceInput.BorderColor3 = Color3.fromRGB(100, 100, 100)
		priceInput.Text = tostring(state.price)
		priceInput.TextColor3 = Color3.fromRGB(255, 215, 0)
		priceInput.Font = Enum.Font.GothamMedium
		priceInput.TextSize = 14
		priceInput.ClearTextOnFocus = false
		priceInput.Parent = priceContainer

		local priceCurrency = Instance.new("TextLabel")
		priceCurrency.Size = UDim2.new(0, 50, 0, 30)
		priceCurrency.Position = UDim2.new(0, 145, 0, 2)
		priceCurrency.BackgroundTransparency = 1
		priceCurrency.Text = "coins"
		priceCurrency.TextColor3 = Color3.fromRGB(150, 150, 150)
		priceCurrency.Font = Enum.Font.Gotham
		priceCurrency.TextSize = 11
		priceCurrency.TextXAlignment = Enum.TextXAlignment.Left
		priceCurrency.Parent = priceContainer

		priceInput.FocusLost:Connect(function()
			local value = tonumber(priceInput.Text)
			if value and value >= 0 then
				state.price = math.floor(value)
			else
				priceInput.Text = tostring(state.price)
			end
		end)

		yPos = yPos + 40

	-- Show Amount input only if priceMode is "Amount"
	elseif state.priceMode == "Amount" then
		local amountContainer = Instance.new("Frame")
		amountContainer.Size = UDim2.new(1, -20, 0, 35)
		amountContainer.Position = UDim2.new(0, 10, 0, yPos)
		amountContainer.BackgroundTransparency = 1
		amountContainer.Parent = mainFrame

		local amountLabel = Instance.new("TextLabel")
		amountLabel.Size = UDim2.new(0, 60, 0, 35)
		amountLabel.Position = UDim2.new(0, 0, 0, 0)
		amountLabel.BackgroundTransparency = 1
		amountLabel.Text = "Costs:"
		amountLabel.TextColor3 = Color3.fromRGB(180, 180, 180)
		amountLabel.Font = Enum.Font.Gotham
		amountLabel.TextSize = 12
		amountLabel.TextXAlignment = Enum.TextXAlignment.Left
		amountLabel.Parent = amountContainer

		local amountInput = Instance.new("TextBox")
		amountInput.Size = UDim2.new(0, 50, 0, 30)
		amountInput.Position = UDim2.new(0, 60, 0, 2)
		amountInput.BackgroundColor3 = Color3.fromRGB(50, 50, 50)
		amountInput.BorderSizePixel = 1
		amountInput.BorderColor3 = Color3.fromRGB(100, 100, 100)
		amountInput.Text = tostring(state.amountCost)
		amountInput.TextColor3 = Color3.fromRGB(100, 200, 255)
		amountInput.Font = Enum.Font.GothamMedium
		amountInput.TextSize = 14
		amountInput.ClearTextOnFocus = false
		amountInput.Parent = amountContainer

		local amountSuffix = Instance.new("TextLabel")
		amountSuffix.Size = UDim2.new(0, 150, 0, 30)
		amountSuffix.Position = UDim2.new(0, 115, 0, 2)
		amountSuffix.BackgroundTransparency = 1
		amountSuffix.Text = "from inventory"
		amountSuffix.TextColor3 = Color3.fromRGB(150, 150, 150)
		amountSuffix.Font = Enum.Font.Gotham
		amountSuffix.TextSize = 11
		amountSuffix.TextXAlignment = Enum.TextXAlignment.Left
		amountSuffix.Parent = amountContainer

		amountInput.FocusLost:Connect(function()
			local value = tonumber(amountInput.Text)
			if value and value >= 1 then
				state.amountCost = math.floor(value)
			else
				amountInput.Text = tostring(state.amountCost)
			end
		end)

		yPos = yPos + 40
	end

	-- supportMultipleColors checkbox
	local colorsContainer = Instance.new("Frame")
	colorsContainer.Size = UDim2.new(1, -20, 0, 35)
	colorsContainer.Position = UDim2.new(0, 10, 0, yPos)
	colorsContainer.BackgroundTransparency = 1
	colorsContainer.Parent = mainFrame

	local colorsCheckbox = Instance.new("TextButton")
	colorsCheckbox.Size = UDim2.new(0, 25, 0, 25)
	colorsCheckbox.Position = UDim2.new(0, 0, 0, 5)
	colorsCheckbox.BackgroundColor3 = state.supportMultipleColors and Color3.fromRGB(0, 180, 100) or Color3.fromRGB(60, 60, 60)
	colorsCheckbox.BorderSizePixel = 1
	colorsCheckbox.BorderColor3 = Color3.fromRGB(100, 100, 100)
	colorsCheckbox.Text = state.supportMultipleColors and "✓" or ""
	colorsCheckbox.TextColor3 = Color3.fromRGB(255, 255, 255)
	colorsCheckbox.Font = Enum.Font.Code
	colorsCheckbox.TextSize = 16
	colorsCheckbox.Parent = colorsContainer

	local colorsLabel = Instance.new("TextLabel")
	colorsLabel.Size = UDim2.new(1, -35, 0, 35)
	colorsLabel.Position = UDim2.new(0, 35, 0, 0)
	colorsLabel.BackgroundTransparency = 1
	colorsLabel.Text = "Support Multiple Colors (show color picker in Config)"
	colorsLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
	colorsLabel.Font = Enum.Font.Gotham
	colorsLabel.TextSize = 11
	colorsLabel.TextXAlignment = Enum.TextXAlignment.Left
	colorsLabel.TextWrapped = true
	colorsLabel.Parent = colorsContainer

	colorsCheckbox.MouseButton1Click:Connect(function()
		state.supportMultipleColors = not state.supportMultipleColors
		-- Set default to white when disabled
		if not state.supportMultipleColors then
			-- Find "White" color in colors array
			local colors = getColors()
			for _, colorData in ipairs(colors) do
				if colorData.name == "White" then
					state.defaultColorName = colorData.name
					state.defaultColor = colorData.color
					break
				end
			end
		end
		-- Recreate UI to show/hide color section
		createUI()
	end)

	yPos = yPos + 40

	-- supportMultipleMaterials checkbox
	local materialsContainer = Instance.new("Frame")
	materialsContainer.Size = UDim2.new(1, -20, 0, 35)
	materialsContainer.Position = UDim2.new(0, 10, 0, yPos)
	materialsContainer.BackgroundTransparency = 1
	materialsContainer.Parent = mainFrame

	local materialsCheckbox = Instance.new("TextButton")
	materialsCheckbox.Size = UDim2.new(0, 25, 0, 25)
	materialsCheckbox.Position = UDim2.new(0, 0, 0, 5)
	materialsCheckbox.BackgroundColor3 = state.supportMultipleMaterials and Color3.fromRGB(0, 180, 100) or Color3.fromRGB(60, 60, 60)
	materialsCheckbox.BorderSizePixel = 1
	materialsCheckbox.BorderColor3 = Color3.fromRGB(100, 100, 100)
	materialsCheckbox.Text = state.supportMultipleMaterials and "✓" or ""
	materialsCheckbox.TextColor3 = Color3.fromRGB(255, 255, 255)
	materialsCheckbox.Font = Enum.Font.Code
	materialsCheckbox.TextSize = 16
	materialsCheckbox.Parent = materialsContainer

	local materialsLabel = Instance.new("TextLabel")
	materialsLabel.Size = UDim2.new(1, -35, 0, 35)
	materialsLabel.Position = UDim2.new(0, 35, 0, 0)
	materialsLabel.BackgroundTransparency = 1
	materialsLabel.Text = "Support Multiple Materials (show material picker in Config)"
	materialsLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
	materialsLabel.Font = Enum.Font.Gotham
	materialsLabel.TextSize = 11
	materialsLabel.TextXAlignment = Enum.TextXAlignment.Left
	materialsLabel.TextWrapped = true
	materialsLabel.Parent = materialsContainer

	materialsCheckbox.MouseButton1Click:Connect(function()
		state.supportMultipleMaterials = not state.supportMultipleMaterials
		-- Set default to Plastic when disabled
		if not state.supportMultipleMaterials then
			state.defaultMaterial = Enum.Material.Plastic
		end
		-- Recreate UI to show/hide material section
		createUI()
	end)

	yPos = yPos + 45

	-- ============================================
	-- DEFAULT COLOR SECTION (only if supportMultipleColors is enabled)
	-- ============================================
	if state.supportMultipleColors then
		local colorSectionLabel = Instance.new("TextLabel")
		colorSectionLabel.Size = UDim2.new(1, -20, 0, 20)
		colorSectionLabel.Position = UDim2.new(0, 10, 0, yPos)
		colorSectionLabel.BackgroundColor3 = Color3.fromRGB(45, 45, 50)
		colorSectionLabel.BorderSizePixel = 0
		colorSectionLabel.Text = "  Default Color"
		colorSectionLabel.TextColor3 = Color3.fromRGB(220, 220, 220)
		colorSectionLabel.Font = Enum.Font.GothamBold
		colorSectionLabel.TextSize = 11
		colorSectionLabel.TextXAlignment = Enum.TextXAlignment.Left
		colorSectionLabel.Parent = mainFrame
		yPos = yPos + 25

		-- Get colors from ReplicatedStorage and add default colors at the beginning
		local colors = getColors()

		-- Add default White and Gray colors at the beginning
		local defaultColors = {
			{name = "White", color = Color3.fromRGB(248, 248, 248)},
			{name = "Light gray", color = Color3.fromRGB(163, 162, 165)},
		}

		-- Merge default colors with loaded colors (avoid duplicates)
		local allColors = {}
		for _, defaultColor in ipairs(defaultColors) do
			table.insert(allColors, defaultColor)
		end
		for _, loadedColor in ipairs(colors) do
			local isDuplicate = false
			for _, existingColor in ipairs(allColors) do
				if existingColor.name == loadedColor.name then
					isDuplicate = true
					break
				end
			end
			if not isDuplicate then
				table.insert(allColors, loadedColor)
			end
		end

		-- Compact color cubes (6 per row)
		local colorsPerRow = 6
		local colorCubeSize = 28
		local colorSpacing = 3

		local colorsContainer = Instance.new("Frame")
		local totalRows = math.ceil(#allColors / colorsPerRow)
		colorsContainer.Size = UDim2.new(1, -20, 0, totalRows * (colorCubeSize + colorSpacing))
		colorsContainer.Position = UDim2.new(0, 10, 0, yPos)
		colorsContainer.BackgroundTransparency = 1
		colorsContainer.Parent = mainFrame

		local colorButtons = {}
		for i, colorData in ipairs(allColors) do
			local row = math.floor((i - 1) / colorsPerRow)
			local col = (i - 1) % colorsPerRow

			local colorBtn = Instance.new("TextButton")
			colorBtn.Name = colorData.name
			colorBtn.Size = UDim2.new(0, colorCubeSize, 0, colorCubeSize)
			colorBtn.Position = UDim2.new(0, col * (colorCubeSize + colorSpacing), 0, row * (colorCubeSize + colorSpacing))
			colorBtn.BackgroundColor3 = colorData.color
			colorBtn.BorderSizePixel = 2
			colorBtn.BorderColor3 = state.defaultColorName == colorData.name and Color3.fromRGB(0, 255, 100) or Color3.fromRGB(80, 80, 80)
			colorBtn.Text = ""
			colorBtn.AutoButtonColor = false
			colorBtn.Parent = colorsContainer
			colorButtons[colorData.name] = colorBtn

			-- Tooltip on hover
			local tooltip = Instance.new("TextLabel")
			tooltip.Size = UDim2.new(0, 100, 0, 20)
			tooltip.Position = UDim2.new(0.5, -50, 1, 5)
			tooltip.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
			tooltip.BorderSizePixel = 1
			tooltip.BorderColor3 = Color3.fromRGB(100, 100, 100)
			tooltip.Text = colorData.name
			tooltip.TextColor3 = Color3.fromRGB(255, 255, 255)
			tooltip.Font = Enum.Font.Gotham
			tooltip.TextSize = 9
			tooltip.Visible = false
			tooltip.Parent = colorBtn

			colorBtn.MouseEnter:Connect(function()
				tooltip.Visible = true
			end)

			colorBtn.MouseLeave:Connect(function()
				tooltip.Visible = false
			end)

			colorBtn.MouseButton1Click:Connect(function()
				-- Update state
				state.defaultColorName = colorData.name
				state.defaultColor = colorData.color
				-- Update button visuals (green border for selected)
				for cName, btn in pairs(colorButtons) do
					btn.BorderColor3 = cName == colorData.name and Color3.fromRGB(0, 255, 100) or Color3.fromRGB(80, 80, 80)
				end
				-- Update 3D preview to show new color
				updatePreviewVoxels()
			end)
		end

		yPos = yPos + colorsContainer.AbsoluteSize.Y + 10
	end

	-- ============================================
	-- DEFAULT MATERIAL SECTION (only if supportMultipleMaterials is enabled)
	-- ============================================
	if state.supportMultipleMaterials then
		local materialSectionLabel = Instance.new("TextLabel")
		materialSectionLabel.Size = UDim2.new(1, -20, 0, 20)
		materialSectionLabel.Position = UDim2.new(0, 10, 0, yPos)
		materialSectionLabel.BackgroundColor3 = Color3.fromRGB(45, 45, 50)
		materialSectionLabel.BorderSizePixel = 0
		materialSectionLabel.Text = "  Default Material"
		materialSectionLabel.TextColor3 = Color3.fromRGB(220, 220, 220)
		materialSectionLabel.Font = Enum.Font.GothamBold
		materialSectionLabel.TextSize = 11
		materialSectionLabel.TextXAlignment = Enum.TextXAlignment.Left
		materialSectionLabel.Parent = mainFrame
		yPos = yPos + 25

		-- Common materials list (compact)
		local materials = {
			"Plastic", "Wood", "Slate", "Concrete", "Metal", "Brick",
			"Grass", "Sand", "Fabric", "SmoothPlastic", "WoodPlanks", "Glass",
			"Marble", "Granite", "Cobblestone", "Neon", "Ice", "Foil"
		}

		-- Compact material buttons (4 per row)
		local materialsPerRow = 4
		local materialBtnWidth = math.floor((widget.AbsoluteSize.X - 40) / materialsPerRow)
		local materialBtnHeight = 22
		local materialSpacing = 3

		local materialsContainer = Instance.new("Frame")
		local totalRows = math.ceil(#materials / materialsPerRow)
		materialsContainer.Size = UDim2.new(1, -20, 0, totalRows * (materialBtnHeight + materialSpacing) - materialSpacing)
		materialsContainer.Position = UDim2.new(0, 10, 0, yPos)
		materialsContainer.BackgroundTransparency = 1
		materialsContainer.Parent = mainFrame

		local materialButtons = {}
		for i, matName in ipairs(materials) do
			local row = math.floor((i - 1) / materialsPerRow)
			local col = (i - 1) % materialsPerRow

			local matBtn = Instance.new("TextButton")
			matBtn.Name = matName
			matBtn.Size = UDim2.new(0, materialBtnWidth - materialSpacing, 0, materialBtnHeight)
			matBtn.Position = UDim2.new(0, col * materialBtnWidth, 0, row * (materialBtnHeight + materialSpacing))
			matBtn.BackgroundColor3 = state.defaultMaterial.Name == matName and Color3.fromRGB(0, 180, 100) or Color3.fromRGB(55, 55, 60)
			matBtn.BorderSizePixel = 1
			matBtn.BorderColor3 = state.defaultMaterial.Name == matName and Color3.fromRGB(0, 255, 100) or Color3.fromRGB(70, 70, 75)
			matBtn.Text = matName
			matBtn.TextColor3 = Color3.fromRGB(230, 230, 230)
			matBtn.Font = Enum.Font.Gotham
			matBtn.TextSize = 8
			matBtn.AutoButtonColor = false
			matBtn.Parent = materialsContainer
			materialButtons[matName] = matBtn

			matBtn.MouseButton1Click:Connect(function()
				-- Update state
				state.defaultMaterial = Enum.Material[matName]
				-- Update button visuals (green for selected)
				for mName, btn in pairs(materialButtons) do
					local isSelected = mName == matName
					btn.BackgroundColor3 = isSelected and Color3.fromRGB(0, 180, 100) or Color3.fromRGB(55, 55, 60)
					btn.BorderColor3 = isSelected and Color3.fromRGB(0, 255, 100) or Color3.fromRGB(70, 70, 75)
				end
				-- Update 3D preview to show new material
				updatePreviewVoxels()
			end)
		end

		yPos = yPos + materialsContainer.AbsoluteSize.Y + 10
	end

	-- ============================================
	-- END BLOCK METADATA SECTION
	-- ============================================

	-- Buttons
	local clearBtn = Instance.new("TextButton")
	clearBtn.Size = UDim2.new(0.48, -10, 0, 35)
	clearBtn.Position = UDim2.new(0, 10, 0, yPos)
	clearBtn.BackgroundColor3 = Color3.fromRGB(200, 60, 60)
	clearBtn.BorderSizePixel = 0
	clearBtn.Text = "Clear All"
	clearBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	clearBtn.Font = Enum.Font.Code
	clearBtn.TextSize = 14
	clearBtn.Parent = mainFrame

	clearBtn.MouseButton1Click:Connect(function()
		initVoxels()
		updatePreviewVoxels()
		createUI()
	end)

	local saveBtn = Instance.new("TextButton")
	saveBtn.Size = UDim2.new(1, -20, 0, 45)
	saveBtn.Position = UDim2.new(0, 10, 0, yPos + 45)
	saveBtn.BackgroundColor3 = Color3.fromRGB(0, 200, 100)
	saveBtn.BorderSizePixel = 0
	saveBtn.Text = "Save 3D Footprint"
	saveBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	saveBtn.Font = Enum.Font.Code
	saveBtn.TextSize = 16
	saveBtn.Parent = mainFrame

	saveBtn.MouseButton1Click:Connect(function()
		saveFootprint()
	end)
end

-- Create widget
local widgetInfo = DockWidgetPluginGuiInfo.new(
	Enum.InitialDockState.Float,
	false,
	false,
	450,
	900,
	400,
	700
)

widget = plugin:CreateDockWidgetPluginGui("FootprintEditor3D", widgetInfo)
widget.Title = "3D Voxel Footprint Editor"

-- Button toggle
button.Click:Connect(function()
	widget.Enabled = not widget.Enabled
	if widget.Enabled then
		initVoxels()
		createUI()
	end
end)

-- Auto-selection
game:GetService("Selection").SelectionChanged:Connect(function()
	if not widget.Enabled then return end

	local selection = game:GetService("Selection"):Get()
	if #selection > 0 then
		local obj = selection[1]
		if obj:IsA("Model") or obj:IsA("BasePart") then
			loadObject(obj)
		end
	end
end)

-- Keyboard input handling (P key for border toggle)
UserInputService.InputBegan:Connect(function(input, gameProcessed)
	-- Only handle when widget is open and not processing game input
	if not widget.Enabled or gameProcessed then return end

	if input.KeyCode == Enum.KeyCode.P then
		state.showBorders = not state.showBorders
		print(state.showBorders and "[BORDER MODE ON] Showing borders only" or "[BORDER MODE OFF] Showing transparent object")
		updatePreviewVoxels()
		createUI()
	end
end)

-- Initialize
initVoxels()
createUI()

print("[3D Voxel Footprint Editor] Plugin loaded - Click objects to configure")
print("Press P to toggle Border Mode (shows borders instead of transparent object)")
