--[[
	PlotManager Module - Server Side
	Manages player plots for multiplayer building

	Features:
	- Plot creation and ownership tracking
	- Player assignment/release of plots
	- Build permission checking
	- Plot data persistence support
]]

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")

-- Sub-modules
local PlotVisuals = require(script.Parent:WaitForChild("PlotVisuals"))
local PlotOwnership = require(script.Parent:WaitForChild("PlotOwnership"))
local PlotGrid = require(ServerStorage:WaitForChild("GridSystem"):WaitForChild("PlotGrid"))

local PlotManager = {}
PlotManager.__index = PlotManager

-- Grid configuration from GridCore (single source of truth)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GridCore = require(ReplicatedStorage:WaitForChild("GridSystem"):WaitForChild("GridCore"))
local GRID_SIZE = GridCore.GRID_SIZE

-- State
local plots = {} -- {plotId = Plot}
local playerPlots = {} -- {UserId = plotId}

--------------------------------------------------------------------------------
-- Initialization
--------------------------------------------------------------------------------

--[[
	Initializes plots from workspace.PlayerPlots
]]
function PlotManager.initialize()
	print("[PlotManager] Initializing...")

	local plotsFolder = workspace:FindFirstChild("PlayerPlots")
		or workspace:FindFirstChild("PlayersPlots")

	if plotsFolder then
		for _, child in ipairs(plotsFolder:GetChildren()) do
			if child:IsA("BasePart") then
				PlotManager.registerPlot(child)
			elseif child:IsA("Model") or child:IsA("Folder") then
				PlotManager.registerPlotFromModel(child)
			end
		end
	else
		warn("[PlotManager] No PlayerPlots folder found in workspace")
	end

	-- Create default plots if none found
	if next(plots) == nil then
		print("[PlotManager] No plots found, creating default plots...")
		PlotManager.createDefaultPlots(4)
	end

	print("[PlotManager] Initialized with", PlotManager.getPlotCount(), "plots")

	-- NOTE: PlayerRemoving cleanup is handled by PlacementHandler.lua
	-- which calls clearPlotObjects() then releasePlot() in the correct order

	return PlotManager
end

--------------------------------------------------------------------------------
-- Plot Registration
--------------------------------------------------------------------------------

