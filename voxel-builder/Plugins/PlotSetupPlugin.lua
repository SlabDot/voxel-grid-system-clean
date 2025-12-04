--[[
	Plot Setup Plugin for Roblox Studio
	Creates and configures plots with pre-made grid visualization

	To install:
	1. Save this file as PlotSetupPlugin.lua
	2. Put it in your Roblox Studio plugins folder:
	   - Windows: %LOCALAPPDATA%\Roblox\Plugins
	   - Mac: ~/Documents/Roblox/Plugins
	3. Restart Studio

	Or paste into a Script in ServerStorage and right-click -> Save as Local Plugin
]]

local Selection = game:GetService("Selection")
local ChangeHistoryService = game:GetService("ChangeHistoryService")

-- Configuration
local GRID_SIZE = 4 -- Must match GridCore.GRID_SIZE
local DEFAULT_PLOT_SIZE = Vector3.new(80, 4, 80) -- Default plot dimensions
local DEFAULT_HEIGHT_CELLS = 10 -- How many cells high the grid shows

local LINE_THICKNESS = 0.1
local LINE_COLOR = Color3.fromRGB(80, 120, 200)
local LINE_TRANSPARENCY = 0.6
local PILLAR_COLOR = Color3.fromRGB(100, 150, 255)

-- Create toolbar and buttons
local toolbar = plugin:CreateToolbar("Plot Setup")

local createPlotButton = toolbar:CreateButton(
	"Create Plot",
	"Creates a new buildable plot with grid",
	"rbxassetid://6031091004" -- Grid icon
)

local addGridButton = toolbar:CreateButton(
	"Add Grid to Selection",
	"Adds grid visualization to selected part/model",
	"rbxassetid://6031068420" -- Plus icon
)

local removeGridButton = toolbar:CreateButton(
	"Remove Grid",
	"Removes grid visualization from selected plot",
	"rbxassetid://6031068433" -- Minus icon
)

local configButton = toolbar:CreateButton(
	"Configure Plot",
	"Configure grid settings for selected plot",
	"rbxassetid://6031068430" -- Settings icon
)

