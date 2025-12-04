--[[
	PlotGrid Module
	Handles grid cell tracking, position checks, and object placement records
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GridCore = require(ReplicatedStorage.GridSystem.GridCore)

local PlotGrid = {}

-- Small tolerance for floating point comparisons
local EPSILON = 0.01

--[[
	Checks if a position is within a plot's bounds
	Uses epsilon tolerance to handle floating point precision issues
]]
function PlotGrid.isPositionInPlot(position, plot)
	if plot.bounds then
		return position.X >= plot.bounds.minX - EPSILON
			and position.X <= plot.bounds.maxX + EPSILON
			and position.Z >= plot.bounds.minZ - EPSILON
			and position.Z <= plot.bounds.maxZ + EPSILON
			and position.Y >= plot.gridOriginY - EPSILON
	end

	-- Fallback for old structure
	local part = plot.part
	if part:IsA("BasePart") then
		local relativePos = part.CFrame:PointToObjectSpace(position)
		local halfSize = part.Size / 2
		return math.abs(relativePos.X) <= halfSize.X + EPSILON
			and math.abs(relativePos.Z) <= halfSize.Z + EPSILON
			and position.Y >= plot.gridOriginY - EPSILON
	end

	return false
end

--[[
	Gets the grid origin for a plot
	@param plot - Plot data
	@return table {X, Y, Z} or nil
]]
function PlotGrid.getGridOrigin(plot)
	if not plot then return nil end

	return {
		X = plot.gridOriginX,
		Y = plot.gridOriginY,
		Z = plot.gridOriginZ,
	}
end

--[[
	Checks if a block can be destroyed based on its layer
	@param plots - The plots table
	@param block - The BasePart to check
	@param plotId - The plot ID (optional)
	@return canDestroy, reason
]]
function PlotGrid.canDestroyBlock(plots, block, plotId)
	local plot = plotId and plots[plotId] or nil

	if not plot then
		for id, p in pairs(plots) do
			if block:IsDescendantOf(p.part) then
				plot = p
				break
			end
		end
	end

	if not plot then
		return false, "Block is not in any plot"
	end

	-- BotLayer blocks cannot be destroyed
	if plot.layers and plot.layers.BotLayer then
		if block:IsDescendantOf(plot.layers.BotLayer) then
			return false, "Bottom layer blocks cannot be destroyed"
		end
	end

	-- MidLayer and TopLayer can be destroyed
	if plot.layers then
		if plot.layers.MidLayer and block:IsDescendantOf(plot.layers.MidLayer) then
			return true, "MidLayer"
		end
		if plot.layers.TopLayer and block:IsDescendantOf(plot.layers.TopLayer) then
			return true, "TopLayer"
		end
	end

	return true, "No layer restrictions"
end

--[[
	Gets all destroyable blocks in a plot
	@param plot - Plot data
	@return array of blocks
]]
function PlotGrid.getDestroyableBlocks(plot)
	if not plot then return {} end

	local blocks = {}

	if plot.layers and plot.layers.MidLayer then
		for _, child in ipairs(plot.layers.MidLayer:GetDescendants()) do
			if child:IsA("BasePart") then
				table.insert(blocks, child)
			end
		end
	end

	if plot.layers and plot.layers.TopLayer then
		for _, child in ipairs(plot.layers.TopLayer:GetDescendants()) do
			if child:IsA("BasePart") then
				table.insert(blocks, child)
			end
		end
	end

	return blocks
end

--[[
	Records a placed object on a plot
	@param plot - Plot data
	@param objectData - Data about the placed object
]]
function PlotGrid.recordPlacement(plot, objectData)
	if not plot then return false end

	table.insert(plot.placedObjects, objectData)

	if objectData.occupiedCells then
		for _, cell in ipairs(objectData.occupiedCells) do
			local key = GridCore.cellKey(cell.x, cell.y, cell.z)
			plot.occupiedGrid[key] = objectData
		end
	end

	return true
end

--[[
	Removes a placed object record from a plot
	@param plot - Plot data
	@param objectId - Unique ID of the object
]]
function PlotGrid.removeObjectRecord(plot, objectId)
	if not plot then return false end

	for i, objData in ipairs(plot.placedObjects) do
		if objData.id == objectId then
			if objData.occupiedCells then
				for _, cell in ipairs(objData.occupiedCells) do
					local key = GridCore.cellKey(cell.x, cell.y, cell.z)
					plot.occupiedGrid[key] = nil
				end
			end

			table.remove(plot.placedObjects, i)
			return true
		end
	end

	return false
end

--[[
	Checks if grid cells are available on a plot
	@param plot - Plot data
	@param cells - Array of {x, y, z} cells to check
	@return available, conflicts
]]
function PlotGrid.checkCellsAvailable(plot, cells)
	if not plot then return false, {} end

	local conflicts = {}
	for _, cell in ipairs(cells) do
		local key = GridCore.cellKey(cell.x, cell.y, cell.z)
		if plot.occupiedGrid[key] then
			table.insert(conflicts, cell)
		end
	end

	return #conflicts == 0, conflicts
end

--[[
	Gets all placed objects on a plot
]]
function PlotGrid.getPlotObjects(plot)
	if not plot then return {} end
	return plot.placedObjects
end

--[[
	Clears all objects from a plot
]]
function PlotGrid.clearPlot(plot)
	if not plot then return false end

	plot.placedObjects = {}
	plot.occupiedGrid = {}
	return true
end

return PlotGrid
