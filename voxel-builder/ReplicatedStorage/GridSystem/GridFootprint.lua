--[[
	GridFootprint Module - 3D VERSION
	Handles configuration and storage of object footprints on a 3D voxel grid

	Each object can have a custom 3D footprint defining which voxel cells it occupies.
	Supports rotation (0°, 90°, 180°, 270°) while maintaining grid alignment.
]]

local GridCore = require(script.Parent.GridCore)

local GridFootprint = {}

-- Expose GRID_SIZE for backwards compatibility
GridFootprint.GRID_SIZE = GridCore.GRID_SIZE

--[[
	Creates a new 3D footprint configuration (SIMPLE METHOD)

	@param width - Number of cells wide (X axis)
	@param height - Number of cells tall (Y axis)
	@param depth - Number of cells deep (Z axis)
	@return Configuration table

	Example:
		GridFootprint.new(1, 1, 1) -- Single 1x1x1 cube
		GridFootprint.new(2, 1, 2) -- 2x1x2 platform
		GridFootprint.new(1, 3, 1) -- 1x3x1 tall tower
]]
function GridFootprint.new(width, height, depth)
	assert(type(width) == "number" and width > 0, "Width must be a positive number")
	assert(type(height) == "number" and height > 0, "Height must be a positive number")
	assert(type(depth) == "number" and depth > 0, "Depth must be a positive number")

	-- Generate cells in corner-anchored pattern (NO CENTERING)
	-- Cell (0,0,0) is the anchor point
	-- For a 2x2 block, cells are: {0,0,0}, {1,0,0}, {0,0,1}, {1,0,1}
	local cells = {}

	for x = 0, width - 1 do
		for y = 0, height - 1 do
			for z = 0, depth - 1 do
				table.insert(cells, {
					x = x,
					y = y,
					z = z
				})
			end
		end
	end

	local config = {
		Cells = cells,
		OriginOffset = Vector3.new(0, 0, 0),
		GridSize = GridCore.GRID_SIZE,
		Width = width,
		Height = height,
		Depth = depth,
		StartFromBottom = false  -- Default: centered placement (explicitly false, not nil)
	}

	return config
end

