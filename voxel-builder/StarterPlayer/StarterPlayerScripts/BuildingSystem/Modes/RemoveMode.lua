--[[
	RemoveMode Module
	Handles block removal logic
]]

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BuildState = require(script.Parent.Parent.Core.BuildState)
local RaycastManager = require(script.Parent.Parent.Core.RaycastManager)
local BlockFinder = require(script.Parent.Parent.Core.BlockFinder)
local DebugProfiler = require(script.Parent.Parent.Core.DebugProfiler)
local ObjectHighlight = require(ReplicatedStorage.ObjectHighlight)
local BlockUtility = require(ReplicatedStorage:WaitForChild("BlockUtility"))

local GridCore = BuildState.GridCore
local GridFootprint = BuildState.GridFootprint
local GridSnapper = BuildState.GridSnapper

local RemoveMode = {}

-- Footprint visualization (red for removal) - POOLED for performance
local footprintFolder = nil
local footprintVisible = false  -- Grid wireframe hidden by default, toggle with P
local CELL_LINE_THICKNESS = 0.08
local CELL_COLOR = Color3.fromRGB(255, 100, 100) -- Red for removal
local CELL_TRANSPARENCY = 0.3

-- Pool of reusable cell wireframes
local cellPool = {}  -- Array of cell folders
local activeCellCount = 0  -- How many cells are currently in use

-- Cached footprint data to avoid recalculating every frame
local cachedFootprintObject = nil
local cachedFootprintData = nil

-- Precomputed edge definitions (avoid recreating every frame)
local EDGE_DEFINITIONS = {
	{Vector3.new(0, 0, 0), Vector3.new(1, 0, 0)},
	{Vector3.new(1, 0, 0), Vector3.new(1, 0, 1)},
	{Vector3.new(1, 0, 1), Vector3.new(0, 0, 1)},
	{Vector3.new(0, 0, 1), Vector3.new(0, 0, 0)},
	{Vector3.new(0, 1, 0), Vector3.new(1, 1, 0)},
	{Vector3.new(1, 1, 0), Vector3.new(1, 1, 1)},
	{Vector3.new(1, 1, 1), Vector3.new(0, 1, 1)},
	{Vector3.new(0, 1, 1), Vector3.new(0, 1, 0)},
	{Vector3.new(0, 0, 0), Vector3.new(0, 1, 0)},
	{Vector3.new(1, 0, 0), Vector3.new(1, 1, 0)},
	{Vector3.new(1, 0, 1), Vector3.new(1, 1, 1)},
	{Vector3.new(0, 0, 1), Vector3.new(0, 1, 1)},
}

--[[
	Creates a wireframe box for a single cell (used to populate pool)
]]
local function createCellWireframe(cellIndex)
	local GRID_SIZE = GridCore.GRID_SIZE
	local cellFolder = Instance.new("Folder")
	cellFolder.Name = "Cell_" .. cellIndex

	for i, edge in ipairs(EDGE_DEFINITIONS) do
		local start = edge[1] * GRID_SIZE
		local finish = edge[2] * GRID_SIZE
		local mid = (start + finish) / 2
		local length = (finish - start).Magnitude

		local line = Instance.new("Part")
		line.Name = "Edge_" .. i
		line.Anchored = true
		line.CanCollide = false
		line.CastShadow = false
		line.Material = Enum.Material.Neon
		line.Color = CELL_COLOR
		line.Transparency = 1  -- Start hidden

		if math.abs(finish.X - start.X) > 0.1 then
			line.Size = Vector3.new(length, CELL_LINE_THICKNESS, CELL_LINE_THICKNESS)
		elseif math.abs(finish.Y - start.Y) > 0.1 then
			line.Size = Vector3.new(CELL_LINE_THICKNESS, length, CELL_LINE_THICKNESS)
		else
			line.Size = Vector3.new(CELL_LINE_THICKNESS, CELL_LINE_THICKNESS, length)
		end

		line.Position = mid
		line.Parent = cellFolder
	end

	return cellFolder
end

--[[
	Gets or creates a cell wireframe from the pool
]]
local function getCellFromPool(index)
	if cellPool[index] then
		return cellPool[index]
	end

	-- Create new cell and add to pool
	local cell = createCellWireframe(index)
	cell.Parent = footprintFolder
	cellPool[index] = cell
	return cell
end

