--[[
	PlaceMode Module
	Handles block placement logic
]]

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BuildState = require(script.Parent.Parent.Core.BuildState)
local BuildRegion = require(script.Parent.Parent.Plot.BuildRegion)
local DebugProfiler = require(script.Parent.Parent.Core.DebugProfiler)
local ObjectHighlight = require(ReplicatedStorage.ObjectHighlight)
local WireframeUtility = require(ReplicatedStorage:WaitForChild("WireframeUtility"))
local BlockUtility = require(ReplicatedStorage:WaitForChild("BlockUtility"))

-- PermissionClient loaded lazily to avoid circular require
local PermissionClient = nil

local GridFootprint = BuildState.GridFootprint
local GridSnapper = BuildState.GridSnapper
local GridCore = BuildState.GridCore

local PlaceMode = {}

-- Settings
local WIREFRAME_ENABLED = false  -- Set to true to show wireframe (P key toggle)
local DEBUG_PLACEMENT = false    -- Set to true for verbose placement logs

-- Track which plot we're currently targeting for placement
local currentTargetPlotType = nil
local currentTargetOwnerUserId = nil
local currentTargetGridOrigin = nil

-- Wireframe visualization (only created if enabled)
local wireframeFolder = nil
local footprintVisible = false

-- Cached RaycastParams to avoid allocation every frame
local cachedRaycastParams = RaycastParams.new()
cachedRaycastParams.FilterType = Enum.RaycastFilterType.Exclude

--[[
	Creates wireframe folder if enabled
]]
local function ensureWireframeFolder()
	if not WIREFRAME_ENABLED then return nil end

	if not wireframeFolder then
		wireframeFolder = Instance.new("Folder")
		wireframeFolder.Name = "FootprintVisualization"
		wireframeFolder.Parent = workspace
	end
	return wireframeFolder
end

--[[
	Updates wireframe visualization (only if enabled and visible)
]]
local function updateWireframe(occupiedCells, isValid)
	if not WIREFRAME_ENABLED or not footprintVisible then return end

	local folder = ensureWireframeFolder()
	if not folder then return end

	folder:ClearAllChildren()

	if not occupiedCells or #occupiedCells == 0 then return end

	local gridOrigin = BuildState.getGridOrigin()
	local cellsCFrame, cellsSize = BlockUtility.calculateBoundsFromCells(
		occupiedCells,
		GridCore.GRID_SIZE,
		gridOrigin
	)

	if not cellsCFrame then return end

	local color = isValid and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(255, 100, 100)
	local wireframe = WireframeUtility.createWireframe("PreviewWireframe", 0.08, color, 0.3)
	WireframeUtility.updateWireframe(wireframe, cellsCFrame, cellsSize, 0)
	wireframe.Parent = folder
end

--[[
	Destroys wireframe
]]
local function destroyWireframe()
	if wireframeFolder then
		wireframeFolder:Destroy()
		wireframeFolder = nil
	end
end

--[[
	Toggles wireframe visibility
]]
function PlaceMode.toggleFootprint()
	if not WIREFRAME_ENABLED then
		print("[PlaceMode] Wireframe is disabled in settings")
		return
	end
	footprintVisible = not footprintVisible
	print("[PlaceMode] Wireframe:", footprintVisible and "ON" or "OFF")
end

--[[
	Returns whether wireframe is visible
]]
function PlaceMode.isFootprintVisible()
	return WIREFRAME_ENABLED and footprintVisible
end