--[[
	Registers a plot from a Model or Folder (supports layer structure)
]]
function PlotManager.registerPlotFromModel(plotModel)
	local plotId = plotModel.Name

	if plots[plotId] then
		warn("[PlotManager] Plot already registered:", plotId)
		return false
	end

	-- Find the floor/base part
	local floorPart = plotModel:FindFirstChild("Floor")
		or plotModel:FindFirstChild("Base")
		or plotModel:FindFirstChild("Ground")

	if not floorPart then
		for _, child in ipairs(plotModel:GetDescendants()) do
			if child:IsA("BasePart") then
				floorPart = child
				break
			end
		end
	end

	if not floorPart then
		warn("[PlotManager] Plot has no floor/base part:", plotId)
		return false
	end

	-- Calculate bounding box
	local minX, minY, minZ = math.huge, math.huge, math.huge
	local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge

	for _, child in ipairs(plotModel:GetDescendants()) do
		if child:IsA("BasePart") then
			local pos = child.Position
			local size = child.Size / 2
			minX = math.min(minX, pos.X - size.X)
			minY = math.min(minY, pos.Y - size.Y)
			minZ = math.min(minZ, pos.Z - size.Z)
			maxX = math.max(maxX, pos.X + size.X)
			maxY = math.max(maxY, pos.Y + size.Y)
			maxZ = math.max(maxZ, pos.Z + size.Z)
		end
	end

	-- Find layers
	local botLayer = plotModel:FindFirstChild("BotLayer")
	local midLayer = plotModel:FindFirstChild("MidLayer")
	local topLayer = plotModel:FindFirstChild("TopLayer")

	-- Find Limit part (for bounds/position/size)
	local limitPart = plotModel:FindFirstChild("Limit")

	-- Find Spawn point
	local spawnPart = plotModel:FindFirstChild("Spawn")

	-- Check for pre-made grid attributes (from PlotSetup plugin)
	-- Attributes might be on the model OR on the Limit part (plugin bug workaround)
	local gridOriginX = plotModel:GetAttribute("GridOriginX")
	local gridOriginY = plotModel:GetAttribute("GridOriginY")
	local gridOriginZ = plotModel:GetAttribute("GridOriginZ")
	local cellsX = plotModel:GetAttribute("CellsX")
	local cellsY = plotModel:GetAttribute("CellsY")
	local cellsZ = plotModel:GetAttribute("CellsZ")

	-- Also check Limit part for attributes (plugin may have set them there)
	if limitPart and (not gridOriginX or not gridOriginY or not gridOriginZ) then
		gridOriginX = gridOriginX or limitPart:GetAttribute("GridOriginX")
		gridOriginY = gridOriginY or limitPart:GetAttribute("GridOriginY")
		gridOriginZ = gridOriginZ or limitPart:GetAttribute("GridOriginZ")
		cellsX = cellsX or limitPart:GetAttribute("CellsX")
		cellsY = cellsY or limitPart:GetAttribute("CellsY")
		cellsZ = cellsZ or limitPart:GetAttribute("CellsZ")
	end

	-- Check for pre-made grid visualization BEFORE calculating origin
	-- Grid might be a direct child or inside the Limit part (depends on how plugin was used)
	local gridVisualization = plotModel:FindFirstChild("GridVisualization")
	if not gridVisualization and limitPart then
		gridVisualization = limitPart:FindFirstChild("GridVisualization")
	end
	-- Also check recursively as fallback
	if not gridVisualization then
		gridVisualization = plotModel:FindFirstChild("GridVisualization", true)
	end
	local hasPreMadeGrid = gridVisualization ~= nil

	print("[PlotManager] Plot:", plotId, "hasPreMadeGrid:", hasPreMadeGrid)
	print("[PlotManager] Attributes - X:", gridOriginX, "Y:", gridOriginY, "Z:", gridOriginZ)

	-- If Limit part exists, use it for bounds (more accurate)
	if limitPart and limitPart:IsA("BasePart") then
		local limitPos = limitPart.Position
		local limitSize = limitPart.Size
		minX = limitPos.X - limitSize.X / 2
		maxX = limitPos.X + limitSize.X / 2
		minZ = limitPos.Z - limitSize.Z / 2
		maxZ = limitPos.Z + limitSize.Z / 2
		-- Y bounds stay from full calculation (includes all layers)
	end

	-- PRIORITY 1: If there's a pre-made grid, ALWAYS extract Y from floor lines
	-- This is the most reliable source as it's what the player sees
	if hasPreMadeGrid then
		local floorLine = gridVisualization:FindFirstChild("FloorLine_X_0")
			or gridVisualization:FindFirstChild("GridLine_XZ_X_0")
		if floorLine and floorLine:IsA("BasePart") then
			local extractedY = floorLine.Position.Y
			if gridOriginY and math.abs(gridOriginY - extractedY) > 0.1 then
				print("[PlotManager] WARNING: Attribute gridOriginY", gridOriginY, "differs from floor line", extractedY)
			end
			gridOriginY = extractedY
			print("[PlotManager] Using floor line Y position:", gridOriginY)
		end
	end

	-- PRIORITY 2: Use attributes or calculate
	if not gridOriginX or not gridOriginZ then
		gridOriginX = gridOriginX or minX
		gridOriginZ = gridOriginZ or minZ
	end

	-- PRIORITY 3: Fallback for Y if still not set
	if not gridOriginY then
		if botLayer then
			local botMaxY = -math.huge
			for _, child in ipairs(botLayer:GetDescendants()) do
				if child:IsA("BasePart") then
					local topY = child.Position.Y + child.Size.Y / 2
					botMaxY = math.max(botMaxY, topY)
				end
			end
			if botMaxY > -math.huge then
				gridOriginY = botMaxY
				print("[PlotManager] Using BotLayer top Y:", gridOriginY)
			else
				gridOriginY = floorPart.Position.Y + floorPart.Size.Y / 2
				print("[PlotManager] Using floor part top Y:", gridOriginY)
			end
		else
			gridOriginY = floorPart.Position.Y + floorPart.Size.Y / 2
			print("[PlotManager] Using floor part top Y:", gridOriginY)
		end
	end

	-- Debug: Show final grid origin
	print("[PlotManager] Final gridOrigin for", plotId, "- X:", gridOriginX, "Y:", gridOriginY, "Z:", gridOriginZ)

	-- Create plot data
	local plot = {
		id = plotId,
		part = plotModel,
		floorPart = floorPart,
		limitPart = limitPart,
		spawnPart = spawnPart,
		owner = nil,
		ownerId = nil,
		placedObjects = {},
		occupiedGrid = {},
		gridOriginX = gridOriginX,
		gridOriginY = gridOriginY,
		gridOriginZ = gridOriginZ,
		cellsX = cellsX,
		cellsY = cellsY,
		cellsZ = cellsZ,
		hasPreMadeGrid = hasPreMadeGrid,
		bounds = {
			minX = minX, maxX = maxX,
			minY = minY, maxY = maxY,
			minZ = minZ, maxZ = maxZ,
		},
		layers = {
			BotLayer = botLayer,
			MidLayer = midLayer,
			TopLayer = topLayer,
		},
	}

	plots[plotId] = plot

	-- Only create runtime grid if no pre-made grid exists
	if not hasPreMadeGrid and floorPart:IsA("BasePart") then
		PlotVisuals.createGridLinesForPlot(plot)
	end

	PlotVisuals.createPlotLabel(plotModel, plotId)

	local gridSource = hasPreMadeGrid and "(pre-made grid)" or "(generated grid)"
	print("[PlotManager] Registered plot from model:", plotId, gridSource)
	return true
