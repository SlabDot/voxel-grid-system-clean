--[[
	PlaceMode Module
	Handles block placement logic
]]

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BuildState = require(script.Parent.BuildState)
local BuildRegion = require(script.Parent.BuildRegion)
local ObjectHighlight = require(ReplicatedStorage.ObjectHighlight)
local WireframeUtility = require(ReplicatedStorage:WaitForChild("WireframeUtility"))

-- PermissionClient loaded lazily to avoid circular require
local PermissionClient = nil

local GridFootprint = BuildState.GridFootprint
local GridSnapper = BuildState.GridSnapper
local GridCore = BuildState.GridCore

local PlaceMode = {}

-- Track which plot we're currently targeting for placement
local currentTargetPlotType = nil  -- "own", "permitted", or nil
local currentTargetOwnerUserId = nil  -- For permitted plots
local currentTargetGridOrigin = nil  -- Grid origin for current target plot

-- Footprint visualization
local footprintFolder = nil
local footprintVisible = false  -- Wireframe hidden by default, toggle with P
local CELL_LINE_THICKNESS = 0.08
local CELL_COLOR_VALID = Color3.fromRGB(255, 255, 255)  -- White for valid placement
local CELL_COLOR_INVALID = Color3.fromRGB(255, 100, 100)  -- Red for invalid
local CELL_TRANSPARENCY = 0.3

-- Cached RaycastParams to avoid allocation every frame
local cachedRaycastParams = RaycastParams.new()
cachedRaycastParams.FilterType = Enum.RaycastFilterType.Exclude

--[[
	Creates footprint visualization for the current object
	Shows the grid cells the object will occupy
]]
local function createFootprintVisualization(footprint)
	if footprintFolder then
		footprintFolder:Destroy()
	end

	footprintFolder = Instance.new("Folder")
	footprintFolder.Name = "FootprintVisualization"
	footprintFolder.Parent = workspace
end

--[[
	Updates footprint visualization position and color
	Shows the actual grid cells the object will occupy
]]
local function updateFootprintVisualization(occupiedCells, isValid)
	if not footprintFolder or not BuildState.previewModel then
		return
	end

	-- Clear old wireframe
	footprintFolder:ClearAllChildren()

	-- Only show if visible
	if not footprintVisible then
		return
	end

	-- Use the cells passed in (already calculated from snapObjectWithFootprint)
	if not occupiedCells or #occupiedCells == 0 then
		return
	end

	-- Calculate bounding box of occupied cells
	local GRID_SIZE = GridCore.GRID_SIZE
	local minX, maxX = math.huge, -math.huge
	local minY, maxY = math.huge, -math.huge
	local minZ, maxZ = math.huge, -math.huge

	for _, cell in ipairs(occupiedCells) do
		minX = math.min(minX, cell.x)
		maxX = math.max(maxX, cell.x)
		minY = math.min(minY, cell.y)
		maxY = math.max(maxY, cell.y)
		minZ = math.min(minZ, cell.z)
		maxZ = math.max(maxZ, cell.z)
	end

	-- Convert cell bounds to world space
	local gridOrigin = BuildState.getGridOrigin()
	local gridOriginX, gridOriginY, gridOriginZ = GridCore.parseGridOrigin(gridOrigin)

	-- Calculate the actual world position of the cell bounding box
	local minWorldX = gridOriginX + minX * GRID_SIZE
	local minWorldY = gridOriginY + minY * GRID_SIZE
	local minWorldZ = gridOriginZ + minZ * GRID_SIZE

	local maxWorldX = gridOriginX + (maxX + 1) * GRID_SIZE
	local maxWorldY = gridOriginY + (maxY + 1) * GRID_SIZE
	local maxWorldZ = gridOriginZ + (maxZ + 1) * GRID_SIZE

	local centerX = (minWorldX + maxWorldX) / 2
	local centerY = (minWorldY + maxWorldY) / 2
	local centerZ = (minWorldZ + maxWorldZ) / 2

	local sizeX = maxWorldX - minWorldX
	local sizeY = maxWorldY - minWorldY
	local sizeZ = maxWorldZ - minWorldZ

	local cellsCFrame = CFrame.new(centerX, centerY, centerZ)
	local cellsSize = Vector3.new(sizeX, sizeY, sizeZ)

	-- Create simple wireframe outline for the occupied cells
	local color = isValid and CELL_COLOR_VALID or CELL_COLOR_INVALID
	local wireframeFolder = WireframeUtility.createWireframe(
		"PreviewWireframe",
		0.08,  -- Line thickness
		color,
		CELL_TRANSPARENCY
	)

	-- Update wireframe to match the cell bounds
	WireframeUtility.updateWireframe(wireframeFolder, cellsCFrame, cellsSize, 0)

	wireframeFolder.Parent = footprintFolder
