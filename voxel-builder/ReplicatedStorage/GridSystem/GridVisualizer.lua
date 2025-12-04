--[[
	GridVisualizer Module
	Creates a 3D grid visualization showing all placeable positions
	Shows grid lines on X, Y, Z axes within the build region
]]

local GridCore = require(script.Parent.GridCore)

local GridVisualizer = {}

-- Configuration
local LINE_THICKNESS = 0.05
local LINE_COLOR = Color3.fromRGB(100, 150, 255)
local LINE_TRANSPARENCY = 0.7
local GRID_SIZE = GridCore.GRID_SIZE

-- Storage for created parts
local gridFolder = nil
local preMadeGridFolder = nil  -- Reference to pre-made grid from plot
local isVisible = true  -- Default visible

--[[
	Creates the 3D grid visualization for a build region
	OPTIMIZED: Uses minimal parts (floor grid + corner pillars + edge lines)
	@param boundsPart - The BasePart defining the build volume (e.g., Limit part)
	@param gridOrigin - Table with X, Y, Z grid origin coordinates
	@param height - Optional height in grid cells (default: calculated from bounds)
]]
function GridVisualizer.create(boundsPart, gridOrigin, height)
	-- Clean up any existing grid
	GridVisualizer.destroy()

	if not boundsPart or not boundsPart:IsA("BasePart") then
		warn("[GridVisualizer] Invalid bounds part")
		return
	end

	-- Create folder to hold grid parts
	gridFolder = Instance.new("Folder")
	gridFolder.Name = "GridVisualization"
	gridFolder.Parent = workspace

	-- Calculate grid dimensions
	local boundsSize = boundsPart.Size
	local boundsPos = boundsPart.Position

	-- Grid origin (corner of buildable area)
	local originX = gridOrigin.X or (boundsPos.X - boundsSize.X / 2)
	local originY = gridOrigin.Y or (boundsPos.Y + boundsSize.Y / 2)
	local originZ = gridOrigin.Z or (boundsPos.Z - boundsSize.Z / 2)

	-- Calculate number of cells in each direction
	local cellsX = math.floor(boundsSize.X / GRID_SIZE)
	local cellsZ = math.floor(boundsSize.Z / GRID_SIZE)
	local cellsY = height or math.ceil(boundsSize.Y / GRID_SIZE) + 4

	-- Total world dimensions
	local worldWidth = cellsX * GRID_SIZE
	local worldDepth = cellsZ * GRID_SIZE
	local worldHeight = cellsY * GRID_SIZE

	-- Helper to create a grid line part
	local function createLine(name, size, position, transparency)
		local line = Instance.new("Part")
		line.Name = name
		line.Size = size
		line.Position = position
		line.Anchored = true
		line.CanCollide = false
		line.CastShadow = false
		line.Color = LINE_COLOR
		line.Transparency = transparency or LINE_TRANSPARENCY
		line.Material = Enum.Material.Neon
		line.Parent = gridFolder
		return line
	end

	-- Floor grid lines (along X axis)
	for z = 0, cellsZ do
		createLine(
			"FloorLine_X_" .. z,
			Vector3.new(worldWidth, LINE_THICKNESS, LINE_THICKNESS),
			Vector3.new(originX + worldWidth / 2, originY, originZ + z * GRID_SIZE)
		)
	end

	-- Floor grid lines (along Z axis)
	for x = 0, cellsX do
		createLine(
			"FloorLine_Z_" .. x,
			Vector3.new(LINE_THICKNESS, LINE_THICKNESS, worldDepth),
			Vector3.new(originX + x * GRID_SIZE, originY, originZ + worldDepth / 2)
		)
	end

	-- Corner pillars only (4 instead of cellsX * cellsZ)
	local corners = {{0, 0}, {cellsX, 0}, {0, cellsZ}, {cellsX, cellsZ}}
	for _, corner in ipairs(corners) do
		createLine(
			"Pillar_" .. corner[1] .. "_" .. corner[2],
			Vector3.new(LINE_THICKNESS * 2, worldHeight, LINE_THICKNESS * 2),
			Vector3.new(originX + corner[1] * GRID_SIZE, originY + worldHeight / 2, originZ + corner[2] * GRID_SIZE),
			LINE_TRANSPARENCY - 0.1
		)
	end

	-- Edge lines at a few Y levels for visual reference (every 4 cells instead of every cell)
	local edgeLevelInterval = 4
	for y = edgeLevelInterval, cellsY, edgeLevelInterval do
		-- Front and back edges
		for _, zPos in ipairs({0, cellsZ}) do
			createLine(
				"EdgeLine_X_" .. y .. "_" .. zPos,
				Vector3.new(worldWidth, LINE_THICKNESS, LINE_THICKNESS),
				Vector3.new(originX + worldWidth / 2, originY + y * GRID_SIZE, originZ + zPos * GRID_SIZE),
				LINE_TRANSPARENCY + 0.15
			)
		end
		-- Left and right edges
		for _, xPos in ipairs({0, cellsX}) do
			createLine(
				"EdgeLine_Z_" .. y .. "_" .. xPos,
				Vector3.new(LINE_THICKNESS, LINE_THICKNESS, worldDepth),
				Vector3.new(originX + xPos * GRID_SIZE, originY + y * GRID_SIZE, originZ + worldDepth / 2),
				LINE_TRANSPARENCY + 0.15
			)
		end
	end

	isVisible = true
	print("[GridVisualizer] OPTIMIZED grid created with", #gridFolder:GetChildren(), "parts (was ~400+)")
end

--[[
	Creates a simpler grid with just floor lines and corner pillars
	@param boundsPart - The BasePart defining the build volume
	@param gridOrigin - Table with X, Y, Z grid origin coordinates
	@param height - Height in grid cells
]]
function GridVisualizer.createSimple(boundsPart, gridOrigin, height)
	GridVisualizer.destroy()

	if not boundsPart or not boundsPart:IsA("BasePart") then
		warn("[GridVisualizer] Invalid bounds part")
		return
	end

	gridFolder = Instance.new("Folder")
	gridFolder.Name = "GridVisualization"
	gridFolder.Parent = workspace

	local boundsSize = boundsPart.Size
	local boundsPos = boundsPart.Position

	local originX = gridOrigin.X or (boundsPos.X - boundsSize.X / 2)
	local originY = gridOrigin.Y or (boundsPos.Y + boundsSize.Y / 2)
	local originZ = gridOrigin.Z or (boundsPos.Z - boundsSize.Z / 2)

	local cellsX = math.floor(boundsSize.X / GRID_SIZE)
	local cellsZ = math.floor(boundsSize.Z / GRID_SIZE)
	local cellsY = height or 8

	local worldWidth = cellsX * GRID_SIZE
	local worldDepth = cellsZ * GRID_SIZE
	local worldHeight = cellsY * GRID_SIZE

	-- Floor grid only
	for z = 0, cellsZ do
		local line = Instance.new("Part")
		line.Name = "FloorLine_X_" .. z
		line.Size = Vector3.new(worldWidth, LINE_THICKNESS, LINE_THICKNESS)
		line.Position = Vector3.new(originX + worldWidth / 2, originY, originZ + z * GRID_SIZE)
		line.Anchored = true
		line.CanCollide = false
		line.CastShadow = false
		line.Color = LINE_COLOR
		line.Transparency = LINE_TRANSPARENCY
		line.Material = Enum.Material.Neon
		line.Parent = gridFolder
	end

	for x = 0, cellsX do
		local line = Instance.new("Part")
		line.Name = "FloorLine_Z_" .. x
		line.Size = Vector3.new(LINE_THICKNESS, LINE_THICKNESS, worldDepth)
		line.Position = Vector3.new(originX + x * GRID_SIZE, originY, originZ + worldDepth / 2)
		line.Anchored = true
		line.CanCollide = false
		line.CastShadow = false
		line.Color = LINE_COLOR
		line.Transparency = LINE_TRANSPARENCY
		line.Material = Enum.Material.Neon
		line.Parent = gridFolder
	end

	-- Corner pillars only
	local corners = {{0, 0}, {cellsX, 0}, {0, cellsZ}, {cellsX, cellsZ}}
	for _, corner in ipairs(corners) do
		local line = Instance.new("Part")
		line.Name = "Pillar_" .. corner[1] .. "_" .. corner[2]
		line.Size = Vector3.new(LINE_THICKNESS * 2, worldHeight, LINE_THICKNESS * 2)
		line.Position = Vector3.new(
			originX + corner[1] * GRID_SIZE,
			originY + worldHeight / 2,
			originZ + corner[2] * GRID_SIZE
		)
		line.Anchored = true
		line.CanCollide = false
		line.CastShadow = false
		line.Color = LINE_COLOR
		line.Transparency = LINE_TRANSPARENCY - 0.2
		line.Material = Enum.Material.Neon
		line.Parent = gridFolder
	end

	isVisible = true
end

--[[
	Destroys the grid visualization
]]
function GridVisualizer.destroy()
	if gridFolder then
		gridFolder:Destroy()
		gridFolder = nil
	end
	isVisible = false
end

--[[
	Sets reference to a pre-made grid (from PlotSetup plugin)
	@param folder - The GridVisualization folder from the plot
]]
function GridVisualizer.setPreMadeGrid(folder)
	preMadeGridFolder = folder
	if folder then
		isVisible = true
		print("[GridVisualizer] Using pre-made grid from plot")
	end
end

--[[
	Toggles grid visibility (works with both runtime and pre-made grids)
]]
function GridVisualizer.toggle()
	local targetFolder = gridFolder or preMadeGridFolder

	if targetFolder then
		isVisible = not isVisible
		for _, part in ipairs(targetFolder:GetDescendants()) do
			if part:IsA("BasePart") then
				part.Transparency = isVisible and LINE_TRANSPARENCY or 1
			end
		end
		print("[GridVisualizer] Grid visibility:", isVisible and "ON" or "OFF")
	else
		warn("[GridVisualizer] No grid to toggle - claim a plot first!")
	end
end

--[[
	Shows/hides the grid
]]
function GridVisualizer.setVisible(visible)
	local targetFolder = gridFolder or preMadeGridFolder

	if targetFolder then
		for _, part in ipairs(targetFolder:GetDescendants()) do
			if part:IsA("BasePart") then
				part.Transparency = visible and LINE_TRANSPARENCY or 1
			end
		end
		isVisible = visible
	end
end

--[[
	Returns whether grid is currently visible
]]
function GridVisualizer.isVisible()
	return isVisible
end

--[[
	Clears the pre-made grid reference (when leaving plot)
]]
function GridVisualizer.clearPreMadeGrid()
	preMadeGridFolder = nil
end

--[[
	Updates grid color
]]
function GridVisualizer.setColor(color)
	LINE_COLOR = color
	if gridFolder then
		for _, part in ipairs(gridFolder:GetChildren()) do
			if part:IsA("BasePart") then
				part.Color = color
			end
		end
	end
end

return GridVisualizer