--[[
	Creates the grid lines for a plot
	@param parent - The folder/model to parent grid to
	@param originX, originY, originZ - Grid origin (corner)
	@param cellsX, cellsY, cellsZ - Number of cells in each direction
]]
local function createGridVisualization(parent, originX, originY, originZ, cellsX, cellsY, cellsZ)
	local gridFolder = Instance.new("Folder")
	gridFolder.Name = "GridVisualization"
	gridFolder.Parent = parent

	-- Add attribute to mark this as a grid
	gridFolder:SetAttribute("IsGrid", true)
	gridFolder:SetAttribute("CellsX", cellsX)
	gridFolder:SetAttribute("CellsY", cellsY)
	gridFolder:SetAttribute("CellsZ", cellsZ)

	local worldWidth = cellsX * GRID_SIZE
	local worldDepth = cellsZ * GRID_SIZE
	local worldHeight = cellsY * GRID_SIZE

	-- Floor grid - X direction lines
	for z = 0, cellsZ do
		local line = Instance.new("Part")
		line.Name = "FloorLine_X_" .. z
		line.Size = Vector3.new(worldWidth, LINE_THICKNESS, LINE_THICKNESS)
		line.Position = Vector3.new(
			originX + worldWidth / 2,
			originY,
			originZ + z * GRID_SIZE
		)
		line.Anchored = true
		line.CanCollide = false
		line.CastShadow = false
		line.Color = LINE_COLOR
		line.Transparency = LINE_TRANSPARENCY
		line.Material = Enum.Material.Neon
		line.Locked = true
		line.Parent = gridFolder
	end

	-- Floor grid - Z direction lines
	for x = 0, cellsX do
		local line = Instance.new("Part")
		line.Name = "FloorLine_Z_" .. x
		line.Size = Vector3.new(LINE_THICKNESS, LINE_THICKNESS, worldDepth)
		line.Position = Vector3.new(
			originX + x * GRID_SIZE,
			originY,
			originZ + worldDepth / 2
		)
		line.Anchored = true
		line.CanCollide = false
		line.CastShadow = false
		line.Color = LINE_COLOR
		line.Transparency = LINE_TRANSPARENCY
		line.Material = Enum.Material.Neon
		line.Locked = true
		line.Parent = gridFolder
	end

	-- Vertical pillars at corners only (less clutter)
	local corners = {
		{0, 0}, {cellsX, 0}, {0, cellsZ}, {cellsX, cellsZ}
	}
	for _, corner in ipairs(corners) do
		local pillar = Instance.new("Part")
		pillar.Name = "Pillar_" .. corner[1] .. "_" .. corner[2]
		pillar.Size = Vector3.new(LINE_THICKNESS * 2, worldHeight, LINE_THICKNESS * 2)
		pillar.Position = Vector3.new(
			originX + corner[1] * GRID_SIZE,
			originY + worldHeight / 2,
			originZ + corner[2] * GRID_SIZE
		)
		pillar.Anchored = true
		pillar.CanCollide = false
		pillar.CastShadow = false
		pillar.Color = PILLAR_COLOR
		pillar.Transparency = LINE_TRANSPARENCY - 0.1
		pillar.Material = Enum.Material.Neon
		pillar.Locked = true
		pillar.Parent = gridFolder
	end

	-- Top frame (outline at max height)
	local topY = originY + worldHeight

	-- Top X lines
	local topLineX1 = Instance.new("Part")
	topLineX1.Name = "TopLine_X_Front"
	topLineX1.Size = Vector3.new(worldWidth, LINE_THICKNESS, LINE_THICKNESS)
	topLineX1.Position = Vector3.new(originX + worldWidth/2, topY, originZ)
	topLineX1.Anchored = true
	topLineX1.CanCollide = false
	topLineX1.CastShadow = false
	topLineX1.Color = PILLAR_COLOR
	topLineX1.Transparency = LINE_TRANSPARENCY
	topLineX1.Material = Enum.Material.Neon
	topLineX1.Locked = true
	topLineX1.Parent = gridFolder

	local topLineX2 = topLineX1:Clone()
	topLineX2.Name = "TopLine_X_Back"
	topLineX2.Position = Vector3.new(originX + worldWidth/2, topY, originZ + worldDepth)
	topLineX2.Parent = gridFolder

	-- Top Z lines
	local topLineZ1 = Instance.new("Part")
	topLineZ1.Name = "TopLine_Z_Left"
	topLineZ1.Size = Vector3.new(LINE_THICKNESS, LINE_THICKNESS, worldDepth)
	topLineZ1.Position = Vector3.new(originX, topY, originZ + worldDepth/2)
	topLineZ1.Anchored = true
	topLineZ1.CanCollide = false
	topLineZ1.CastShadow = false
	topLineZ1.Color = PILLAR_COLOR
	topLineZ1.Transparency = LINE_TRANSPARENCY
	topLineZ1.Material = Enum.Material.Neon
	topLineZ1.Locked = true
	topLineZ1.Parent = gridFolder

	local topLineZ2 = topLineZ1:Clone()
	topLineZ2.Name = "TopLine_Z_Right"
	topLineZ2.Position = Vector3.new(originX + worldWidth, topY, originZ + worldDepth/2)
	topLineZ2.Parent = gridFolder

	return gridFolder
end