--[[
	Starts placement mode for an object
]]
function PlaceMode.start(objectTemplate, metadata)
	if BuildState.isPlacing then
		PlaceMode.cancel()
	end

	-- Lazy load PermissionClient
	if not PermissionClient then
		PermissionClient = require(script.Parent.Parent.Plot.PermissionClient)
	end

	-- Require a claimed plot OR build permission on another plot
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

	-- Make preview more transparent and non-collidable (avoids overlap with glow)
	for _, part in ipairs(preview:GetDescendants()) do
		if part:IsA("BasePart") then
			part.CanCollide = false
			part.Transparency = 0.8
		end
	end

	BuildState.previewModel = preview
	BuildState.currentObject = objectTemplate
	BuildState.cachedFootprint = footprint
	BuildState.isPlacing = true
	BuildState.currentRotation = 0
	BuildState.copiedMetadata = metadata

	BuildState.clearRenderConnection()
	BuildState.renderConnection = RunService.RenderStepped:Connect(function()
		PlaceMode.updatePreview()
	end)

	print("[PlaceMode] Started placement for:", objectTemplate.Name)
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

	ObjectHighlight.destroy()
	destroyWireframe()

	BuildState.isPlacing = false
	BuildState.currentObject = nil
	BuildState.cachedFootprint = nil
	BuildState.currentRotation = 0

	currentTargetPlotType = nil
	currentTargetOwnerUserId = nil
	currentTargetGridOrigin = nil
end