--[[
	Hides all cells in pool (doesn't destroy)
]]
local function hideAllCells()
	for i = 1, #cellPool do
		local cellFolder = cellPool[i]
		if cellFolder then
			for _, edge in ipairs(cellFolder:GetChildren()) do
				if edge:IsA("BasePart") then
					edge.Transparency = 1
				end
			end
		end
	end
	activeCellCount = 0
end

--[[
	Destroys footprint visualization (only called on mode cancel)
]]
local function destroyFootprintVisualization()
	if footprintFolder then
		footprintFolder:Destroy()
		footprintFolder = nil
	end
	cellPool = {}
	activeCellCount = 0
	cachedFootprintObject = nil
	cachedFootprintData = nil
end

--[[
	Prepares footprint visualization for an object (reuses pool)
]]
local function createFootprintVisualization(object)
	-- Create folder if needed
	if not footprintFolder then
		footprintFolder = Instance.new("Folder")
		footprintFolder.Name = "RemoveFootprint"
		footprintFolder.Parent = workspace
	end

	-- Hide all existing cells first
	hideAllCells()

	local footprint = GridFootprint.loadFromObject(object)
	if not footprint then return end

	-- Ensure we have enough cells in the pool
	local neededCells = #footprint.Cells
	for i = 1, neededCells do
		getCellFromPool(i)
	end

	activeCellCount = neededCells
	-- Note: actual positioning happens in updateFootprintVisualization
end


--[[
	Updates footprint visualization position for hovered object
	Uses pooled cells and cached footprint data for performance
]]
local function updateFootprintVisualization(object)
	if not footprintFolder or not object or activeCellCount == 0 then
		return
	end

	local GRID_SIZE = GridCore.GRID_SIZE
	local gridOrigin = BuildState.getGridOrigin()

	-- Use cached footprint if same object, otherwise load new
	local footprint
	if cachedFootprintObject == object and cachedFootprintData then
		footprint = cachedFootprintData
	else
		footprint = GridFootprint.loadFromObject(object)
		if not footprint then return end
		cachedFootprintObject = object
		cachedFootprintData = footprint
	end

	-- Get rotation from object
	local rotationSteps = object:GetAttribute("RotationSteps") or 0

	-- Get primary part position
	local position
	if object:IsA("Model") and object.PrimaryPart then
		position = object.PrimaryPart.Position
	elseif object:IsA("BasePart") then
		position = object.Position
	else
		return
	end

	-- Get occupied cells
	local occupiedCells = GridSnapper.getOccupiedCells(
		position,
		footprint,
		rotationSteps,
		gridOrigin
	)

	-- Determine transparency based on visibility setting
	local transparency = footprintVisible and CELL_TRANSPARENCY or 1

	-- Update each pooled cell wireframe directly (faster than GetChildren)
	for cellIndex = 1, activeCellCount do
		local cellFolder = cellPool[cellIndex]
		local cellData = occupiedCells[cellIndex]

		if cellFolder and cellData then
			local cellOrigin = BlockUtility.cellToWorld(cellData.x, cellData.y, cellData.z, GRID_SIZE, gridOrigin)

			-- Update all 12 edges directly by index
			for edgeIndex = 1, 12 do
				local edge = cellFolder:FindFirstChild("Edge_" .. edgeIndex)
				if edge then
					edge.Transparency = transparency
					local edgeData = EDGE_DEFINITIONS[edgeIndex]
					local start = edgeData[1] * GRID_SIZE
					local finish = edgeData[2] * GRID_SIZE
					local mid = (start + finish) / 2
					edge.Position = cellOrigin + mid
				end
			end
		end
	end
end

--[[
	Sets footprint visibility (uses pool directly)
]]
local function setFootprintVisible(visible)
	local transparency = visible and CELL_TRANSPARENCY or 1
	for i = 1, activeCellCount do
		local cellFolder = cellPool[i]
		if cellFolder then
			for _, edge in ipairs(cellFolder:GetChildren()) do
				if edge:IsA("BasePart") then
					edge.Transparency = transparency
				end
			end
		end
	end
	footprintVisible = visible
end

--[[
	Toggles footprint visibility
]]
function RemoveMode.toggleFootprint()
	footprintVisible = not footprintVisible
	setFootprintVisible(footprintVisible)
	print("[RemoveMode] Footprint grid:", footprintVisible and "ON" or "OFF")
end

--[[
	Starts remove mode for deleting placed objects
]]
function RemoveMode.start()
	-- Cancel placement if active
	if BuildState.isPlacing then
		local PlaceMode = require(script.Parent.PlaceMode)
		PlaceMode.cancel()
	end

	BuildState.isRemoving = true

	-- Set up RaycastManager filter and enable placed blocks only mode
	RaycastManager.setFilter(RaycastManager.getDefaultFilter())
	RaycastManager.setPlacedBlocksOnly(true)  -- Only raycast against placed blocks for performance

	BuildState.clearRenderConnection()
	BuildState.renderConnection = RunService.RenderStepped:Connect(function()
		RemoveMode.updatePreview()
	end)

	print("Remove mode activated - hover over objects and click to remove")
end

--[[
	Cancels remove mode
]]
function RemoveMode.cancel()
	BuildState.clearRenderConnection()

	-- Destroy shared highlight (clean up on mode exit)
	ObjectHighlight.destroy()

	destroyFootprintVisualization()

	-- Clear BlockFinder cache
	BlockFinder.clearCache()

	-- Disable placed blocks only mode
	RaycastManager.setPlacedBlocksOnly(false)

	BuildState.isRemoving = false
	BuildState.hoveredObject = nil
	print("Remove mode cancelled")
end

--[[
	Removes a placed object and clears its grid cells (multiplayer-only)
]]
function RemoveMode.remove(object)
	if not object or not object.Parent then
		return false
	end

	-- Send removal request to server
	local objectId = object:GetAttribute("ObjectId")
	if objectId then
		local RemoveObjectEvent = BuildState.Remotes:WaitForChild("RemoveObject")
		RemoveObjectEvent:FireServer(objectId)
		print("Sent removal request to server for:", objectId)
		return true
	else
		warn("Object has no ObjectId attribute")
		return false
	end
end

--[[
	Updates remove preview (highlights object under mouse in red)
	Uses RaycastManager for throttled/cached raycasting
	Uses BlockFinder for cached block detection
]]
function RemoveMode.updatePreview()
	DebugProfiler.start("RM.Total")

	if not BuildState.isRemoving then
		DebugProfiler.stop("RM.Total")
		return
	end

	-- Use RaycastManager for throttled raycasting
	DebugProfiler.start("RM.Raycast")
	local result = RaycastManager.getMouseTarget()
	DebugProfiler.stop("RM.Raycast")

	DebugProfiler.start("RM.GetHit")
	local hitInstance = result and result.Instance or nil
	DebugProfiler.stop("RM.GetHit")

	-- Use BlockFinder for cached block detection (with permission check)
	DebugProfiler.start("RM.BlockFind")
	local targetObject = BlockFinder.findBlockCached(hitInstance, true)
	DebugProfiler.stop("RM.BlockFind")

	DebugProfiler.start("RM.Compare")
	local objectChanged = targetObject ~= BuildState.hoveredObject
	DebugProfiler.stop("RM.Compare")

	if objectChanged then
		BuildState.hoveredObject = targetObject

		if targetObject then
			-- Use shared highlight system
			DebugProfiler.start("RM.Highlight")
			ObjectHighlight.showRemove(targetObject)
			DebugProfiler.stop("RM.Highlight")

			-- Create footprint visualization for this object
			DebugProfiler.start("RM.FootCreate")
			createFootprintVisualization(targetObject)
			DebugProfiler.stop("RM.FootCreate")

			DebugProfiler.start("RM.FootUpdate")
			updateFootprintVisualization(targetObject)
			DebugProfiler.stop("RM.FootUpdate")
		else
			-- No target, hide highlight and hide footprint (don't destroy - keep pool)
			DebugProfiler.start("RM.HideHL")
			ObjectHighlight.hide()
			DebugProfiler.stop("RM.HideHL")

			DebugProfiler.start("RM.HideFoot")
			hideAllCells()
			DebugProfiler.stop("RM.HideFoot")
		end
	else
		-- Same object - track this case too
		DebugProfiler.start("RM.NoChange")
		DebugProfiler.stop("RM.NoChange")
	end

	DebugProfiler.stop("RM.Total")
end

--[[
	Confirms removal of hovered object
]]
function RemoveMode.confirmRemoval()
	if BuildState.hoveredObject then
		return RemoveMode.remove(BuildState.hoveredObject)
	end
	return false
end

return RemoveMode
