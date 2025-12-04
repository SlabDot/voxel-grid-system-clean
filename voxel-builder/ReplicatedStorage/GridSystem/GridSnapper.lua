--[[
	GridSnapper Module - 3D VERSION
	Handles snapping objects to a 3D voxel grid with rotation support
	Works with custom 3D footprints to place objects of any shape/size
]]

local GridCore = require(script.Parent.GridCore)
local GridFootprint = require(script.Parent.GridFootprint)

local GridSnapper = {}

-- Expose GRID_SIZE for backwards compatibility
GridSnapper.GRID_SIZE = GridCore.GRID_SIZE

--[[
	Snaps a 3D position to the nearest grid point
	DELEGATES TO GridCore for consistent behavior
	@param position - Vector3 world position
	@param gridSize - IGNORED (uses GridCore.GRID_SIZE)
	@param gridOrigin - Grid origin (table {X,Y,Z} or number for Y-only)
	@return Snapped Vector3 position
]]
function GridSnapper.snapPosition(position, gridSize, gridOrigin)
	-- Delegate to GridCore for consistent snapping
	return GridCore.snapPosition(position, gridOrigin)
end

--[[
	Snaps a rotation to 90° increments
	DELEGATES TO GridCore for consistent behavior
	@param rotation - CFrame or rotation angle in degrees
	@return snappedAngle - Snapped rotation (0, 90, 180, or 270 degrees)
	@return rotationSteps - Number of 90° rotations (0-3)
]]
function GridSnapper.snapRotation(rotation)
	local steps, degrees, _ = GridCore.snapRotation(rotation)
	return degrees, steps
end

--[[
	Calculates the snapped position for an object with a custom 3D footprint
	@param mousePosition - Vector3 where player is trying to place object
	@param footprint - GridFootprint configuration
	@param rotation - Current rotation in degrees or rotation steps (0-3)
	@param gridOrigin - Table with X, Y, Z or just Y number for backwards compatibility
	@param objectSize - Optional Vector3 actual size of the object
	@param bottomOffset - Optional number, distance from PrimaryPart to bottom of model
	@return CFrame - Final snapped position for the object
	@return rotatedFootprint - The rotated footprint configuration
]]
function GridSnapper.snapObjectWithFootprint(mousePosition, footprint, rotation, gridOrigin, objectSize, bottomOffset)
	local gridOriginX, gridOriginY, gridOriginZ = GridCore.parseGridOrigin(gridOrigin)
	local GRID_SIZE = GridCore.GRID_SIZE

	-- Convert rotation to steps if needed
	local rotationSteps = rotation
	if type(rotation) == "number" and rotation >= 90 then
		rotationSteps = math.floor((rotation % 360) / 90)
	end
	rotationSteps = rotationSteps or 0

	-- Rotate the footprint
	local rotatedFootprint = GridFootprint.rotate(footprint, rotationSteps)

	-- Get footprint bounds to determine object dimensions (AFTER rotation)
	local minX, maxX, minY, maxY, minZ, maxZ = GridFootprint.getBounds(rotatedFootprint)
	local width = maxX - minX + 1
	local height = maxY - minY + 1
	local depth = maxZ - minZ + 1

	-- Calculate which grid cell the mouse is in
	local relativeX = mousePosition.X - gridOriginX
	local relativeZ = mousePosition.Z - gridOriginZ
	local gridX = math.floor(relativeX / GRID_SIZE)
	local gridZ = math.floor(relativeZ / GRID_SIZE)

	-- For Y: Calculate which grid layer we're placing at (0 = on ground)
	local rawGridY = (mousePosition.Y - gridOriginY) / GRID_SIZE
	local gridY = math.max(0, math.floor(rawGridY))


	-- Center the object on the target grid cell
	-- Object center is at gridX + width/2, gridZ + depth/2
	-- Footprints are normalized to start at {0,0,0} so we don't need minX/minZ offset
	local worldX = gridOriginX + (gridX + width / 2) * GRID_SIZE
	local worldZ = gridOriginZ + (gridZ + depth / 2) * GRID_SIZE

	-- ANCHOR TO GROUND: Bottom of object sits on gridOriginY when gridY = 0
	local bottomY = gridOriginY + gridY * GRID_SIZE

	local worldY
	if objectSize and bottomOffset then
		worldY = bottomY + bottomOffset
	elseif objectSize then
		worldY = bottomY + objectSize.Y / 2
	else
		worldY = bottomY + (height * GRID_SIZE) / 2
	end

	local finalPosition = Vector3.new(worldX, worldY, worldZ)

	-- Apply Y-axis rotation to the CFrame
	local rotationAngle = math.rad(rotationSteps * 90)
	local finalCFrame = CFrame.new(finalPosition) * CFrame.Angles(0, rotationAngle, 0)

	-- Calculate occupied cells - normalize cell coordinates relative to minX/minY/minZ
	-- so cells always start from the target grid position
	local occupiedCells = {}
	for i, cell in ipairs(rotatedFootprint.Cells) do
		table.insert(occupiedCells, {
			x = gridX + (cell.x - minX),
			y = gridY + (cell.y - minY),
			z = gridZ + (cell.z - minZ)
		})
	end

	return finalCFrame, rotatedFootprint, occupiedCells