end

--[[
	Registers a BasePart as a buildable plot
]]
function PlotManager.registerPlot(plotPart, plotId)
	plotId = plotId or plotPart.Name

	if plots[plotId] then
		warn("[PlotManager] Plot already registered:", plotId)
		return false
	end

	local gridOriginX = plotPart.Position.X - (plotPart.Size.X / 2)
	local gridOriginY = plotPart.Position.Y + (plotPart.Size.Y / 2)
	local gridOriginZ = plotPart.Position.Z - (plotPart.Size.Z / 2)

	local plot = {
		id = plotId,
		part = plotPart,
		floorPart = plotPart,
		owner = nil,
		ownerId = nil,
		placedObjects = {},
		occupiedGrid = {},
		gridOriginX = gridOriginX,
		gridOriginY = gridOriginY,
		gridOriginZ = gridOriginZ,
		bounds = {
			minX = gridOriginX,
			maxX = plotPart.Position.X + (plotPart.Size.X / 2),
			minY = plotPart.Position.Y - (plotPart.Size.Y / 2),
			maxY = plotPart.Position.Y + (plotPart.Size.Y / 2),
			minZ = gridOriginZ,
			maxZ = plotPart.Position.Z + (plotPart.Size.Z / 2),
		},
		layers = {
			BotLayer = nil,
			MidLayer = nil,
			TopLayer = nil,
		},
	}

	plots[plotId] = plot

	PlotVisuals.createGridLines(plotPart)
	PlotVisuals.createPlotLabel(plotPart, plotId)

	print("[PlotManager] Registered plot:", plotId)
	return true
end