--[[
	Rotates the current placement preview by 90 degrees
]]
function PlaceMode.rotate()
	if not BuildState.isPlacing then return end
	BuildState.currentRotation = (BuildState.currentRotation + 1) % 4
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
	local inRegion = BuildRegion.isInRegion(position)

	if not inRegion then
		warn("Cannot place here - outside build region!")
		return false
	end

	local gridOrigin = currentTargetGridOrigin or BuildState.getGridOrigin()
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

	local occupiedCells = BuildState.currentOccupiedCells
	if not occupiedCells or #occupiedCells == 0 then
		warn("[PlaceMode] No occupied cells available!")
		return false
	end

	if DEBUG_PLACEMENT then
		print("[PlaceMode] Sending:", BuildState.currentObject.Name, "cells:", #occupiedCells)
	end

	local PlaceObjectEvent = BuildState.Remotes:WaitForChild("PlaceObject")
	PlaceObjectEvent:FireServer(
		BuildState.currentObject.Name,
		occupiedCells,
		BuildState.currentRotation,
		BuildState.copiedMetadata
	)

	return true
end

--[[
	Updates preview position and validates placement
]]
function PlaceMode.updatePreview()
	DebugProfiler.start("PM.Total")

	if not BuildState.isPlacing or not BuildState.previewModel then
		DebugProfiler.stop("PM.Total")
		return
	end

	local footprint = BuildState.cachedFootprint
	if not footprint or not BuildState.previewModel.PrimaryPart then
		DebugProfiler.stop("PM.Total")
		return
	end

	-- Raycast
	DebugProfiler.start("PM.Raycast")
	local mouse = BuildState.mouse
	local ray = mouse.UnitRay

	local filterList = {BuildState.previewModel}
	local footprintVis = workspace:FindFirstChild("FootprintVisualization")
	if footprintVis then table.insert(filterList, footprintVis) end
	cachedRaycastParams.FilterDescendantsInstances = filterList

	local result = workspace:Raycast(ray.Origin, ray.Direction * 1000, cachedRaycastParams)
	DebugProfiler.stop("PM.Raycast")

	if not result then
		DebugProfiler.stop("PM.Total")
		return
	end

	-- Determine target plot
	DebugProfiler.start("PM.Region")
	local regionInfo = BuildRegion.getRegionInfo(result.Position)
	local gridOrigin

	if regionInfo then
		currentTargetPlotType = regionInfo.plotType
		currentTargetOwnerUserId = regionInfo.ownerUserId
		currentTargetGridOrigin = regionInfo.gridOrigin
		gridOrigin = regionInfo.gridOrigin
	else
		currentTargetPlotType = nil
		currentTargetOwnerUserId = nil
		currentTargetGridOrigin = nil
		gridOrigin = BuildState.getGridOrigin()
	end
	DebugProfiler.stop("PM.Region")

	-- Calculate placement position
	DebugProfiler.start("PM.Position")
	local placementPosition = result.Position
	local GRID_SIZE = GridCore.GRID_SIZE

	-- Check if we hit a placed object
	local placedObj = PlaceMode.findPlacedObject(result.Instance)

	-- Fallback: check if hit cell is occupied
	if not placedObj then
		local hitCellX, hitCellY, hitCellZ = GridCore.worldToGrid(result.Position, gridOrigin)
		local hitCellKey = GridCore.cellKey(hitCellX, hitCellY, hitCellZ)
		placedObj = BuildState.occupiedGrid[hitCellKey]
	end

	if placedObj then
		-- Place adjacent to hit object using surface normal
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

		local offsetPos = result.Position - (normal * 0.1)
		local hitCellX, hitCellY, hitCellZ = GridCore.worldToGrid(offsetPos, gridOrigin)

		local adjCellX = hitCellX + dirX
		local adjCellY = math.max(0, hitCellY + dirY)
		local adjCellZ = hitCellZ + dirZ

		placementPosition = Vector3.new(
			gridOrigin.X + adjCellX * GRID_SIZE + GRID_SIZE / 2,
			gridOrigin.Y + adjCellY * GRID_SIZE + GRID_SIZE / 2,
			gridOrigin.Z + adjCellZ * GRID_SIZE + GRID_SIZE / 2
		)
	end
	DebugProfiler.stop("PM.Position")

	-- Snap to grid
	DebugProfiler.start("PM.Snap")
	local objectSize, bottomOffset = PlaceMode.getObjectDimensions(BuildState.currentObject)
	local snappedCFrame, _, occupiedCells = GridSnapper.snapObjectWithFootprint(
		placementPosition,
		footprint,
		BuildState.currentRotation,
		gridOrigin,
		objectSize,
		bottomOffset
	)
	BuildState.currentOccupiedCells = occupiedCells
	BuildState.previewModel:SetPrimaryPartCFrame(snappedCFrame)
	DebugProfiler.stop("PM.Snap")

	-- Validate
	DebugProfiler.start("PM.Validate")
	local snappedPosition = snappedCFrame.Position
	local inRegion = BuildRegion.isInRegion(snappedPosition)
	local canPlace = GridSnapper.checkPlacement(
		snappedPosition,
		footprint,
		BuildState.currentRotation,
		BuildState.occupiedGrid,
		gridOrigin
	)
	local isValid = inRegion and canPlace
	DebugProfiler.stop("PM.Validate")

	-- Update visuals
	DebugProfiler.start("PM.Highlight")
	ObjectHighlight.showBuild(BuildState.previewModel, isValid)
	DebugProfiler.stop("PM.Highlight")

	if WIREFRAME_ENABLED then
		DebugProfiler.start("PM.Wireframe")
		updateWireframe(occupiedCells, isValid)
		DebugProfiler.stop("PM.Wireframe")
	end

	DebugProfiler.stop("PM.Total")
end

--[[
	Finds placed object from hit instance
]]
function PlaceMode.findPlacedObject(hitInstance)
	if not hitInstance then return nil end

	-- Quick check: has ObjectId attribute
	if hitInstance:GetAttribute("ObjectId") then
		return hitInstance
	end

	-- Walk up to find Model with ObjectId
	local current = hitInstance
	while current and current ~= workspace do
		if current:GetAttribute("ObjectId") then
			return current
		end
		if current.Parent and current.Parent.Name == "PlacedObjects" then
			return current
		end
		current = current.Parent
	end

	return nil
end

--[[
	Gets object dimensions from template
]]
function PlaceMode.getObjectDimensions(templateObj)
	if templateObj:IsA("Model") and templateObj.PrimaryPart then
		local bbCFrame, size = templateObj:GetBoundingBox()
		local bbBottom = bbCFrame.Position.Y - (size.Y / 2)
		local bottomOffset = templateObj.PrimaryPart.Position.Y - bbBottom
		return size, bottomOffset
	elseif templateObj:IsA("BasePart") then
		return templateObj.Size, templateObj.Size.Y / 2
	else
		local _, size = templateObj:GetBoundingBox()
		return size, size.Y / 2
	end
end

return PlaceMode
