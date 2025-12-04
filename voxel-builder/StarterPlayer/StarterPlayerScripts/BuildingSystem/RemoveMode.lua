--[[
	RemoveMode Module
	Handles block removal logic
]]

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BuildState = require(script.Parent.BuildState)
local ObjectHighlight = require(ReplicatedStorage.ObjectHighlight)

-- PermissionClient loaded lazily to avoid circular require
local PermissionClient = nil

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

-- Cached RaycastParams to avoid allocation every frame
local cachedRaycastParams = RaycastParams.new()
cachedRaycastParams.FilterType = Enum.RaycastFilterType.Exclude
-- FilterDescendantsInstances is updated in updatePreview()

--[[
	Creates a wireframe box for a single cell
]]
local function createCellWireframe(cellIndex)
	local GRID_SIZE = GridCore.GRID_SIZE
	local cellFolder = Instance.new("Folder")
	cellFolder.Name = "Cell_" .. cellIndex

	local edges = {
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

	for i, edge in ipairs(edges) do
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
]]
local function updateFootprintVisualization(object)
	if not footprintFolder or not object then
		return
	end

	local GRID_SIZE = GridCore.GRID_SIZE
	local gridOrigin = BuildState.getGridOrigin()

	-- Get the object's footprint and rotation
	local footprint = GridFootprint.loadFromObject(object)
	if not footprint then return end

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
			local cellWorldX = gridOrigin.X + cell.x * GRID_SIZE
			local cellWorldY = gridOrigin.Y + cell.y * GRID_SIZE
			local cellWorldZ = gridOrigin.Z + cell.z * GRID_SIZE
			local cellOrigin = Vector3.new(cellWorldX, cellWorldY, cellWorldZ)

			for _, edge in ipairs(cellFolder:GetChildren()) do
				if edge:IsA("BasePart") then
					edge.Transparency = footprintVisible and CELL_TRANSPARENCY or 1

					local edgeName = edge.Name
					local edgeIndex = tonumber(edgeName:match("Edge_(%d+)"))

					if edgeIndex then
						local edges = {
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
						local edgeData = edges[edgeIndex]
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
]]
function RemoveMode.updatePreview()
	if not BuildState.isRemoving then
		return
	end

	local mouse = BuildState.mouse
	local ray = mouse.UnitRay

	-- Update filter to exclude character
	local filterList = {}
	if BuildState.player.Character then
		table.insert(filterList, BuildState.player.Character)
	end
	cachedRaycastParams.FilterDescendantsInstances = filterList

	local result = workspace:Raycast(ray.Origin, ray.Direction * 1000, cachedRaycastParams)
	local targetObject = nil

	if result and result.Instance then
		targetObject = RemoveMode.findPlacedObject(result.Instance)
	end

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
	elseif targetObject then
		-- Same object, just update footprint position
		updateFootprintVisualization(targetObject)
	end
end

--[[
	Finds the placed object from a hit instance
]]
function RemoveMode.findPlacedObject(hitInstance)
	local hitObject = hitInstance
	local checkObject = hitInstance

	-- Walk up hierarchy to find parent Model
	while checkObject.Parent and checkObject.Parent ~= workspace do
		if checkObject.Parent:IsA("Model") then
			hitObject = checkObject.Parent
		end
		checkObject = checkObject.Parent
	end

	-- Lazy load PermissionClient
	if not PermissionClient then
		PermissionClient = require(script.Parent.PermissionClient)
	end

	-- Helper to check if object is a valid placed block that player can modify
	-- Player can modify if they own the object OR have build permission on the plot
	local function canModifyBlock(obj)
		-- Must have ObjectId attribute (set by placement system)
		if not obj:GetAttribute("ObjectId") then
			return false
		end

		-- Check 1: Player owns the object
		local ownerId = obj:GetAttribute("OwnerId")
		if ownerId == BuildState.player.UserId then
			return true
		end

		-- Check 2: Player has build permission on this plot
		local plotId = obj:GetAttribute("PlotId")
		if plotId then
			-- Find the plot owner
			local plotsFolder = workspace:FindFirstChild("PlayerPlots")
				or workspace:FindFirstChild("PlayersPlots")
			if plotsFolder then
				local plotPart = plotsFolder:FindFirstChild(plotId)
				if plotPart then
					local plotOwnerId = plotPart:GetAttribute("OwnerId")
					if plotOwnerId and PermissionClient.isPlotPermitted(plotOwnerId) then
						return true
					end
				end
			end
		end

		return false
	end

	-- Check the hit object directly
	if canModifyBlock(hitObject) then
		return hitObject
	end

	-- Check in placed objects list (single-player fallback)
	for _, placedObj in ipairs(BuildState.placedObjects) do
		if placedObj == hitInstance or placedObj == hitObject then
			return placedObj
		end
		if hitInstance:IsDescendantOf(placedObj) then
			return placedObj
		end
	end

	-- Check plotObjects for multiplayer
	for _, placedObj in pairs(BuildState.plotObjects) do
		if canModifyBlock(placedObj) then
			if placedObj == hitInstance or placedObj == hitObject then
				return placedObj
			end
			if hitInstance:IsDescendantOf(placedObj) then
				return placedObj
			end
		end
	end

	return nil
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
