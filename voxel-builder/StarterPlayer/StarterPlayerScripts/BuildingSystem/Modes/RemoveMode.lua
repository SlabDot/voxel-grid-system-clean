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

-- Footprint visualization (red for removal)
local footprintFolder = nil
local footprintVisible = false  -- Grid wireframe hidden by default, toggle with P
local CELL_LINE_THICKNESS = 0.08
local CELL_COLOR = Color3.fromRGB(255, 100, 100) -- Red for removal
local CELL_TRANSPARENCY = 0.3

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
	Creates a wireframe box for a single cell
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
		line.Transparency = CELL_TRANSPARENCY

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
	Destroys footprint visualization
]]
local function destroyFootprintVisualization()
	if footprintFolder then
		footprintFolder:Destroy()
		footprintFolder = nil
	end
	-- Clear cached footprint data
	cachedFootprintObject = nil
	cachedFootprintData = nil
end

--[[
	Creates footprint visualization for an object
]]
local function createFootprintVisualization(object)
	destroyFootprintVisualization()

	local footprint = GridFootprint.loadFromObject(object)
	if not footprint then return end

	footprintFolder = Instance.new("Folder")
	footprintFolder.Name = "RemoveFootprint"
	footprintFolder.Parent = workspace

	for i, cell in ipairs(footprint.Cells) do
		local cellWireframe = createCellWireframe(i)
		cellWireframe.Parent = footprintFolder
	end
end


--[[
	Updates footprint visualization position for hovered object
	Uses cached footprint data to avoid recalculating every frame
]]
local function updateFootprintVisualization(object)
	if not footprintFolder or not object then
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

	-- Update each cell wireframe
	local cellIndex = 1
	for _, cellFolder in ipairs(footprintFolder:GetChildren()) do
		if cellFolder:IsA("Folder") and occupiedCells[cellIndex] then
			local cell = occupiedCells[cellIndex]
			-- Use BlockUtility for cell to world conversion
			local cellOrigin = BlockUtility.cellToWorld(cell.x, cell.y, cell.z, GRID_SIZE, gridOrigin)

			for _, edge in ipairs(cellFolder:GetChildren()) do
				if edge:IsA("BasePart") then
					edge.Transparency = footprintVisible and CELL_TRANSPARENCY or 1

					local edgeName = edge.Name
					local edgeIndex = tonumber(edgeName:match("Edge_(%d+)"))

					if edgeIndex then
						local edgeData = EDGE_DEFINITIONS[edgeIndex]
						if edgeData then
							local start = edgeData[1] * GRID_SIZE
							local finish = edgeData[2] * GRID_SIZE
							local mid = (start + finish) / 2
							edge.Position = cellOrigin + mid
						end
					end
				end
			end
			cellIndex = cellIndex + 1
		end
	end
end

--[[
	Sets footprint visibility
]]
local function setFootprintVisible(visible)
	if footprintFolder then
		for _, cellFolder in ipairs(footprintFolder:GetChildren()) do
			for _, edge in ipairs(cellFolder:GetChildren()) do
				if edge:IsA("BasePart") then
					edge.Transparency = visible and CELL_TRANSPARENCY or 1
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

	-- Set up RaycastManager filter
	RaycastManager.setFilter(RaycastManager.getDefaultFilter())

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

	-- Hide shared highlight
	ObjectHighlight.hide()

	destroyFootprintVisualization()

	-- Clear BlockFinder cache
	BlockFinder.clearCache()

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
	DebugProfiler.start("RemoveMode.updatePreview")

	if not BuildState.isRemoving then
		DebugProfiler.stop("RemoveMode.updatePreview")
		return
	end

	-- Use RaycastManager for throttled raycasting
	DebugProfiler.start("Raycast")
	local result = RaycastManager.getMouseTarget()
	DebugProfiler.stop("Raycast")

	local hitInstance = result and result.Instance or nil

	-- Use BlockFinder for cached block detection (with permission check)
	DebugProfiler.start("BlockFinder")
	local targetObject = BlockFinder.findBlockCached(hitInstance, true)
	DebugProfiler.stop("BlockFinder")

	if targetObject ~= BuildState.hoveredObject then
		BuildState.hoveredObject = targetObject

		if targetObject then
			-- Use shared highlight system
			ObjectHighlight.showRemove(targetObject)

			-- Create footprint visualization for this object
			createFootprintVisualization(targetObject)
			updateFootprintVisualization(targetObject)
		else
			-- No target, hide highlight and destroy footprint
			ObjectHighlight.hide()
			destroyFootprintVisualization()
		end
	end

	DebugProfiler.stop("RemoveMode.updatePreview")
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