--[[
	Creates a complete plot structure
]]
local function createPlot(position, size, name)
	position = position or Vector3.new(0, 0, 0)
	size = size or DEFAULT_PLOT_SIZE
	name = name or "Plot_" .. math.random(1000, 9999)

	-- Ensure size is grid-aligned
	local cellsX = math.floor(size.X / GRID_SIZE)
	local cellsZ = math.floor(size.Z / GRID_SIZE)
	local alignedSizeX = cellsX * GRID_SIZE
	local alignedSizeZ = cellsZ * GRID_SIZE

	-- Create main model
	local plotModel = Instance.new("Model")
	plotModel.Name = name

	-- Create Limit part (defines buildable area)
	local limitPart = Instance.new("Part")
	limitPart.Name = "Limit"
	limitPart.Size = Vector3.new(alignedSizeX, size.Y, alignedSizeZ)
	limitPart.Position = position + Vector3.new(alignedSizeX/2, size.Y/2, alignedSizeZ/2)
	limitPart.Anchored = true
	limitPart.CanCollide = false
	limitPart.Transparency = 0.9
	limitPart.Color = Color3.fromRGB(50, 50, 60)
	limitPart.Material = Enum.Material.SmoothPlastic
	limitPart.Parent = plotModel

	-- Create floor/base
	local floor = Instance.new("Part")
	floor.Name = "Floor"
	floor.Size = Vector3.new(alignedSizeX, 1, alignedSizeZ)
	floor.Position = position + Vector3.new(alignedSizeX/2, -0.5, alignedSizeZ/2)
	floor.Anchored = true
	floor.Color = Color3.fromRGB(40, 40, 45)
	floor.Material = Enum.Material.SmoothPlastic
	floor.Parent = plotModel

	-- Create layers
	local botLayer = Instance.new("Folder")
	botLayer.Name = "BotLayer"
	botLayer.Parent = plotModel

	local midLayer = Instance.new("Folder")
	midLayer.Name = "MidLayer"
	midLayer.Parent = plotModel

	local topLayer = Instance.new("Folder")
	topLayer.Name = "TopLayer"
	topLayer.Parent = plotModel

	-- Create spawn point
	local spawn = Instance.new("Part")
	spawn.Name = "Spawn"
	spawn.Size = Vector3.new(4, 1, 4)
	spawn.Position = position + Vector3.new(alignedSizeX/2, 0.5, -6)
	spawn.Anchored = true
	spawn.CanCollide = false
	spawn.Transparency = 0.5
	spawn.Color = Color3.fromRGB(100, 255, 100)
	spawn.Material = Enum.Material.Neon
	spawn.Parent = plotModel

	-- Set plot attributes
	plotModel:SetAttribute("GridSize", GRID_SIZE)
	plotModel:SetAttribute("CellsX", cellsX)
	plotModel:SetAttribute("CellsZ", cellsZ)
	plotModel:SetAttribute("CellsY", DEFAULT_HEIGHT_CELLS)

	-- Calculate grid origin (corner of buildable area, top of floor)
	local gridOriginX = position.X
	local gridOriginY = position.Y -- Top of floor
	local gridOriginZ = position.Z

	plotModel:SetAttribute("GridOriginX", gridOriginX)
	plotModel:SetAttribute("GridOriginY", gridOriginY)
	plotModel:SetAttribute("GridOriginZ", gridOriginZ)

	-- Create grid visualization
	createGridVisualization(plotModel, gridOriginX, gridOriginY, gridOriginZ, cellsX, DEFAULT_HEIGHT_CELLS, cellsZ)

	-- Set primary part
	plotModel.PrimaryPart = limitPart

	-- Parent to workspace
	local plotsFolder = workspace:FindFirstChild("PlayerPlots") or workspace:FindFirstChild("PlayersPlots")
	if not plotsFolder then
		plotsFolder = Instance.new("Folder")
		plotsFolder.Name = "PlayerPlots"
		plotsFolder.Parent = workspace
	end
	plotModel.Parent = plotsFolder

	return plotModel
end

