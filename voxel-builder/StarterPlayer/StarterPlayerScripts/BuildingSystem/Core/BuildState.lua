--[[
	BuildState Module
	Shared state for the building system
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer

-- Import grid modules
local GridSystem = ReplicatedStorage:WaitForChild("GridSystem")
local GridCore = require(GridSystem:WaitForChild("GridCore"))
local GridFootprint = require(GridSystem:WaitForChild("GridFootprint"))
local GridSnapper = require(GridSystem:WaitForChild("GridSnapper"))
local GridVisualizer = require(GridSystem:WaitForChild("GridVisualizer"))

-- Wait for Remotes folder (created by server)
local Remotes = ReplicatedStorage:WaitForChild("Remotes", 10)

local RunService = game:GetService("RunService")

-- Track all active connections by mode
local activeConnections = {}
local currentMode = nil

local BuildState = {
	-- Grid modules (exposed for other modules)
	GridCore = GridCore,
	GridFootprint = GridFootprint,
	GridSnapper = GridSnapper,
	GridVisualizer = GridVisualizer,

	-- Remote events
	Remotes = Remotes,
	isMultiplayer = Remotes ~= nil,

	-- Player reference
	player = player,
	mouse = player:GetMouse(),

	-- Placement state
	isPlacing = false,
	currentObject = nil,
	previewModel = nil,
	currentRotation = 0,
	cachedFootprint = nil,
	currentOccupiedCells = nil, -- Stores cells for current preview, shared between preview and placement

	-- Removal state
	isRemoving = false,
	hoveredObject = nil,
	removeHighlight = nil,

	-- Grid state
	occupiedGrid = {},
	placedObjects = {},
	plotObjects = {}, -- {objectId = Instance} for multiplayer

	-- Build region
	buildRegion = nil,
	gridOriginX = 0,
	gridOriginY = 0,
	gridOriginZ = 0,

	-- Visual options
	showBorders = false,
	originalTransparencies = {},

	-- Multiplayer plot state
	currentPlotId = nil,
	currentPlot = nil,

	-- Render connection (shared) - DEPRECATED: Use setActiveMode instead
	renderConnection = nil,
}

--[[
	Gets the current grid origin as a table
]]
function BuildState.getGridOrigin()
	return {
		X = BuildState.gridOriginX,
		Y = BuildState.gridOriginY,
		Z = BuildState.gridOriginZ
	}
end

--[[
	Clears the render connection if it exists
	DEPRECATED: Use clearAllConnections() instead
]]
function BuildState.clearRenderConnection()
	if BuildState.renderConnection then
		pcall(function()
			BuildState.renderConnection:Disconnect()
		end)
		BuildState.renderConnection = nil
	end
end

--[[
	Clears all active connections (safe disconnect with pcall)
]]
function BuildState.clearAllConnections()
	-- Clear legacy renderConnection
	BuildState.clearRenderConnection()

	-- Clear all tracked connections
	for modeName, connection in pairs(activeConnections) do
		if connection then
			pcall(function()
				connection:Disconnect()
			end)
		end
	end
	activeConnections = {}
	currentMode = nil
end

--[[
	Sets the active mode with a RenderStepped callback
	Automatically clears previous mode's connection
	@param modeName - Name of the mode (e.g., "PlaceMode", "RemoveMode")
	@param updateFunc - Function to call on RenderStepped
]]
function BuildState.setActiveMode(modeName, updateFunc)
	-- Clear all existing connections first
	BuildState.clearAllConnections()

	if updateFunc then
		currentMode = modeName
		activeConnections[modeName] = RunService.RenderStepped:Connect(updateFunc)
	end
end

--[[
	Gets the current active mode name
]]
function BuildState.getCurrentMode()
	return currentMode
end

--[[
	Checks if a specific mode is currently active
]]
function BuildState.isModeActive(modeName)
	return currentMode == modeName
end

--[[
	Adds an additional connection for a mode (e.g., input handling)
	@param connectionName - Unique name for this connection
	@param connection - The connection to track
]]
function BuildState.addConnection(connectionName, connection)
	if activeConnections[connectionName] then
		pcall(function()
			activeConnections[connectionName]:Disconnect()
		end)
	end
	activeConnections[connectionName] = connection
end

--[[
	Removes a specific connection by name
]]
function BuildState.removeConnection(connectionName)
	if activeConnections[connectionName] then
		pcall(function()
			activeConnections[connectionName]:Disconnect()
		end)
		activeConnections[connectionName] = nil
	end
end

return BuildState