--[[
	Creates a custom footprint from cell array (ADVANCED METHOD)
	Use this for complex shapes like L-shapes, stairs, etc.

	@param cells - Array of {x, y, z} tables defining occupied voxel cells
	@param originOffset - Vector3 offset from object center to grid origin (optional)
	@param startFromBottom - Boolean, if true object aligns to bottom of grid cell (for slabs/half-blocks)
	@return Configuration table
]]
function GridFootprint.newCustom(cells, originOffset, startFromBottom)
	assert(type(cells) == "table" and #cells > 0, "Footprint must have at least one cell")

	local config = {
		Cells = cells,
		OriginOffset = originOffset or Vector3.new(0, 0, 0),
		GridSize = GridCore.GRID_SIZE,
		StartFromBottom = (startFromBottom == true)  -- Explicitly convert to boolean
	}

	return config
end

--[[
	Rotates a footprint by 90-degree increments around the Y axis

	@param footprint - GridFootprint configuration
	@param rotationSteps - Number of 90° rotations (0-3)
	@return Rotated footprint configuration
]]
function GridFootprint.rotate(footprint, rotationSteps)
	rotationSteps = rotationSteps % 4

	-- No rotation needed
	if rotationSteps == 0 then
		return footprint
	end

	-- Rotate each cell around Y axis (vertical)
	local rotatedCells = {}
	local minX, minY, minZ = math.huge, math.huge, math.huge

	for _, cell in ipairs(footprint.Cells) do
		local x, y, z = cell.x, cell.y, cell.z
		local newX, newZ

		if rotationSteps == 1 then
			-- 90° clockwise: x' = -z, z' = x
			newX = -z
			newZ = x
		elseif rotationSteps == 2 then
			-- 180°: x' = -x, z' = -z
			newX = -x
			newZ = -z
		elseif rotationSteps == 3 then
			-- 270° clockwise (90° counter-clockwise): x' = z, z' = -x
			newX = z
			newZ = -x
		end

		table.insert(rotatedCells, {x = newX, y = y, z = newZ})
		minX = math.min(minX, newX)
		minY = math.min(minY, y)
		minZ = math.min(minZ, newZ)
	end

	-- Normalize cells so minimum is at {0,0,0}
	-- This ensures placement works correctly regardless of rotation
	local normalizedCells = {}
	for _, cell in ipairs(rotatedCells) do
		table.insert(normalizedCells, {
			x = cell.x - minX,
			y = cell.y - minY,
			z = cell.z - minZ
		})
	end

	-- Create new footprint with normalized rotated cells
	local rotatedFootprint = GridFootprint.newCustom(
		normalizedCells,
		footprint.OriginOffset,
		footprint.StartFromBottom
	)

	-- Preserve metadata
	rotatedFootprint.GridSize = footprint.GridSize

	return rotatedFootprint
end

--[[
	Normalizes footprint cells so minimum x,y,z = 0
	Useful for ensuring consistent placement
]]
function GridFootprint.normalize(footprint)
	local minX, minY, minZ = math.huge, math.huge, math.huge

	for _, cell in ipairs(footprint.Cells) do
		minX = math.min(minX, cell.x)
		minY = math.min(minY, cell.y)
		minZ = math.min(minZ, cell.z)
	end

	local normalized = {}
	for _, cell in ipairs(footprint.Cells) do
		table.insert(normalized, {
			x = cell.x - minX,
			y = cell.y - minY,
			z = cell.z - minZ
		})
	end

	return GridFootprint.newCustom(normalized, footprint.OriginOffset)
end

--[[
	Saves 3D footprint configuration to an object's attributes
]]
function GridFootprint.saveToObject(object, footprint)
	-- Encode cells as JSON-like string
	local cellsData = {}
	for i, cell in ipairs(footprint.Cells) do
		table.insert(cellsData, cell.x .. "," .. cell.y .. "," .. cell.z)
	end

	object:SetAttribute("GridFootprint", table.concat(cellsData, ";"))
	object:SetAttribute("GridOriginX", footprint.OriginOffset.X)
	object:SetAttribute("GridOriginY", footprint.OriginOffset.Y)
	object:SetAttribute("GridOriginZ", footprint.OriginOffset.Z)
	object:SetAttribute("GridSize", footprint.GridSize)
	object:SetAttribute("Is3D", true) -- Mark as 3D footprint
	-- Explicitly save StartFromBottom as boolean (true or false, never nil)
	object:SetAttribute("StartFromBottom", (footprint.StartFromBottom == true))
end

--[[
	Loads 3D footprint configuration from an object's attributes
]]
function GridFootprint.loadFromObject(object)
	local cellsString = object:GetAttribute("GridFootprint")
	if not cellsString then
		return nil
	end

	local cells = {}
	local is3D = object:GetAttribute("Is3D")

	for cellStr in string.gmatch(cellsString, "[^;]+") do
		if is3D then
			-- 3D format: x,y,z
			local x, y, z = string.match(cellStr, "([^,]+),([^,]+),([^,]+)")
			local nx, ny, nz = tonumber(x), tonumber(y), tonumber(z)
			if nx and ny and nz then
				table.insert(cells, {x = nx, y = ny, z = nz})
			else
				warn("Invalid cell data (3D): " .. cellStr)
			end
		else
			-- Legacy 2D format: x,z (assume y=0)
			local x, z = string.match(cellStr, "([^,]+),([^,]+)")
			local nx, nz = tonumber(x), tonumber(z)
			if nx and nz then
				table.insert(cells, {x = nx, y = 0, z = nz})
			else
				warn("Invalid cell data (2D): " .. cellStr)
			end
		end
	end

	-- Return nil if no valid cells were parsed
	if #cells == 0 then
		warn("No valid cells found in GridFootprint attribute")
		return nil
	end

	local originOffset = Vector3.new(
		object:GetAttribute("GridOriginX") or 0,
		object:GetAttribute("GridOriginY") or 0,
		object:GetAttribute("GridOriginZ") or 0
	)

	-- Load StartFromBottom attribute (explicitly convert to boolean)
	local startFromBottom = (object:GetAttribute("StartFromBottom") == true)

	-- Check if this is a simple rectangular footprint
	if #cells > 0 then
		-- Detect width, height, depth
		local minX, maxX = math.huge, -math.huge
		local minY, maxY = math.huge, -math.huge
		local minZ, maxZ = math.huge, -math.huge

		for _, cell in ipairs(cells) do
			minX = math.min(minX, cell.x)
			maxX = math.max(maxX, cell.x)
			minY = math.min(minY, cell.y)
			maxY = math.max(maxY, cell.y)
			minZ = math.min(minZ, cell.z)
			maxZ = math.max(maxZ, cell.z)
		end

		local width = maxX - minX + 1
		local height = maxY - minY + 1
		local depth = maxZ - minZ + 1

		-- Store dimensions
		local config = GridFootprint.newCustom(cells, originOffset, startFromBottom)
		config.Width = width
		config.Height = height
		config.Depth = depth
		return config
	end

	return GridFootprint.newCustom(cells, originOffset, startFromBottom)
end

--[[
	Gets bounding box of 3D footprint in grid cells
	@return minX, maxX, minY, maxY, minZ, maxZ
]]
function GridFootprint.getBounds(footprint)
	local minX, maxX = math.huge, -math.huge
	local minY, maxY = math.huge, -math.huge
	local minZ, maxZ = math.huge, -math.huge

	for _, cell in ipairs(footprint.Cells) do
		minX = math.min(minX, cell.x)
		maxX = math.max(maxX, cell.x)
		minY = math.min(minY, cell.y)
		maxY = math.max(maxY, cell.y)
		minZ = math.min(minZ, cell.z)
		maxZ = math.max(maxZ, cell.z)
	end

	return minX, maxX, minY, maxY, minZ, maxZ
end

--[[
	Gets the dimensions of the footprint
	@return width, height, depth (in cells)
]]
function GridFootprint.getDimensions(footprint)
	local minX, maxX, minY, maxY, minZ, maxZ = GridFootprint.getBounds(footprint)

	return maxX - minX + 1, maxY - minY + 1, maxZ - minZ + 1
end

return GridFootprint