--[[
	Adds grid to an existing part or model
]]
local function addGridToSelection()
	local selection = Selection:Get()
	if #selection == 0 then
		warn("[PlotSetup] Please select a part or model first")
		return
	end

	for _, obj in ipairs(selection) do
		local boundsPart = nil
		local parent = obj

		if obj:IsA("BasePart") then
			boundsPart = obj
		elseif obj:IsA("Model") then
			boundsPart = obj:FindFirstChild("Limit") or obj:FindFirstChildWhichIsA("BasePart")
		end

		if not boundsPart then
			warn("[PlotSetup] Could not find bounds part in:", obj.Name)
			continue
		end

		-- Remove existing grid
		local existingGrid = parent:FindFirstChild("GridVisualization")
		if existingGrid then
			existingGrid:Destroy()
		end

		-- Calculate grid parameters
		local pos = boundsPart.Position
		local size = boundsPart.Size

		local cellsX = math.floor(size.X / GRID_SIZE)
		local cellsZ = math.floor(size.Z / GRID_SIZE)
		local cellsY = obj:GetAttribute("CellsY") or DEFAULT_HEIGHT_CELLS

		local originX = pos.X - size.X/2
		local originY = pos.Y + size.Y/2 -- Top of bounds part
		local originZ = pos.Z - size.Z/2

		-- Store attributes
		obj:SetAttribute("GridSize", GRID_SIZE)
		obj:SetAttribute("CellsX", cellsX)
		obj:SetAttribute("CellsZ", cellsZ)
		obj:SetAttribute("CellsY", cellsY)
		obj:SetAttribute("GridOriginX", originX)
		obj:SetAttribute("GridOriginY", originY)
		obj:SetAttribute("GridOriginZ", originZ)

		-- Create grid
		createGridVisualization(parent, originX, originY, originZ, cellsX, cellsY, cellsZ)

		print("[PlotSetup] Added grid to:", obj.Name, "(" .. cellsX .. "x" .. cellsY .. "x" .. cellsZ .. " cells)")
	end

	ChangeHistoryService:SetWaypoint("Added grid visualization")
end

--[[
	Removes grid from selection
]]
local function removeGridFromSelection()
	local selection = Selection:Get()
	if #selection == 0 then
		warn("[PlotSetup] Please select a plot first")
		return
	end

	for _, obj in ipairs(selection) do
		local grid = obj:FindFirstChild("GridVisualization")
		if grid then
			grid:Destroy()
			print("[PlotSetup] Removed grid from:", obj.Name)
		else
			-- Check if it's a child
			for _, child in ipairs(obj:GetDescendants()) do
				if child.Name == "GridVisualization" then
					child:Destroy()
					print("[PlotSetup] Removed grid from:", obj.Name)
					break
				end
			end
		end
	end

	ChangeHistoryService:SetWaypoint("Removed grid visualization")
end

-- Button handlers
createPlotButton.Click:Connect(function()
	ChangeHistoryService:SetWaypoint("Before creating plot")

	-- Get camera position for placement
	local camera = workspace.CurrentCamera
	local spawnPos = Vector3.new(0, 0, 0)
	if camera then
		local lookVector = camera.CFrame.LookVector
		spawnPos = camera.CFrame.Position + lookVector * 50
		spawnPos = Vector3.new(
			math.floor(spawnPos.X / GRID_SIZE) * GRID_SIZE,
			0,
			math.floor(spawnPos.Z / GRID_SIZE) * GRID_SIZE
		)
	end

	local plot = createPlot(spawnPos, DEFAULT_PLOT_SIZE)
	Selection:Set({plot})

	ChangeHistoryService:SetWaypoint("Created plot: " .. plot.Name)
	print("[PlotSetup] Created plot:", plot.Name, "at", spawnPos)
end)

addGridButton.Click:Connect(function()
	ChangeHistoryService:SetWaypoint("Before adding grid")
	addGridToSelection()
end)

removeGridButton.Click:Connect(function()
	ChangeHistoryService:SetWaypoint("Before removing grid")
	removeGridFromSelection()
end)

configButton.Click:Connect(function()
	local selection = Selection:Get()
	if #selection == 0 then
		warn("[PlotSetup] Please select a plot to configure")
		return
	end

	local obj = selection[1]
	print("[PlotSetup] Current configuration for:", obj.Name)
	print("  GridSize:", obj:GetAttribute("GridSize") or GRID_SIZE)
	print("  CellsX:", obj:GetAttribute("CellsX") or "not set")
	print("  CellsY:", obj:GetAttribute("CellsY") or "not set")
	print("  CellsZ:", obj:GetAttribute("CellsZ") or "not set")
	print("  GridOriginX:", obj:GetAttribute("GridOriginX") or "not set")
	print("  GridOriginY:", obj:GetAttribute("GridOriginY") or "not set")
	print("  GridOriginZ:", obj:GetAttribute("GridOriginZ") or "not set")
	print("")
	print("To change settings, modify the attributes in Properties panel, then click 'Add Grid to Selection' to regenerate")
end)

print("[PlotSetup Plugin] Loaded! Use the toolbar buttons to create and configure plots.")
