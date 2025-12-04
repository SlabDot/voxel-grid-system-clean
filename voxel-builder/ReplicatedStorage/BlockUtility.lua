--[[
	BlockUtility - Shared block utilities for client and server

	Consolidates duplicate code patterns:
	- Hierarchy walking (find block from hit instance)
	- Template finding (find block template by name)
	- Plot folder lookup (cached)
	- Bounding box calculation from cells
	- Block validation

	Can be used by both client and server for consistent behavior.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BlockUtility = {}

-- ============================================================================
-- CACHES
-- ============================================================================

-- Cache for plots folder (avoids FindFirstChild every call)
local plotsFolderCache = nil

-- Cache for blocks folder
local blocksFolderCache = nil

-- ============================================================================
-- PLOT FOLDER UTILITIES
-- ============================================================================

--[[
	Gets the PlayerPlots folder (cached)
	@return Folder or nil
]]
function BlockUtility.getPlotsFolder()
	if not plotsFolderCache or not plotsFolderCache.Parent then
		plotsFolderCache = workspace:FindFirstChild("PlayerPlots")
			or workspace:FindFirstChild("PlayersPlots")
	end
	return plotsFolderCache
end

--[[
	Gets a plot by ID
	@param plotId - The plot ID (e.g., "Plot 1")
	@return Instance or nil
]]
function BlockUtility.getPlotById(plotId)
	local plotsFolder = BlockUtility.getPlotsFolder()
	if not plotsFolder then
		return nil
	end
	return plotsFolder:FindFirstChild(plotId)
end

--[[
	Gets the PlacedObjects folder for a plot
	@param plotPart - The plot instance
	@return Folder or nil
]]
function BlockUtility.getPlacedObjectsFolder(plotPart)
	if not plotPart then
		return nil
	end
	return plotPart:FindFirstChild("PlacedObjects")
end

--[[
	Gets a plot by owner ID
	@param ownerUserId - The owner's UserId
	@return Instance or nil
]]
function BlockUtility.getPlotByOwnerId(ownerUserId)
	local plotsFolder = BlockUtility.getPlotsFolder()
	if not plotsFolder then
		return nil
	end

	for _, plot in ipairs(plotsFolder:GetChildren()) do
		if plot:GetAttribute("OwnerId") == ownerUserId then
			return plot
		end
	end
	return nil
end

-- ============================================================================
-- TEMPLATE FINDING
-- ============================================================================

--[[
	Gets the Blocks folder (cached)
	@return Folder or nil
]]
local function getBlocksFolder()
	if not blocksFolderCache or not blocksFolderCache.Parent then
		blocksFolderCache = ReplicatedStorage:FindFirstChild("Blocks")
	end
	return blocksFolderCache
end

--[[
	Finds a template by name in ReplicatedStorage.Blocks
	Searches through all category folders
	@param templateName - The template name to find
	@return Instance or nil
]]
function BlockUtility.findTemplate(templateName)
	local blocksFolder = getBlocksFolder()
	if not blocksFolder then
		return nil
	end

	for _, categoryFolder in ipairs(blocksFolder:GetChildren()) do
		if categoryFolder:IsA("Folder") then
			local template = categoryFolder:FindFirstChild(templateName)
			if template then
				return template
			end
		end
	end
	return nil
end

--[[
	Extracts the original template name from a placed object
	Placed objects have format: "TemplateName_uniqueId" (e.g., "Defense_Cube_b335328b")
	@param object - The placed object
	@return string - The template name
]]
function BlockUtility.getTemplateName(object)
	-- Check for TemplateName attribute first (most reliable)
	local attrName = object:GetAttribute("TemplateName")
	if attrName then
		return attrName
	end

	-- Pattern: remove last underscore and 8 hex characters (unique ID)
	local objectName = object.Name
	local templateName = objectName:match("^(.+)_%x+$")
	if templateName then
		return templateName
	end

	-- Fallback: return original name
	return objectName
end

-- ============================================================================
-- HIERARCHY WALKING
-- ============================================================================

--[[
	Finds a placed block from a hit instance by walking up the hierarchy
	Looks for an object with ObjectId attribute (indicating it was placed)
	@param hitInstance - The instance that was hit by raycast
	@return Instance or nil - The placed block, or nil if not found
]]
function BlockUtility.findBlockInHierarchy(hitInstance)
	if not hitInstance then
		return nil
	end

	-- Check if hit instance itself has ObjectId
	if hitInstance:GetAttribute("ObjectId") then
		return hitInstance
	end

	-- Walk up hierarchy to find parent Model with ObjectId
	local checkObject = hitInstance
	while checkObject.Parent and checkObject.Parent ~= workspace do
		if checkObject.Parent:IsA("Model") then
			local parent = checkObject.Parent
			if parent:GetAttribute("ObjectId") then
				return parent
			end
		end
		checkObject = checkObject.Parent
	end

	-- No ObjectId found = not a placed block
	return nil
end

--[[
	Finds a block with OwnerId attribute by walking up hierarchy
	Used for permission checking
	@param hitInstance - The instance that was hit
	@return Instance or nil - The object with OwnerId, or nil
]]
function BlockUtility.findOwnerInHierarchy(hitInstance)
	if not hitInstance then
		return nil
	end

	-- Check if hit instance itself has OwnerId
	if hitInstance:GetAttribute("OwnerId") then
		return hitInstance
	end

	-- Walk up hierarchy
	local object = hitInstance
	while object and object.Parent ~= workspace do
		if object:GetAttribute("OwnerId") then
			return object
		end
		object = object.Parent
	end

	return nil
end

-- ============================================================================
-- BLOCK VALIDATION
-- ============================================================================

--[[
	Checks if an object is a placed block (has ObjectId)
	@param obj - The object to check
	@return boolean
]]
function BlockUtility.isPlacedBlock(obj)
	return obj ~= nil and obj:GetAttribute("ObjectId") ~= nil
end

--[[
	Gets the ObjectId of a placed block
	@param obj - The object to check
	@return string or nil
]]
function BlockUtility.getObjectId(obj)
	return obj and obj:GetAttribute("ObjectId")
end

--[[
	Gets the OwnerId of a placed block
	@param obj - The object to check
	@return number or nil
]]
function BlockUtility.getOwnerId(obj)
	return obj and obj:GetAttribute("OwnerId")
end

--[[
	Gets the PlotId of a placed block
	@param obj - The object to check
	@return string or nil
]]
function BlockUtility.getPlotId(obj)
	return obj and obj:GetAttribute("PlotId")
end

-- ============================================================================
-- BOUNDING BOX CALCULATION
-- ============================================================================

--[[
	Calculates bounding box from occupied cells
	@param cells - Array of {x, y, z} cell coordinates
	@param gridSize - Size of each grid cell (default 4)
	@param gridOrigin - Grid origin {X, Y, Z} or Vector3
	@return CFrame, Vector3 (center CFrame and size) or nil if no cells
]]
function BlockUtility.calculateBoundsFromCells(cells, gridSize, gridOrigin)
	if not cells or #cells == 0 then
		return nil, nil
	end

	gridSize = gridSize or 4

	-- Parse grid origin
	local originX, originY, originZ
	if type(gridOrigin) == "table" then
		originX = gridOrigin.X or gridOrigin[1] or 0
		originY = gridOrigin.Y or gridOrigin[2] or 0
		originZ = gridOrigin.Z or gridOrigin[3] or 0
	elseif typeof(gridOrigin) == "Vector3" then
		originX, originY, originZ = gridOrigin.X, gridOrigin.Y, gridOrigin.Z
	else
		originX, originY, originZ = 0, 0, 0
	end

	-- Find min/max cell coordinates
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

	-- Convert cell bounds to world space
	local minWorldX = originX + minX * gridSize
	local minWorldY = originY + minY * gridSize
	local minWorldZ = originZ + minZ * gridSize

	local maxWorldX = originX + (maxX + 1) * gridSize
	local maxWorldY = originY + (maxY + 1) * gridSize
	local maxWorldZ = originZ + (maxZ + 1) * gridSize

	-- Calculate center and size
	local centerX = (minWorldX + maxWorldX) / 2
	local centerY = (minWorldY + maxWorldY) / 2
	local centerZ = (minWorldZ + maxWorldZ) / 2

	local sizeX = maxWorldX - minWorldX
	local sizeY = maxWorldY - minWorldY
	local sizeZ = maxWorldZ - minWorldZ

	return CFrame.new(centerX, centerY, centerZ), Vector3.new(sizeX, sizeY, sizeZ)
end

--[[
	Calculates cell world position from grid coordinates
	@param cellX, cellY, cellZ - Grid cell coordinates
	@param gridSize - Size of each grid cell
	@param gridOrigin - Grid origin {X, Y, Z} or Vector3
	@return Vector3 - World position of cell corner
]]
function BlockUtility.cellToWorld(cellX, cellY, cellZ, gridSize, gridOrigin)
	gridSize = gridSize or 4

	-- Parse grid origin
	local originX, originY, originZ
	if type(gridOrigin) == "table" then
		originX = gridOrigin.X or gridOrigin[1] or 0
		originY = gridOrigin.Y or gridOrigin[2] or 0
		originZ = gridOrigin.Z or gridOrigin[3] or 0
	elseif typeof(gridOrigin) == "Vector3" then
		originX, originY, originZ = gridOrigin.X, gridOrigin.Y, gridOrigin.Z
	else
		originX, originY, originZ = 0, 0, 0
	end

	return Vector3.new(
		originX + cellX * gridSize,
		originY + cellY * gridSize,
		originZ + cellZ * gridSize
	)
end

-- ============================================================================
-- CACHE MANAGEMENT
-- ============================================================================

--[[
	Clears all caches (useful when switching plots or leaving game)
]]
function BlockUtility.clearCaches()
	plotsFolderCache = nil
	blocksFolderCache = nil
end

return BlockUtility