end

--[[
	Destroys footprint visualization
]]
local function destroyFootprintVisualization()
	if footprintFolder then
		footprintFolder:Destroy()
		footprintFolder = nil
	end
end

--[[
	Sets footprint visualization visibility
]]
local function setFootprintVisible(visible)
	footprintVisible = visible

	if footprintFolder then
		local wireframe = footprintFolder:FindFirstChild("ObjectWireframe")
		if wireframe then
			local transparency = visible and CELL_TRANSPARENCY or 1
			WireframeUtility.setTransparency(wireframe, transparency)
		end
	end
end

--[[
	Toggles footprint visualization visibility
]]
function PlaceMode.toggleFootprint()
	footprintVisible = not footprintVisible

	-- Create footprint if it doesn't exist and we're turning it on
	if footprintVisible and not footprintFolder and BuildState.cachedFootprint then
		createFootprintVisualization(BuildState.cachedFootprint)
	end

	setFootprintVisible(footprintVisible)
end

--[[
	Returns whether footprint is visible
]]
function PlaceMode.isFootprintVisible()
	return footprintVisible
end

--[[
	Starts placement mode for an object
	@param objectTemplate - The object to place (from ReplicatedStorage)
]]
function PlaceMode.start(objectTemplate, metadata)
	if BuildState.isPlacing then
		PlaceMode.cancel()
	end

	-- Lazy load PermissionClient
	if not PermissionClient then
		PermissionClient = require(script.Parent.PermissionClient)
	end

	-- Multiplayer-only: require a claimed plot OR build permission on another plot
	local hasOwnPlot = BuildState.currentPlotId ~= nil
	local permittedOwners = PermissionClient.getPermittedPlotOwners()
	local hasPermittedPlots = #permittedOwners > 0

	if not hasOwnPlot and not hasPermittedPlots then
		warn("You must claim a plot or have build permission before building!")
		return
	end

	local footprint = GridFootprint.loadFromObject(objectTemplate)
	if not footprint then
		warn("Object has no footprint configuration!")
		return
	end

	local preview = objectTemplate:Clone()
	preview.Parent = workspace

	if not preview.PrimaryPart then
		warn("Object must have a PrimaryPart set!")
		preview:Destroy()
		return
	end

	for _, part in ipairs(preview:GetDescendants()) do
		if part:IsA("BasePart") then
			part.CanCollide = false
			part.Transparency = 0.5  -- Semi-transparent preview
		end
	end

	BuildState.previewModel = preview
	BuildState.currentObject = objectTemplate
	BuildState.cachedFootprint = footprint
	BuildState.isPlacing = true
	BuildState.currentRotation = 0
	BuildState.copiedMetadata = metadata  -- Store copied metadata for placement

	-- Create wireframe (visibility controlled by P key)
	createFootprintVisualization(footprint)

	BuildState.clearRenderConnection()
	BuildState.renderConnection = RunService.RenderStepped:Connect(function()
		PlaceMode.updatePreview()
	end)

	print("Started placement for:", objectTemplate.Name)
end

--[[
	Cancels current placement
]]
function PlaceMode.cancel()
	BuildState.clearRenderConnection()

	if BuildState.previewModel then
		BuildState.previewModel:Destroy()
		BuildState.previewModel = nil
	end

	-- Clean up highlight and wireframe
	ObjectHighlight.hide()
	destroyFootprintVisualization()

	BuildState.isPlacing = false
	BuildState.currentObject = nil
	BuildState.cachedFootprint = nil
	BuildState.currentRotation = 0

	-- Reset target plot tracking
	currentTargetPlotType = nil
	currentTargetOwnerUserId = nil
	currentTargetGridOrigin = nil
end

--[[
	Rotates the current placement preview by 90 degrees
]]
function PlaceMode.rotate()
	if not BuildState.isPlacing then
		return
	end

	BuildState.currentRotation = (BuildState.currentRotation + 1) % 4
	print("Rotated to:", BuildState.currentRotation * 90, "degrees")
end