--[[
	Creates default plots in a grid pattern
]]
function PlotManager.createDefaultPlots(count)
	local plotSize = Vector3.new(80, 1, 80)
	local spacing = 20

	local plotsFolder = workspace:FindFirstChild("PlayerPlots")
	if not plotsFolder then
		plotsFolder = Instance.new("Folder")
		plotsFolder.Name = "PlayerPlots"
		plotsFolder.Parent = workspace
	end

	local cols = math.ceil(math.sqrt(count))

	for i = 1, count do
		local row = math.floor((i - 1) / cols)
		local col = (i - 1) % cols

		local x = col * (plotSize.X + spacing)
		local z = row * (plotSize.Z + spacing)

		local plot = Instance.new("Part")
		plot.Name = "Plot_" .. i
		plot.Size = plotSize
		plot.Position = Vector3.new(x, plotSize.Y / 2, z)
		plot.Anchored = true
		plot.Material = Enum.Material.SmoothPlastic
		plot.Color = Color3.fromRGB(45, 45, 50)
		plot.Parent = plotsFolder

		PlotManager.registerPlot(plot)
	end
end

--------------------------------------------------------------------------------
-- Ownership (delegated to PlotOwnership module)
--------------------------------------------------------------------------------

function PlotManager.claimPlot(player, plotId)
	return PlotOwnership.claimPlot(plots, playerPlots, player, plotId, function(id)
		PlotVisuals.updatePlotLabel(plots[id])
	end)
end

function PlotManager.releasePlot(player)
	return PlotOwnership.releasePlot(plots, playerPlots, player, function(id)
		PlotVisuals.updatePlotLabel(plots[id])
	end)
end

function PlotManager.canBuildAt(player, position)
	return PlotOwnership.canBuildAt(plots, player, position, PlotGrid.isPositionInPlot)
end

function PlotManager.getPlayerPlot(player)
	return PlotOwnership.getPlayerPlot(plots, playerPlots, player)
end

function PlotManager.getAvailablePlots()
	return PlotOwnership.getAvailablePlots(plots)
end

function PlotManager.getPlotStatuses()
	return PlotOwnership.getPlotStatuses(plots)
end

--------------------------------------------------------------------------------
-- Grid & Position (delegated to PlotGrid module)
--------------------------------------------------------------------------------

function PlotManager.isPositionInPlot(position, plot)
	return PlotGrid.isPositionInPlot(position, plot)
end

function PlotManager.getPlotGridOrigin(plotId)
	return PlotGrid.getGridOrigin(plots[plotId])
end

function PlotManager.canDestroyBlock(block, plotId)
	return PlotGrid.canDestroyBlock(plots, block, plotId)
end

function PlotManager.getDestroyableBlocks(plotId)
	return PlotGrid.getDestroyableBlocks(plots[plotId])
end

function PlotManager.recordPlacement(plotId, objectData)
	return PlotGrid.recordPlacement(plots[plotId], objectData)
end

function PlotManager.removeObjectRecord(plotId, objectId)
	return PlotGrid.removeObjectRecord(plots[plotId], objectId)
end

function PlotManager.checkCellsAvailable(plotId, cells)
	return PlotGrid.checkCellsAvailable(plots[plotId], cells)
end

function PlotManager.getPlotObjects(plotId)
	return PlotGrid.getPlotObjects(plots[plotId])
end

function PlotManager.clearPlot(plotId)
	return PlotGrid.clearPlot(plots[plotId])
end

function PlotManager.updateObjectConfig(plotId, objectId, configType, value)
	local plot = plots[plotId]
	if not plot then return false end

	-- Find the object data in placedObjects
	for _, objData in ipairs(plot.placedObjects) do
		if objData.id == objectId then
			-- Update the config field
			if configType == "color" then
				objData.color = value
			elseif configType == "material" then
				objData.material = value
			end
			return true
		end
	end

	return false
end

--------------------------------------------------------------------------------
-- Getters
--------------------------------------------------------------------------------

function PlotManager.getPlot(plotId)
	return plots[plotId]
end

function PlotManager.getAllPlots()
	return plots
end

function PlotManager.getPlotCount()
	local count = 0
	for _ in pairs(plots) do
		count = count + 1
	end
	return count
end

--------------------------------------------------------------------------------
-- Visual Updates (delegated to PlotVisuals module)
--------------------------------------------------------------------------------

function PlotManager.updatePlotVisual(plotId)
	PlotVisuals.updatePlotLabel(plots[plotId])
end

return PlotManager
