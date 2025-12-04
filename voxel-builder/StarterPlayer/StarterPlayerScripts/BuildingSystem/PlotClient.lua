--[[
	PlotClient Module
	Handles multiplayer plot management on the client
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BuildState = require(script.Parent.BuildState)
local BuildRegion = require(script.Parent.BuildRegion)
local BlockWireframes = require(script.Parent.BlockWireframes)

-- PermissionClient reference (set by init.lua to avoid circular require)
local PermissionClient = nil

local GridCore = BuildState.GridCore
local GridVisualizer = BuildState.GridVisualizer

local PlotClient = {}

-- Allow init.lua to set PermissionClient reference after both modules load
function PlotClient.setPermissionClient(permClient)
	PermissionClient = permClient
end

-- Helper to hide/show a plot's grid visualization (exposed publicly)
function PlotClient.setPlotGridVisible(plotPart, visible)
	if not plotPart then return end

	local gridVis = plotPart:FindFirstChild("GridVisualization")
		or plotPart:FindFirstChild("GridVisualization", true)

	if gridVis then
		for _, part in ipairs(gridVis:GetDescendants()) do
			if part:IsA("BasePart") then
				part.Transparency = visible and 0.7 or 1
			end
		end
	end
end

-- Helper to hide ALL plot grids
local function hideAllPlotGrids()
	local plotsFolder = workspace:FindFirstChild("PlayerPlots")
		or workspace:FindFirstChild("PlayersPlots")

	if plotsFolder then
		for _, plotPart in ipairs(plotsFolder:GetChildren()) do
			PlotClient.setPlotGridVisible(plotPart, false)
		end
		print("[PlotClient] Hidden all plot grids")
	end
end

-- IMMEDIATELY hide all plot grids when module loads (before anything else)
hideAllPlotGrids()

-- Track connections for cleanup
local plotConnections = {} -- { [plotPart] = connection }
local folderConnection = nil

-- Watch for new plots being added and hide their grids
local function setupPlotGridWatcher()
	local plotsFolder = workspace:FindFirstChild("PlayerPlots")
		or workspace:FindFirstChild("PlayersPlots")

	if not plotsFolder then return end

	-- Helper to setup watching a single plot
	local function watchPlot(plotPart)
		-- Clean up existing connection if any
		if plotConnections[plotPart] then
			plotConnections[plotPart]:Disconnect()
		end

		-- Watch for GridVisualization being added
		plotConnections[plotPart] = plotPart.DescendantAdded:Connect(function(descendant)
			if descendant.Name == "GridVisualization" then
				task.wait(0.1)
				PlotClient.setPlotGridVisible(plotPart, false)
			end
		end)
	end

	-- Hide grids on any new plots added and setup watcher
	folderConnection = plotsFolder.ChildAdded:Connect(function(plotPart)
		task.wait(0.1) -- Small delay for grid to be created
		PlotClient.setPlotGridVisible(plotPart, false)
		watchPlot(plotPart)
	end)

	-- Clean up connection when plot is removed
	plotsFolder.ChildRemoved:Connect(function(plotPart)
		if plotConnections[plotPart] then
			plotConnections[plotPart]:Disconnect()
			plotConnections[plotPart] = nil
		end
	end)

	-- Watch existing plots
	for _, plotPart in ipairs(plotsFolder:GetChildren()) do
		watchPlot(plotPart)
	end
end

-- Setup watcher and do another hide after delay (in case plots load late)
setupPlotGridWatcher()
task.delay(1, hideAllPlotGrids)
task.delay(3, hideAllPlotGrids)

-- Helper to find template in Blocks folder
local function findTemplate(templateName)
	local blocksFolder = ReplicatedStorage:FindFirstChild("Blocks")
	if blocksFolder then
		for _, categoryFolder in ipairs(blocksFolder:GetChildren()) do
			if categoryFolder:IsA("Folder") then
				local template = categoryFolder:FindFirstChild(templateName)
				if template then
					return template
				end
			end
		end
	end
	return nil
end

-- Cache remote events
local ClaimPlotEvent
local LeavePlotEvent
local GetAvailablePlotsFunc
local ObjectPlacedEvent
local ObjectRemovedEvent
local PlotClearedEvent
local PlotOwnershipChangedEvent
local InitializePlotDataEvent
local BlockConfiguredEvent

--[[
	Initializes the plot client (called once)
]]
function PlotClient.initialize()
	if not BuildState.isMultiplayer then
		return
	end

	local Remotes = BuildState.Remotes

	-- Wait for remotes with timeout to avoid infinite yield
	local function waitForRemote(name, timeout)
		local remote = Remotes:FindFirstChild(name)
		if remote then return remote end

		local startTime = tick()
		while not remote and (tick() - startTime) < (timeout or 10) do
			task.wait(0.1)
			remote = Remotes:FindFirstChild(name)
		end

		if not remote then
			warn("[PlotClient] Remote not found after waiting:", name)
		end
		return remote
	end

	ClaimPlotEvent = waitForRemote("ClaimPlot")
	LeavePlotEvent = waitForRemote("LeavePlot")
	GetAvailablePlotsFunc = waitForRemote("GetAvailablePlots")
	ObjectPlacedEvent = waitForRemote("ObjectPlaced")
	ObjectRemovedEvent = waitForRemote("ObjectRemoved")
	PlotClearedEvent = waitForRemote("PlotCleared")
	PlotOwnershipChangedEvent = waitForRemote("PlotOwnershipChanged")
	InitializePlotDataEvent = waitForRemote("InitializePlotData")
	BlockConfiguredEvent = waitForRemote("BlockConfigured")

	PlotClient.setupEventHandlers()
end

--[[
	Claims a plot for building
	@param plotId - ID of the plot to claim
]]
function PlotClient.claimPlot(plotId)
	if not BuildState.isMultiplayer then
		warn("Multiplayer not available")
		return
	end

	ClaimPlotEvent:FireServer(plotId)
	print("Requesting to claim plot:", plotId)
end

--[[
	Leaves current plot
	@param skipServerEvent - If true, don't fire LeavePlotEvent (used when switching plots,
	                         since ClaimPlot already handles releasing the old plot on the server)
]]
function PlotClient.leavePlot(skipServerEvent)
	if not BuildState.isMultiplayer then
		return
	end

	if BuildState.currentPlotId then
		-- Remove wireframes and owner labels from objects on the plot we're leaving
		for objectId, object in pairs(BuildState.plotObjects) do
			local objPlotId = object:GetAttribute("PlotId")
			if objPlotId == BuildState.currentPlotId then
				BlockWireframes.removeWireframe(objectId)
				-- Also remove owner label if it exists
				local ownerLabel = object:FindFirstChild("OwnerLabel")
				if ownerLabel then
					ownerLabel:Destroy()
				end
			end
		end

		-- Hide the plot's grid before leaving
		local plotsFolder = workspace:FindFirstChild("PlayerPlots")
			or workspace:FindFirstChild("PlayersPlots")
		if plotsFolder then
			local plotPart = plotsFolder:FindFirstChild(BuildState.currentPlotId)
			PlotClient.setPlotGridVisible(plotPart, false)
		end

		-- Only fire server event if not switching plots
		-- (ClaimPlot already releases old plot on server, so we'd release the NEW plot by mistake)
		if not skipServerEvent then
			LeavePlotEvent:FireServer()
		end
		BuildState.currentPlotId = nil
		BuildState.currentPlot = nil
		BuildState.buildRegion = nil
		GridVisualizer.destroy()
		GridVisualizer.clearPreMadeGrid()
		print("Left current plot")
	end
end

--[[
	Gets list of available plots
	@return Array of plot data
]]
function PlotClient.getAvailablePlots()
	if not BuildState.isMultiplayer then
		return {}
	end

	return GetAvailablePlotsFunc:InvokeServer()
end

--[[
	Sets up multiplayer event handlers
]]
function PlotClient.setupEventHandlers()
	-- Handle object placed by server
	ObjectPlacedEvent.OnClientEvent:Connect(function(data)
		PlotClient.onObjectPlaced(data)
	end)

	-- Handle object removed by server
	ObjectRemovedEvent.OnClientEvent:Connect(function(data)
		PlotClient.onObjectRemoved(data)
	end)

	-- Handle bulk plot cleared (for slot switching)
	if PlotClearedEvent then
		PlotClearedEvent.OnClientEvent:Connect(function(data)
			PlotClient.onPlotCleared(data.plotId)
		end)
	end

	-- Handle plot ownership changes
	PlotOwnershipChangedEvent.OnClientEvent:Connect(function(plotId, ownerId, ownerName)
		PlotClient.onPlotOwnershipChanged(plotId, ownerId, ownerName)
	end)

	-- Handle initial plot data
	InitializePlotDataEvent.OnClientEvent:Connect(function(data)
		PlotClient.onInitializePlotData(data)
	end)

	-- Handle block configuration changes from other players
	BlockConfiguredEvent.OnClientEvent:Connect(function(objectId, configType, value)
		PlotClient.onBlockConfigured(objectId, configType, value)
	end)
end

--[[
	Handles object placed event from server
]]
function PlotClient.onObjectPlaced(data)
	local objectId = data.objectId
	local templateName = data.templateName
	local cframe = data.cframe
	local plotId = data.plotId
	local ownerId = data.ownerId
	local ownerName = data.ownerName

	-- Check if we already have this object tracked
	if BuildState.plotObjects[objectId] then
		return
	end

	-- Find the server-created object (it replicates automatically)
	-- Look in the plot's PlacedObjects folder
	local plotsFolder = workspace:FindFirstChild("PlayerPlots")
		or workspace:FindFirstChild("PlayersPlots")
	local plotPart = plotsFolder and plotsFolder:FindFirstChild(plotId)
	local placedFolder = plotPart and plotPart:FindFirstChild("PlacedObjects")
	local serverObject = nil

	if placedFolder then
		-- Wait briefly for replication
		for i = 1, 10 do
			for _, obj in ipairs(placedFolder:GetChildren()) do
				if obj:GetAttribute("ObjectId") == objectId then
					serverObject = obj
					break
				end
			end
			if serverObject then break end
			task.wait(0.05)
		end
	end

	-- If server object not found, create one (fallback for edge cases)
	local newObject = serverObject
	if not newObject then
		warn("[PlotClient] Server object NOT found in folder! Creating fallback for:", templateName)
		warn("[PlotClient] Looked in:", placedFolder and placedFolder:GetFullName() or "nil")

		local template = findTemplate(templateName)

		if not template then
			warn("[PlotClient] Template not found:", templateName)
			return
		end

		newObject = template:Clone()
		newObject.Name = templateName .. "_" .. objectId:sub(1, 8)
		newObject:SetAttribute("ObjectId", objectId)
		newObject:SetAttribute("PlotId", plotId)
		newObject:SetAttribute("OwnerId", ownerId)
		newObject:SetAttribute("OwnerName", ownerName)

		if newObject:IsA("Model") and newObject.PrimaryPart then
			newObject:SetPrimaryPartCFrame(cframe)
		elseif newObject:IsA("BasePart") then
			newObject.CFrame = cframe
		end

		newObject.Parent = placedFolder or workspace
		warn("[PlotClient] Created FALLBACK object - this means server didn't parent correctly!")
	else
		print("[PlotClient] Found server object:", serverObject:GetFullName())
	end

	-- Track the object (multiplayer uses plotObjects only)
	BuildState.plotObjects[objectId] = newObject

	-- Apply saved color/material if present
	if data.color then
		local BuildingConfig = require(ReplicatedStorage:WaitForChild("BuildingConfig"):WaitForChild("BuildingConfig"))
		for _, colorData in ipairs(BuildingConfig.Colors) do
			if colorData.id == data.color or colorData.name == data.color then
				-- Apply to all parts
				local function applyColor(obj)
					if obj:IsA("BasePart") then
						obj.Color = colorData.color
					end
					for _, child in ipairs(obj:GetDescendants()) do
						if child:IsA("BasePart") then
							child.Color = colorData.color
						end
					end
				end
				applyColor(newObject)
				break
			end
		end
	end

	if data.material then
		local material = Enum.Material[data.material]
		if material then
			-- Apply to all parts
			local function applyMaterial(obj)
				if obj:IsA("BasePart") then
					obj.Material = material
				end
				for _, child in ipairs(obj:GetDescendants()) do
					if child:IsA("BasePart") then
						child.Material = material
					end
				end
			end
			applyMaterial(newObject)
		end
	end

	-- Update local occupied grid from server-provided cells
	local occupiedCells = data.occupiedCells
	if occupiedCells and #occupiedCells > 0 then
		for _, cell in ipairs(occupiedCells) do
			local key = GridCore.cellKey(cell.x, cell.y, cell.z)
			BuildState.occupiedGrid[key] = newObject
		end
	end

	-- Add wireframe visualization for objects on own plot OR permitted plots
	local shouldAddWireframe = (plotId == BuildState.currentPlotId)
	if not shouldAddWireframe and PermissionClient then
		-- Check if we have build permission on this plot
		local plotOwnerId = data.ownerId
		if plotOwnerId and PermissionClient.isPlotPermitted(plotOwnerId) then
			shouldAddWireframe = true
		end
	end
	if shouldAddWireframe then
		BlockWireframes.addWireframe(newObject)
	end

	if not data.isInitialSync then
		print("Object placed:", templateName, "by", ownerName)
	end
end

--[[
	Handles object removed event from server
]]
function PlotClient.onObjectRemoved(data)
	local objectId = data.objectId
	local plotId = data.plotId

	if not objectId then
		warn("[PlotClient] ObjectRemoved received with nil objectId!")
		return
	end

	local object = BuildState.plotObjects[objectId]
	if object then
		-- Clear from occupied grid (do this even if object.Parent is nil)
		for key, occupyingObject in pairs(BuildState.occupiedGrid) do
			if occupyingObject == object then
				BuildState.occupiedGrid[key] = nil
			end
		end

		-- Remove wireframe visualization
		BlockWireframes.removeWireframe(objectId)

		-- Remove owner label if exists
		local ownerLabel = object:FindFirstChild("OwnerLabel")
		if ownerLabel then
			ownerLabel:Destroy()
		end

		-- Destroy if still exists (might already be destroyed by server replication)
		if object.Parent then
			object:Destroy()
		end

		print("[PlotClient] Object removed:", objectId, "from plot:", plotId)
	else
		-- Object not in tracking - might have been cleared already or never tracked
		-- Try to find and destroy it directly from workspace
		local plotsFolder = workspace:FindFirstChild("PlayerPlots")
			or workspace:FindFirstChild("PlayersPlots")
		if plotsFolder and plotId then
			local plotPart = plotsFolder:FindFirstChild(plotId)
			local placedFolder = plotPart and plotPart:FindFirstChild("PlacedObjects")
			if placedFolder then
				for _, obj in ipairs(placedFolder:GetChildren()) do
					if obj:GetAttribute("ObjectId") == objectId then
						BlockWireframes.removeWireframe(objectId)
						local label = obj:FindFirstChild("OwnerLabel")
						if label then label:Destroy() end
						-- Don't destroy - server already did/will
						print("[PlotClient] Found untracked object, cleaned up:", objectId)
						break
					end
				end
			end
		end
	end

	BuildState.plotObjects[objectId] = nil
end

--[[
	Handles bulk plot cleared event (for slot switching)
	Clears all tracked objects for the specified plot
]]
function PlotClient.onPlotCleared(plotId)
	if not plotId then
		warn("[PlotClient] PlotCleared received with nil plotId!")
		return
	end

	local clearedCount = 0

	-- Clear all tracked objects for this plot
	for objectId, object in pairs(BuildState.plotObjects) do
		if object and object:GetAttribute("PlotId") == plotId then
			-- Clear occupied grid cells for THIS object only
			local cellsStr = object:GetAttribute("OccupiedCells")
			if cellsStr then
				for cell in cellsStr:gmatch("[^;]+") do
					BuildState.occupiedGrid[cell] = nil
				end
			end

			-- Remove wireframe
			BlockWireframes.removeWireframe(objectId)

			-- Remove owner label if exists
			local ownerLabel = object:FindFirstChild("OwnerLabel")
			if ownerLabel then
				ownerLabel:Destroy()
			end

			-- Destroy the object if it still exists (handles client-created fallback objects)
			-- Server-created objects are already destroyed by ClearAllChildren(), but fallback
			-- objects created by the client won't be cleared by the server
			if object.Parent then
				object:Destroy()
			end

			-- Clear from tracking
			BuildState.plotObjects[objectId] = nil
			clearedCount = clearedCount + 1
		end
	end

	if clearedCount > 0 then
		print("[PlotClient] Cleared", clearedCount, "objects for plot:", plotId)
	end
end

--[[
	Handles plot ownership change event
]]
function PlotClient.onPlotOwnershipChanged(plotId, ownerId, ownerName)
	if ownerId == BuildState.player.UserId then
		print("You claimed plot:", plotId)
	elseif ownerName then
		print(ownerName, "claimed plot:", plotId)
	else
		print("Plot released:", plotId)
	end
end

--[[
	Handles initial plot data from server
]]
function PlotClient.onInitializePlotData(data)
	if data.type == "allPlots" then
		print("Received", #data.plots, "plots from server")
		return
	end

	if not data.plotId then
		return
	end

	-- Received our claimed plot data
	BuildState.currentPlotId = data.plotId

	-- Add wireframes to any objects on this plot that were synced before we claimed it
	for objectId, object in pairs(BuildState.plotObjects) do
		local objPlotId = object:GetAttribute("PlotId")
		if objPlotId == data.plotId then
			BlockWireframes.addWireframe(object)
		end
	end

	-- Use grid origin from server (check for nil, not falsiness - 0 is valid!)
	if data.gridOriginY ~= nil then
		BuildState.gridOriginX = data.gridOriginX or 0
		BuildState.gridOriginY = data.gridOriginY
		BuildState.gridOriginZ = data.gridOriginZ or 0
		print("[PlotClient] Using server grid origin - X:", BuildState.gridOriginX, "Y:", BuildState.gridOriginY, "Z:", BuildState.gridOriginZ)
	end

	-- Find and set build region
	local plotsFolder = workspace:FindFirstChild("PlayerPlots")
		or workspace:FindFirstChild("PlayersPlots")
	local plotPart = nil
	local boundsPart = nil

	if plotsFolder then
		plotPart = plotsFolder:FindFirstChild(data.plotId)
		if plotPart then
			boundsPart = plotPart
			if plotPart:IsA("Model") then
				boundsPart = plotPart:FindFirstChild("Limit")
					or plotPart:FindFirstChildWhichIsA("BasePart")
			end

			if data.gridOriginY ~= nil then
				BuildState.buildRegion = boundsPart
			else
				BuildRegion.set(plotPart)
			end
		end
	end

	-- Hide ALL plot grids first, then show only the player's
	hideAllPlotGrids()

	-- Handle grid visualization
	local preMadeGrid = plotPart and (
		plotPart:FindFirstChild("GridVisualization") or
		plotPart:FindFirstChild("GridVisualization", true)
	)
	local hasPreMadeGrid = data.hasPreMadeGrid or preMadeGrid

	if not hasPreMadeGrid and boundsPart then
		local gridOrigin = BuildState.getGridOrigin()
		local heightCells = data.cellsY or 10
		GridVisualizer.create(boundsPart, gridOrigin, heightCells)
		print("[PlotClient] Grid visualization created (runtime)", heightCells, "cells high")
	elseif preMadeGrid then
		-- Register the pre-made grid so toggle works with it
		GridVisualizer.setPreMadeGrid(preMadeGrid)
		-- Show ONLY the player's own plot grid
		PlotClient.setPlotGridVisible(plotPart, true)
		print("[PlotClient] Using pre-made grid visualization from plot")
	end

	print("Initialized plot:", data.plotId, "with", #(data.objects or {}), "existing objects")
end

--[[
	Handles block configuration changes from other players
]]
function PlotClient.onBlockConfigured(objectId, configType, value)
	-- Get the object
	local object = BuildState.plotObjects[objectId]
	if not object or not object.Parent then
		return
	end

	-- Apply the configuration
	if configType == "color" then
		-- Get color from BuildingConfig/Colors module
		local colorData = nil
		local BuildingConfig = ReplicatedStorage:FindFirstChild("BuildingConfig")
		if BuildingConfig then
			local ColorsModule = BuildingConfig:FindFirstChild("Colors")
			if ColorsModule then
				local success, Colors = pcall(function() return require(ColorsModule) end)
				if success and Colors then
					for _, color in ipairs(Colors) do
						if color.name == value or color.id == value then
							colorData = color
							break
						end
					end
				end
			end
		end

		if colorData then
			-- Apply to all parts
			local function applyColor(obj)
				if obj:IsA("BasePart") then
					obj.Color = colorData.color
				end
				for _, child in ipairs(obj:GetDescendants()) do
					if child:IsA("BasePart") then
						child.Color = colorData.color
					end
				end
			end
			applyColor(object)

			-- Set ConfigColor attribute for persistence
			object:SetAttribute("ConfigColor", value)

			print("[PlotClient] Synced color change:", colorData.name)
		end

	elseif configType == "material" then
		-- Get material enum
		local material = Enum.Material[value]
		if material then
			-- Apply to all parts
			local function applyMaterial(obj)
				if obj:IsA("BasePart") then
					obj.Material = material
				end
				for _, child in ipairs(obj:GetDescendants()) do
					if child:IsA("BasePart") then
						child.Material = material
					end
				end
			end
			applyMaterial(object)

			-- Set ConfigMaterial attribute for persistence
			object:SetAttribute("ConfigMaterial", value)

			print("[PlotClient] Synced material change:", value)
		end
	end
end

-- ============================================================================
-- DEBUG HELPERS
-- ============================================================================

--[[
	Internal: Get plot connections for debugging/monitoring
	@return plotConnections table reference
]]
function PlotClient._getConnections()
	return plotConnections
end

return PlotClient
