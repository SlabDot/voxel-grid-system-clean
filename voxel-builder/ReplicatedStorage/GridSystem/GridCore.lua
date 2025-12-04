--[[
	GridCore Module
	Single source of truth for grid constants and shared helper functions
]]

local GridCore = {}

-- Grid size constant (4x4x4 studs per voxel cell)
GridCore.GRID_SIZE = 4

--[[
	Parses grid origin from various formats
	@param origin - Can be {X, Y, Z} table, number (legacy Y-only), or nil
	@return originX, originY, originZ
]]
function GridCore.parseGridOrigin(origin)
	local originX, originY, originZ

	if type(origin) == "table" then
		originX = origin.X or origin.x or 0
		originY = origin.Y or origin.y or 0
		originZ = origin.Z or origin.z or 0
	elseif type(origin) == "number" then
		-- Legacy: single number = Y origin only
		originX = 0
		originY = origin
		originZ = 0
	else
		originX = 0
		originY = 0
		originZ = 0
	end

	return originX, originY, originZ
end

--[[
	Generates a string key from cell coordinates
	@param x, y, z - Grid cell coordinates
	@return String key "x,y,z"
]]
function GridCore.cellKey(x, y, z)
	return x .. "," .. y .. "," .. z
end

--[[
	Parses a cell key back to coordinates
	@param key - String key "x,y,z"
	@return x, y, z numbers
]]
function GridCore.parseKey(key)
	local x, y, z = key:match("([^,]+),([^,]+),([^,]+)")
	return tonumber(x), tonumber(y), tonumber(z)
end

--[[
	Converts grid cell coordinates to world position
	@param cellX, cellY, cellZ - Grid cell coordinates
	@param gridOrigin - Origin point (table or number)
	@return Vector3 world position (cell corner for XZ, center for Y - ground-anchored)
]]
function GridCore.gridToWorld(cellX, cellY, cellZ, gridOrigin)
	local originX, originY, originZ = GridCore.parseGridOrigin(gridOrigin)

	-- XZ: Cell corner (no offset) - objects placed at cell boundaries
	-- Y: Cell center (+ GRID_SIZE/2) - objects sit on ground
	return Vector3.new(
		originX + cellX * GridCore.GRID_SIZE,
		originY + cellY * GridCore.GRID_SIZE + GridCore.GRID_SIZE / 2,
		originZ + cellZ * GridCore.GRID_SIZE
	)
end

--[[
	Converts world position to grid cell coordinates
	@param position - Vector3 world position
	@param gridOrigin - Origin point (table or number)
	@return cellX, cellY, cellZ (integers)
]]
function GridCore.worldToGrid(position, gridOrigin)
	local originX, originY, originZ = GridCore.parseGridOrigin(gridOrigin)

	-- Use floor without +0.5 so it returns the cell the position is IN
	local cellX = math.floor((position.X - originX) / GridCore.GRID_SIZE)
	local cellY = math.floor((position.Y - originY) / GridCore.GRID_SIZE)
	local cellZ = math.floor((position.Z - originZ) / GridCore.GRID_SIZE)

	return cellX, cellY, cellZ
end

--[[
	Snaps a world position to the nearest grid point
	@param position - Vector3 world position
	@param gridOrigin - Origin point (table or number)
	@return Vector3 snapped position
]]
function GridCore.snapPosition(position, gridOrigin)
	local originX, originY, originZ = GridCore.parseGridOrigin(gridOrigin)

	local relX = position.X - originX
	local relY = position.Y - originY
	local relZ = position.Z - originZ

	local snappedX = math.floor(relX / GridCore.GRID_SIZE + 0.5) * GridCore.GRID_SIZE + originX
	local snappedY = math.floor(relY / GridCore.GRID_SIZE + 0.5) * GridCore.GRID_SIZE + originY
	local snappedZ = math.floor(relZ / GridCore.GRID_SIZE + 0.5) * GridCore.GRID_SIZE + originZ

	return Vector3.new(snappedX, snappedY, snappedZ)
end

--[[
	Snaps rotation to 90-degree increments
	@param rotation - Number (degrees or steps) or CFrame
	@return rotation steps (0-3), degrees, CFrame
]]
function GridCore.snapRotation(rotation)
	local degrees
	if typeof(rotation) == "CFrame" then
		-- Use ToEulerAnglesXYZ to match GridSnapper convention
		local _, y, _ = rotation:ToEulerAnglesXYZ()
		degrees = math.deg(y)
	elseif type(rotation) == "number" then
		if rotation >= 0 and rotation <= 3 then
			degrees = rotation * 90
		else
			degrees = rotation
		end
	else
		degrees = 0
	end

	-- Normalize to 0-360
	degrees = degrees % 360
	if degrees < 0 then degrees = degrees + 360 end

	-- Snap to nearest 90
	local snappedDegrees = math.floor(degrees / 90 + 0.5) * 90 % 360
	local steps = snappedDegrees / 90

	return steps, snappedDegrees, CFrame.Angles(0, math.rad(snappedDegrees), 0)
end

return GridCore