--[[
	Confirms placement at current position
]]
function PlaceMode.confirm()
	if not BuildState.isPlacing or not BuildState.previewModel then
		return false
	end

	local footprint = BuildState.cachedFootprint
	if not footprint then
		warn("Object has no footprint configuration!")
		return false
	end

	if not BuildState.previewModel.PrimaryPart then
		warn("Preview object has no PrimaryPart!")
		return false
	end

	local position = BuildState.previewModel.PrimaryPart.CFrame.Position

	local inRegion, plotType, ownerUserId = BuildRegion.isInRegion(position)
	if not inRegion then
		warn("Cannot place here - outside build region!")
		return false
	end

	-- Use the grid origin for the target plot (determined during updatePreview)
	local gridOrigin
	if currentTargetGridOrigin then
		gridOrigin = currentTargetGridOrigin
	else
		gridOrigin = BuildState.getGridOrigin()
	end

	local canPlace = GridSnapper.checkPlacement(
		position,
		footprint,
		BuildState.currentRotation,
		BuildState.occupiedGrid,
		gridOrigin
	)

	if not canPlace then
		warn("Cannot place here - cells occupied!")
		return false
	end

	-- Send placement request to server (multiplayer-only)
	local PlaceObjectEvent = BuildState.Remotes:WaitForChild("PlaceObject")

	-- Get occupied cells from preview (already calculated in updatePreview)
	local occupiedCells = BuildState.currentOccupiedCells
	if not occupiedCells or #occupiedCells == 0 then
		warn("[PlaceMode] No occupied cells available for placement!")
		return false
	end

	-- DEBUG: Log what we're sending
	print("[PlaceMode] Sending to server:")
	print("  Template:", BuildState.currentObject.Name)
	print("  Rotation:", BuildState.currentRotation)
	print("  Occupied cells:", #occupiedCells)
	for i, cell in ipairs(occupiedCells) do
		print("    [" .. i .. "]", cell.x, cell.y, cell.z)
	end

	PlaceObjectEvent:FireServer(
		BuildState.currentObject.Name,
		occupiedCells,  -- Send cells instead of position
		BuildState.currentRotation,
		BuildState.copiedMetadata  -- Send copied metadata (color/material)
	)
	print("[PlaceMode] Placement request sent")
	return true
end

--[[
	Updates preview position and validates placement
]]
function PlaceMode.updatePreview()
	if not BuildState.isPlacing or not BuildState.previewModel then
		return
	end

	local footprint = BuildState.cachedFootprint
	if not footprint or not BuildState.previewModel.PrimaryPart then
		return
	end

	local mouse = BuildState.mouse
	local ray = mouse.UnitRay

	-- Build filter list (reuses cached RaycastParams)
	local filterList = {BuildState.previewModel}
	local footprintVis = workspace:FindFirstChild("FootprintVisualization")
	if footprintVis then
		table.insert(filterList, footprintVis)
	end
	-- Filter out debug spheres
	local debugFolder = workspace:FindFirstChild("DebugSpheres")
	if debugFolder then
		table.insert(filterList, debugFolder)
	end
	cachedRaycastParams.FilterDescendantsInstances = filterList

	local result = workspace:Raycast(ray.Origin, ray.Direction * 1000, cachedRaycastParams)

	if not result then
		return
	end

	local placementPosition = result.Position
	local GRID_SIZE = GridCore.GRID_SIZE
	local hitPlacedObject = false

	-- Determine which plot we're targeting based on hit position
	local regionInfo = BuildRegion.getRegionInfo(result.Position)
	local gridOrigin

	if regionInfo then
		currentTargetPlotType = regionInfo.plotType
		currentTargetOwnerUserId = regionInfo.ownerUserId
		currentTargetGridOrigin = regionInfo.gridOrigin
		gridOrigin = regionInfo.gridOrigin
	else
		-- Not in any valid region, use own plot's grid (will fail validation later)
		currentTargetPlotType = nil
		currentTargetOwnerUserId = nil
		currentTargetGridOrigin = nil
		gridOrigin = BuildState.getGridOrigin()
	end

	-- Check if we hit a placed object or occupied cell
	local placedObj = nil
	if result.Instance then
		placedObj = PlaceMode.checkHitPlacedObject(result.Instance)
	end

	-- Fallback: check if hit CELL is occupied (handles thin geometry like slopes)
	if not placedObj then
		local hitCellX, hitCellY, hitCellZ = GridCore.worldToGrid(result.Position, gridOrigin)
		local hitCellKey = GridCore.cellKey(hitCellX, hitCellY, hitCellZ)
		placedObj = BuildState.occupiedGrid[hitCellKey]
	end

	hitPlacedObject = placedObj ~= nil
	if placedObj then
		-- Use surface normal to determine placement direction
		local normal = result.Normal
		local absNX, absNY, absNZ = math.abs(normal.X), math.abs(normal.Y), math.abs(normal.Z)

		local dirX, dirY, dirZ = 0, 0, 0
		if absNY >= absNX and absNY >= absNZ then
			dirY = normal.Y > 0 and 1 or -1
		elseif absNX >= absNZ then
			dirX = normal.X > 0 and 1 or -1
		else
			dirZ = normal.Z > 0 and 1 or -1
		end

		-- Offset hit position slightly INWARD to avoid boundary rounding issues
		-- This ensures we get the cell of the block we hit, not the adjacent one
		local offsetPos = result.Position - (normal * 0.1)
		local hitCellX, hitCellY, hitCellZ = GridCore.worldToGrid(offsetPos, gridOrigin)

		-- Place on the adjacent cell in the direction of the surface normal
		local adjCellX = hitCellX + dirX
		local adjCellY = math.max(0, hitCellY + dirY)
		local adjCellZ = hitCellZ + dirZ

		-- Convert to world position
		placementPosition = Vector3.new(
			gridOrigin.X + adjCellX * GRID_SIZE + GRID_SIZE / 2,
			gridOrigin.Y + adjCellY * GRID_SIZE + GRID_SIZE / 2,
			gridOrigin.Z + adjCellZ * GRID_SIZE + GRID_SIZE / 2
		)
	end

	-- Calculate object size from template
	local objectSize, bottomOffset = PlaceMode.getObjectDimensions(BuildState.currentObject)

	local snappedCFrame, rotatedFootprint, occupiedCells = GridSnapper.snapObjectWithFootprint(
		placementPosition,
		footprint,
		BuildState.currentRotation,
		gridOrigin,
		objectSize,
		bottomOffset
	)

	-- Store occupied cells for use in confirm() and visualization
	BuildState.currentOccupiedCells = occupiedCells

	BuildState.previewModel:SetPrimaryPartCFrame(snappedCFrame)

	-- Validate placement
	local snappedPosition = snappedCFrame.Position
	local inRegion = BuildRegion.isInRegion(snappedPosition)
	local canPlace, conflicts = GridSnapper.checkPlacement(
		snappedPosition,
		footprint,
		BuildState.currentRotation,
		BuildState.occupiedGrid,
		gridOrigin
	)

	local isValid = inRegion and canPlace

	-- Show highlight around preview (white = valid, red = invalid)
	ObjectHighlight.showBuild(BuildState.previewModel, isValid)

	-- Update wireframe position and color using the calculated cells
	updateFootprintVisualization(occupiedCells, isValid)
end

--[[
	Checks if a hit instance is part of a placed object
]]
function PlaceMode.checkHitPlacedObject(hitInstance)
	local hitObject = hitInstance
	local checkObject = hitInstance

	-- Walk up hierarchy to find the root Model
	while checkObject.Parent and checkObject.Parent ~= workspace do
		if checkObject.Parent:IsA("Model") then
			hitObject = checkObject.Parent
		end
		if checkObject.Parent.Name == "PlacedObjects" then
			break
		end
		checkObject = checkObject.Parent
	end

	-- Check tracked placed objects (singleplayer)
	for _, placedObj in ipairs(BuildState.placedObjects) do
		if placedObj == hitInstance or placedObj == hitObject or hitInstance:IsDescendantOf(placedObj) then
			return placedObj
		end
	end

	-- Check tracked plot objects (multiplayer)
	for _, placedObj in pairs(BuildState.plotObjects) do
		if placedObj == hitInstance or placedObj == hitObject or hitInstance:IsDescendantOf(placedObj) then
			return placedObj
		end
	end

	-- Fallback: Check if in PlacedObjects folder
	local placedFolder = workspace:FindFirstChild("PlacedObjects")
	if placedFolder and (hitInstance:IsDescendantOf(placedFolder) or hitObject:IsDescendantOf(placedFolder)) then
		local obj = hitObject
		while obj.Parent and obj.Parent ~= placedFolder and obj.Parent ~= workspace do
			obj = obj.Parent
		end
		if obj.Parent == placedFolder then
			return obj
		end
	end

	-- Last fallback: If hitObject has ObjectId attribute (server-placed block)
	if hitObject:GetAttribute("ObjectId") then
		return hitObject
	end

	return nil
end

--[[
	Gets object dimensions from template
]]
function PlaceMode.getObjectDimensions(templateObj)
	local objectSize, bottomOffset

	if templateObj:IsA("Model") and templateObj.PrimaryPart then
		local bbCFrame, size = templateObj:GetBoundingBox()
		objectSize = size
		local bbBottom = bbCFrame.Position.Y - (size.Y / 2)
		bottomOffset = templateObj.PrimaryPart.Position.Y - bbBottom
	elseif templateObj:IsA("BasePart") then
		objectSize = templateObj.Size
		bottomOffset = objectSize.Y / 2
	else
		local _, size = templateObj:GetBoundingBox()
		objectSize = size
		bottomOffset = size.Y / 2
	end

	return objectSize, bottomOffset
end

return PlaceMode