end

--[[
	Converts grid coordinates to world position
	DELEGATES TO GridCore for consistent behavior
	@param gridX, gridY, gridZ - Grid coordinates
	@param gridOrigin - Optional grid origin (table {X,Y,Z} or number)
	@return Vector3 world position
]]
function GridSnapper.gridToWorld(gridX, gridY, gridZ, gridOrigin)
	return GridCore.gridToWorld(gridX, gridY, gridZ, gridOrigin)
end

--[[
	Converts world position to 3D grid coordinates
	DELEGATES TO GridCore for consistent behavior
	@param position - Vector3 world position
	@param gridOrigin - Optional grid origin (table {X,Y,Z} or number)
	@return gridX, gridY, gridZ - Grid coordinates
]]
function GridSnapper.worldToGrid(position, gridOrigin)
	return GridCore.worldToGrid(position, gridOrigin)
end

--[[
	Gets all 3D grid cells occupied by an object at a given position
	@param position - Vector3 world position (center of object)
	@param footprint - GridFootprint configuration
	@param rotation - Current rotation in degrees or rotation steps (0-3)
	@param gridOrigin - Table with X, Y, Z or just Y number
	@return Array of {x, y, z} grid coordinates
]]
function GridSnapper.getOccupiedCells(position, footprint, rotation, gridOrigin)
	local gridOriginX, gridOriginY, gridOriginZ = GridCore.parseGridOrigin(gridOrigin)
	local GRID_SIZE = GridCore.GRID_SIZE

	-- Convert rotation to steps if needed
	local rotationSteps = rotation
	if type(rotation) == "number" and rotation >= 90 then
		rotationSteps = math.floor((rotation % 360) / 90)
	end
	rotationSteps = rotationSteps or 0

	-- Rotate the footprint
	local rotatedFootprint = GridFootprint.rotate(footprint, rotationSteps)

	-- Get footprint bounds to calculate dimensions (AFTER rotation)
	local minX, maxX, minY, maxY, minZ, maxZ = GridFootprint.getBounds(rotatedFootprint)
	local width = maxX - minX + 1
	local height = maxY - minY + 1
	local depth = maxZ - minZ + 1

	-- For XZ: Reverse the placement formula to find base grid cell
	-- Placement formula: worldX = gridOriginX + (gridX + minX + width/2) * GRID_SIZE
	-- So: gridX = (worldX - gridOriginX) / GRID_SIZE - minX - width/2
	local relativeX = position.X - gridOriginX
	local relativeZ = position.Z - gridOriginZ

	local baseX = math.floor(relativeX / GRID_SIZE - minX - width / 2 + 0.5)
	local baseZ = math.floor(relativeZ / GRID_SIZE - minZ - depth / 2 + 0.5)

	-- For Y: Object is ground-anchored, calculate from bottom
	local bottomY = position.Y - (height * GRID_SIZE) / 2
	local baseY = math.floor((bottomY - gridOriginY) / GRID_SIZE + 0.5)

	local occupiedCells = {}
	for _, cell in ipairs(rotatedFootprint.Cells) do
		table.insert(occupiedCells, {
			x = baseX + cell.x,
			y = baseY + cell.y,
			z = baseZ + cell.z
		})
	end

	return occupiedCells
end

--[[
	Checks if an object placement would collide with existing placements
	@param position - Vector3 world position
	@param footprint - GridFootprint configuration
	@param rotation - Current rotation
	@param occupiedGrid - Table of occupied cells {["x,y,z"] = true}
	@param gridOrigin - Table with X, Y, Z or just Y number
	@return canPlace - Boolean, true if placement is valid
	@return conflicts - Array of conflicting cell coordinates
]]
function GridSnapper.checkPlacement(position, footprint, rotation, occupiedGrid, gridOrigin)
	occupiedGrid = occupiedGrid or {}

	local cells = GridSnapper.getOccupiedCells(position, footprint, rotation, gridOrigin)
	local conflicts = {}

	for _, cell in ipairs(cells) do
		local key = GridCore.cellKey(cell.x, cell.y, cell.z)
		if occupiedGrid[key] then
			table.insert(conflicts, cell)
		end
	end

	return #conflicts == 0, conflicts
end

return GridSnapper
