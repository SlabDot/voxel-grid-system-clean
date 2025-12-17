	--[[
		Placement Handler - Server Script
		Handles all placement requests from clients with validation and replication

		Features:
		- Server-side validation of placements
		- Collision detection
		- Plot ownership verification
		- Replication to all clients
		- Object tracking with unique IDs
	]]

	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local ServerStorage = game:GetService("ServerStorage")
	local HttpService = game:GetService("HttpService")

	-- Wait for modules and remotes
	local PlotManager = require(ServerStorage:WaitForChild("PlotSystem"):WaitForChild("PlotManager"))
	local GridCore = require(ReplicatedStorage:WaitForChild("GridSystem"):WaitForChild("GridCore"))
	local GridFootprint = require(ReplicatedStorage:WaitForChild("GridSystem"):WaitForChild("GridFootprint"))
	local GridSnapper = require(ReplicatedStorage:WaitForChild("GridSystem"):WaitForChild("GridSnapper"))

	-- DataManager for marking unsaved changes
	local DataManager = require(script.Parent:WaitForChild("DataManager"):WaitForChild("Main"))

	-- PlayerStatsManager for currency handling
	local PlayerStatsManager = require(script.Parent:WaitForChild("DataManager"):WaitForChild("PlayerStatsManager"))

	-- Cached Blocks config for prices (loaded once on first use)
	local CachedBlocks = nil
	local function getBlocksConfig()
		if CachedBlocks then return CachedBlocks end
		local BuildingConfig = ReplicatedStorage:FindFirstChild("BuildingConfig")
		if BuildingConfig then
			local BlocksModule = BuildingConfig:FindFirstChild("Blocks")
			if BlocksModule then
				local success, result = pcall(require, BlocksModule)
				if success then
					CachedBlocks = result
				end
			end
		end
		return CachedBlocks
	end

	-- Get block cost info from template attributes (set by footprint plugin)
	-- Returns: priceMode ("None"/"Coins"/"Amount"), coinCost, amountCost
	local function getBlockCostInfo(templateName, templateObject)
		local priceMode = "Coins"  -- Default to coins for backwards compatibility
		local coinCost = 0
		local amountCost = 0

		if templateObject then
			-- Check for new PriceMode attribute
			local mode = templateObject:GetAttribute("PriceMode")
			if mode and (mode == "None" or mode == "Coins" or mode == "Amount") then
				priceMode = mode
			end

			-- Get costs based on mode
			if priceMode == "Coins" then
				coinCost = templateObject:GetAttribute("Price") or 0
			elseif priceMode == "Amount" then
				amountCost = templateObject:GetAttribute("AmountCost") or 1
			end
		else
			-- Fallback to Blocks.lua config (old system, assumes Coins mode)
			local blocks = getBlocksConfig()
			if blocks then
				local blockConfig = blocks[templateName]
				if blockConfig and blockConfig.price then
					coinCost = blockConfig.price
				end
			end
		end

		return priceMode, coinCost, amountCost
	end

	-- Cached Colors module and lookup table (loaded once on first use)
	local CachedColors = nil
	local ColorLookup = nil  -- { [name] = colorData, [id] = colorData }

	local function getColors()
		if CachedColors then return CachedColors end
		local BuildingConfig = ReplicatedStorage:FindFirstChild("BuildingConfig")
		if BuildingConfig then
			local ColorsModule = BuildingConfig:FindFirstChild("Colors")
			if ColorsModule then
				local success, result = pcall(require, ColorsModule)
				if success then
					CachedColors = result
					-- Build lookup table for O(1) color access
					ColorLookup = {}
					for _, colorData in ipairs(result) do
						if colorData.name then
							ColorLookup[colorData.name] = colorData
						end
						if colorData.id then
							ColorLookup[colorData.id] = colorData
						end
					end
				end
			end
		end
		return CachedColors
	end

	-- Helper to get color data from name or id (O(1) lookup)
	local function getColorData(colorNameOrId)
		if not colorNameOrId then return nil end
		if not ColorLookup then getColors() end  -- Initialize if needed
		return ColorLookup and ColorLookup[colorNameOrId]
	end

	-- Helper to get color from name (uses lookup table)
	local function getColorFromName(colorName)
		local colorData = getColorData(colorName)
		return colorData and colorData.color
	end

	-- PlotPermissionManager for checking build permissions (load synchronously to ensure it's ready)
	local PlotPermissionManager = nil
	local PlotSystem = ServerStorage:WaitForChild("PlotSystem", 10)
	if PlotSystem then
		local module = PlotSystem:FindFirstChild("PlotPermissionManager")
		if module then
			PlotPermissionManager = require(module)
			print("[PlacementHandler] PlotPermissionManager loaded successfully")
		else
			warn("[PlacementHandler] PlotPermissionManager module not found!")
		end
	else
		warn("[PlacementHandler] PlotSystem folder not found!")
	end

	-- Note: PlotManager.initialize() is called by PlotAutoAssign.lua

	-- Wait for remotes to be created (or create them if they don't exist)
	local Remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not Remotes then
		Remotes = Instance.new("Folder")
		Remotes.Name = "Remotes"
		Remotes.Parent = ReplicatedStorage
	end

	-- Helper to get or create RemoteEvent
	local function getOrCreateRemoteEvent(name)
		local remote = Remotes:FindFirstChild(name)
		if not remote then
			remote = Instance.new("RemoteEvent")
			remote.Name = name
			remote.Parent = Remotes
			print("[PlacementHandler] Created missing RemoteEvent:", name)
		end
		return remote
	end

	-- Helper to get or create RemoteFunction
	local function getOrCreateRemoteFunction(name)
		local remote = Remotes:FindFirstChild(name)
		if not remote then
			remote = Instance.new("RemoteFunction")
			remote.Name = name
			remote.Parent = Remotes
			print("[PlacementHandler] Created missing RemoteFunction:", name)
		end
		return remote
	end

	local PlaceObjectEvent = getOrCreateRemoteEvent("PlaceObject")
	local RemoveObjectEvent = getOrCreateRemoteEvent("RemoveObject")
	local ObjectPlacedEvent = getOrCreateRemoteEvent("ObjectPlaced")
	local ObjectRemovedEvent = getOrCreateRemoteEvent("ObjectRemoved")
	local ClaimPlotEvent = getOrCreateRemoteEvent("ClaimPlot")
	local LeavePlotEvent = getOrCreateRemoteEvent("LeavePlot")
	local InitializePlotDataEvent = getOrCreateRemoteEvent("InitializePlotData")
	local DestroyBlockEvent = getOrCreateRemoteEvent("DestroyBlock")
	local BlockDestroyedEvent = getOrCreateRemoteEvent("BlockDestroyed")
	local ConfigureBlockEvent = getOrCreateRemoteEvent("ConfigureBlock")
	local BlockConfiguredEvent = getOrCreateRemoteEvent("BlockConfigured")
	local PlotClearedEvent = getOrCreateRemoteEvent("PlotCleared")
	local StatsUpdatedEvent = getOrCreateRemoteEvent("StatsUpdated")
	local PlacementFailedEvent = getOrCreateRemoteEvent("PlacementFailed")

	local GetAvailablePlotsFunc = getOrCreateRemoteFunction("GetAvailablePlots")
	local GetPlotObjectsFunc = getOrCreateRemoteFunction("GetPlotObjects")
	local ValidatePlacementFunc = getOrCreateRemoteFunction("ValidatePlacement")

	-- Track placed object instances by their unique ID
	local objectInstances = {} -- {objectId = Instance}

	--[[
		Checks if a player can modify (remove/configure) an object on a plot
		Player can modify if:
		1. They own the object (placed it themselves), OR
		2. They have build permission on the plot where the object is located
		@param player - Player trying to modify
		@param object - The object being modified
		@return canModify, errorMessage
	]]
	local function canPlayerModifyObject(player, object)
		local objectOwnerId = object:GetAttribute("OwnerId")
		local plotId = object:GetAttribute("PlotId")

		-- Check 1: Player owns the object
		if objectOwnerId == player.UserId then
			return true, nil
		end

		-- Check 2: Player has build permission on this plot
		if plotId then
			if not PlotPermissionManager then
				warn("[PlacementHandler] PlotPermissionManager is nil - cannot check build permission")
				return false, "Permission system not loaded"
			end

			local plot = PlotManager.getPlot(plotId)
			if plot then
				-- Try to get plot owner ID from plot.owner or plot.ownerId
				local plotOwnerId = nil
				if plot.owner and plot.owner.UserId then
					plotOwnerId = plot.owner.UserId
				elseif plot.ownerId then
					plotOwnerId = plot.ownerId
				end

				if plotOwnerId then
					local hasBuildPermission = PlotPermissionManager.canPlayerBuildOnPlot(player.UserId, plotOwnerId)
					if hasBuildPermission then
						return true, nil
					end
				else
					warn("[PlacementHandler] Could not determine plot owner for plotId:", plotId)
				end
			else
				warn("[PlacementHandler] Plot not found for plotId:", plotId)
			end
		end

		return false, "You don't have permission to modify this object"
	end

	--[[
		Gets or creates the PlacedObjects folder for a specific plot
		@param plot - Plot object with .part reference, OR plotId string for fallback
	]]
	local function getPlotObjectsFolder(plot)
		local plotPart = nil

		-- Check if plot is an object with .part, or just a string plotId
		if type(plot) == "table" then
			if plot.part then
				plotPart = plot.part
			else
				warn("[PlacementHandler] plot.part is nil!")
				return nil
			end
		elseif type(plot) == "string" then
			-- Fallback: search by plotId
			local plotsFolder = workspace:FindFirstChild("PlayerPlots")
				or workspace:FindFirstChild("PlayersPlots")
			if plotsFolder then
				plotPart = plotsFolder:FindFirstChild(plot)
			end
			if not plotPart then
				warn("[PlacementHandler] Plot not found by name:", plot)
				return nil
			end
		else
			warn("[PlacementHandler] Invalid plot parameter:", type(plot))
			return nil
		end

		if not plotPart or not plotPart.Parent then
			warn("[PlacementHandler] Invalid plotPart!")
			return nil
		end

		local folder = plotPart:FindFirstChild("PlacedObjects")
		if not folder then
			folder = Instance.new("Folder")
			folder.Name = "PlacedObjects"
			folder.Parent = plotPart
		end
		return folder
	end

	--[[
		Generates a unique ID for an object
	]]
	local function generateObjectId()
		return HttpService:GenerateGUID(false)
	end

	--[[
		Gets the template object from ReplicatedStorage/Blocks/{Category}/
		Searches through all category folders to find the template
	]]
	local function getObjectTemplate(templateName)
		local blocksFolder = ReplicatedStorage:FindFirstChild("Blocks")
		if not blocksFolder then
			warn("[PlacementHandler] Blocks folder not found in ReplicatedStorage")
			return nil
		end

		-- Search through all category folders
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
		Validates and processes a placement request
		@param player - Player making the request
		@param templateName - Name of the object template
		@param occupiedCells - Array of {x, y, z} grid cells to occupy (from client)
		@param rotation - Rotation steps (0-3)
		@return success, objectId or nil, errorMessage
	]]
	local function processPlacement(player, templateName, occupiedCells, rotation, copiedMetadata)
		-- Get object template
		local template = getObjectTemplate(templateName)
		if not template then
			return false, nil, "Invalid object template: " .. tostring(templateName)
		end

		-- Check block cost based on price mode
		local priceMode, coinCost, amountCost = getBlockCostInfo(templateName, template)

		if priceMode == "Coins" and coinCost > 0 then
			local playerCoins = PlayerStatsManager.getStat(player, "coins")
			if playerCoins < coinCost then
				return false, nil, "NOT_ENOUGH_COINS:" .. coinCost .. ":" .. playerCoins
			end
		elseif priceMode == "Amount" and amountCost > 0 then
			-- Check if player has enough of this block in inventory
			-- For now, Amount mode requires InventoryHandler integration
			-- TODO: Implement block inventory system
			return false, nil, "AMOUNT_MODE_NOT_IMPLEMENTED"
		end
		-- priceMode == "None" means free placement

		-- Validate cells were sent
		if not occupiedCells or #occupiedCells == 0 then
			return false, nil, "No occupied cells provided"
		end

		-- Use player's current position to determine which plot they're building in
		-- The player should be in/near the plot they're trying to build in
		local playerPosition = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not playerPosition then
			return false, nil, "Player character not found"
		end

		local canBuild, plotId, errorMsg = PlotManager.canBuildAt(player, playerPosition.Position)
		if not canBuild then
			return false, nil, errorMsg or "Cannot build here"
		end

		local plot = PlotManager.getPlot(plotId)
		if not plot then
			return false, nil, "Plot not found"
		end

		-- Get grid origin for this plot
		local gridOrigin = {
			X = plot.gridOriginX or 0,
			Y = plot.gridOriginY,
			Z = plot.gridOriginZ or 0,
		}

		-- Calculate bounding box of cells for position calculation
		local minX, maxX = math.huge, -math.huge
		local minY, maxY = math.huge, -math.huge
		local minZ, maxZ = math.huge, -math.huge

		for _, cell in ipairs(occupiedCells) do
			minX = math.min(minX, cell.x)
			maxX = math.max(maxX, cell.x)
			minY = math.min(minY, cell.y)
			maxY = math.max(maxY, cell.y)
			minZ = math.min(minZ, cell.z)
			maxZ = math.max(maxZ, cell.z)
		end

		-- Check if cells are available
		local cellsAvailable, conflicts = PlotManager.checkCellsAvailable(plotId, occupiedCells)
		if not cellsAvailable then
			return false, nil, "Cells are already occupied"
		end

		-- Validate position is within plot bounds
		-- Use cell centers for consistent bounds checking
		local halfGrid = GridCore.GRID_SIZE / 2
		for _, cell in ipairs(occupiedCells) do
			local cellWorldX = gridOrigin.X + cell.x * GridCore.GRID_SIZE + halfGrid
			local cellWorldY = gridOrigin.Y + cell.y * GridCore.GRID_SIZE + halfGrid
			local cellWorldZ = gridOrigin.Z + cell.z * GridCore.GRID_SIZE + halfGrid
			local worldPos = Vector3.new(cellWorldX, cellWorldY, cellWorldZ)

			if not PlotManager.isPositionInPlot(worldPos, plot) then
				warn("[PlacementHandler] Cell outside plot bounds:", cell.x, cell.y, cell.z)
				return false, nil, "Object extends outside plot bounds"
			end
		end

		-- Generate unique ID
		local objectId = generateObjectId()

		-- Create the actual object
		local newObject = template:Clone()
		newObject.Name = template.Name .. "_" .. objectId:sub(1, 8)

		-- Apply default color and material from template attributes
		local defaultColorName = template:GetAttribute("DefaultColor")
		local defaultMaterialName = template:GetAttribute("DefaultMaterial")

		if defaultColorName or defaultMaterialName then
			-- Use cached getColorFromName helper
			local defaultColor = defaultColorName and getColorFromName(defaultColorName)
			local defaultMaterial = defaultMaterialName and Enum.Material[defaultMaterialName]

			-- Apply to all BaseParts in the placed object
			if newObject:IsA("Model") then
				for _, part in ipairs(newObject:GetDescendants()) do
					if part:IsA("BasePart") then
						if defaultColor then part.Color = defaultColor end
						if defaultMaterial then part.Material = defaultMaterial end
					end
				end
			elseif newObject:IsA("BasePart") then
				if defaultColor then newObject.Color = defaultColor end
				if defaultMaterial then newObject.Material = defaultMaterial end
			end

			-- Save the default color/material as ConfigColor/ConfigMaterial for later retrieval
			if defaultColorName then
				newObject:SetAttribute("ConfigColor", defaultColorName)
			end
			if defaultMaterialName then
				newObject:SetAttribute("ConfigMaterial", defaultMaterialName)
			end
		end

		-- Apply copied metadata (from Copy mode) - this overrides template defaults
		if copiedMetadata and (copiedMetadata.color or copiedMetadata.material) then
			if copiedMetadata.color then
				-- Use cached getColorFromName helper
				local copiedColor = getColorFromName(copiedMetadata.color)
				if copiedColor then
					-- Apply to all parts
					if newObject:IsA("Model") then
						for _, part in ipairs(newObject:GetDescendants()) do
							if part:IsA("BasePart") then
								part.Color = copiedColor
							end
						end
					elseif newObject:IsA("BasePart") then
						newObject.Color = copiedColor
					end
					-- Override ConfigColor attribute
					newObject:SetAttribute("ConfigColor", copiedMetadata.color)
				end
			end

			if copiedMetadata.material then
				local material = Enum.Material[copiedMetadata.material]
				if material then
					-- Apply to all parts
					if newObject:IsA("Model") then
						for _, part in ipairs(newObject:GetDescendants()) do
							if part:IsA("BasePart") then
								part.Material = material
							end
						end
					elseif newObject:IsA("BasePart") then
						newObject.Material = material
					end
					-- Override ConfigMaterial attribute
					newObject:SetAttribute("ConfigMaterial", copiedMetadata.material)
				end
			end
		end

		-- Set attribute for tracking
		newObject:SetAttribute("ObjectId", objectId)
		newObject:SetAttribute("PlotId", plotId)
		newObject:SetAttribute("OwnerId", player.UserId)
		newObject:SetAttribute("OwnerName", player.Name)
		newObject:SetAttribute("TemplateName", templateName)
		newObject:SetAttribute("Rotation", rotation)

		-- Store occupied cells as a serialized attribute (for wireframe rendering)
		local cellsData = {}
		for i, cell in ipairs(occupiedCells) do
			table.insert(cellsData, cell.x .. "," .. cell.y .. "," .. cell.z)
		end
		newObject:SetAttribute("OccupiedCells", table.concat(cellsData, ";"))

		-- Store plot's grid origin so clients can correctly position wireframes
		newObject:SetAttribute("PlotGridOriginX", gridOrigin.X)
		newObject:SetAttribute("PlotGridOriginY", gridOrigin.Y)
		newObject:SetAttribute("PlotGridOriginZ", gridOrigin.Z)

		-- Load footprint to get dimensions
		local footprint = GridFootprint.loadFromObject(template)
		if not footprint then
			return false, nil, "Object has no footprint configuration"
		end

		-- Calculate object dimensions and offsets
		local objectSize, bottomOffset
		if newObject:IsA("Model") and newObject.PrimaryPart then
			local bbCFrame, size = newObject:GetBoundingBox()
			objectSize = size
			local bbBottom = bbCFrame.Position.Y - (size.Y / 2)
			bottomOffset = newObject.PrimaryPart.Position.Y - bbBottom
		elseif newObject:IsA("BasePart") then
			objectSize = newObject.Size
			bottomOffset = objectSize.Y / 2
		else
			local _, size = newObject:GetBoundingBox()
			objectSize = size
			bottomOffset = size.Y / 2
		end

		-- Calculate position FROM the occupied cells
		-- The cells define where the object goes - we place it so its visual center
		-- aligns with the center of the cell bounding box
		local width = maxX - minX + 1
		local height = maxY - minY + 1
		local depth = maxZ - minZ + 1

		local worldX = gridOrigin.X + (minX + width / 2) * GridCore.GRID_SIZE
		local worldZ = gridOrigin.Z + (minZ + depth / 2) * GridCore.GRID_SIZE

		-- For Y: place bottom of object on gridY * GRID_SIZE
		local bottomY = gridOrigin.Y + minY * GridCore.GRID_SIZE
		local worldY = bottomY + bottomOffset

		local position = Vector3.new(worldX, worldY, worldZ)
		local rotationAngle = math.rad(rotation * 90)
		local finalCFrame = CFrame.new(position) * CFrame.Angles(0, rotationAngle, 0)

		-- Position the object
		if newObject:IsA("Model") and newObject.PrimaryPart then
			newObject:SetPrimaryPartCFrame(finalCFrame)
		elseif newObject:IsA("BasePart") then
			newObject.CFrame = finalCFrame
		end

		-- Parent to plot's PlacedObjects folder
		local plotFolder = getPlotObjectsFolder(plot)
		if plotFolder then
			newObject.Parent = plotFolder
		else
			warn("[PlacementHandler] No plot folder! Object parented to workspace")
			newObject.Parent = workspace
		end

		-- Track the instance
		objectInstances[objectId] = newObject

		-- Record in PlotManager (with copied or default color/material)
		local finalColor = (copiedMetadata and copiedMetadata.color) or defaultColorName
		local finalMaterial = (copiedMetadata and copiedMetadata.material) or defaultMaterialName

		local objectData = {
			id = objectId,
			templateName = templateName,
			position = finalCFrame.Position,
			rotation = rotation,
			occupiedCells = occupiedCells,
			ownerId = player.UserId,
			ownerName = player.Name,
			timestamp = os.time(),
			color = finalColor,  -- Use copied or default
			material = finalMaterial,  -- Use copied or default
		}
		PlotManager.recordPlacement(plotId, objectData)

		-- Deduct cost for placement based on price mode
		local priceMode, coinCost, amountCost = getBlockCostInfo(templateName, template)

		if priceMode == "Coins" and coinCost > 0 then
			local success, newCoins = PlayerStatsManager.addCoins(player, -coinCost)
			if success then
				-- Notify client of updated stats
				local newStats = PlayerStatsManager.getStats(player)
				StatsUpdatedEvent:FireClient(player, newStats)
			end
		elseif priceMode == "Amount" and amountCost > 0 then
			-- TODO: Deduct from block inventory when implemented
		end
		-- priceMode == "None" means no cost

		-- Store price info on the placed object for refunds later
		newObject:SetAttribute("PriceMode", priceMode)
		newObject:SetAttribute("CoinCost", coinCost)
		newObject:SetAttribute("AmountCost", amountCost)

		-- Mark player as having unsaved changes
		DataManager.markUnsaved(player)

		return true, objectId, nil, finalCFrame, plotId, gridOrigin
	end

	--[[
		Processes an object removal request
		@param player - Player making the request
		@param objectId - ID of object to remove
		@return success, errorMessage
	]]
	local function processRemoval(player, objectId)
		local object = objectInstances[objectId]
		if not object or not object.Parent then
			return false, "Object not found"
		end

		-- Check if player can modify this object (owns it OR has build permission)
		local canModify, errorMsg = canPlayerModifyObject(player, object)
		if not canModify then
			return false, errorMsg
		end

		local plotId = object:GetAttribute("PlotId")

		-- Get refund info from the placed object (stored during placement)
		local priceMode = object:GetAttribute("PriceMode") or "None"
		local coinCost = object:GetAttribute("CoinCost") or 0
		local amountCost = object:GetAttribute("AmountCost") or 0

		-- Remove from PlotManager
		PlotManager.removeObjectRecord(plotId, objectId)

		-- Remove from tracking
		objectInstances[objectId] = nil

		-- Destroy the object
		object:Destroy()

		-- Refund the player based on price mode
		if priceMode == "Coins" and coinCost > 0 then
			local success = PlayerStatsManager.addCoins(player, coinCost)
			if success then
				-- Notify client of updated stats
				local newStats = PlayerStatsManager.getStats(player)
				StatsUpdatedEvent:FireClient(player, newStats)
			end
		elseif priceMode == "Amount" and amountCost > 0 then
			-- TODO: Refund to block inventory when implemented
		end

		-- Mark player as having unsaved changes
		DataManager.markUnsaved(player)

		return true, nil, plotId, coinCost  -- Return coinCost for client feedback
	end

	-- ==================== EVENT HANDLERS ====================

	-- Input validation constants
	local MAX_OCCUPIED_CELLS = 500  -- Prevent massive tables from clients
	local MAX_TEMPLATE_NAME_LENGTH = 100

	-- Handle placement requests
	PlaceObjectEvent.OnServerEvent:Connect(function(player, templateName, occupiedCells, rotation, copiedMetadata)
		-- ===== INPUT VALIDATION =====

		-- Validate templateName
		if type(templateName) ~= "string" then
			warn("[PlacementHandler] Invalid templateName type from", player.Name, ":", type(templateName))
			return
		end
		if #templateName > MAX_TEMPLATE_NAME_LENGTH then
			warn("[PlacementHandler] templateName too long from", player.Name)
			return
		end

		-- Validate occupiedCells
		if type(occupiedCells) ~= "table" then
			warn("[PlacementHandler] Invalid occupiedCells type from", player.Name, ":", type(occupiedCells))
			return
		end
		if #occupiedCells == 0 then
			warn("[PlacementHandler] Empty occupiedCells from", player.Name)
			return
		end
		if #occupiedCells > MAX_OCCUPIED_CELLS then
			warn("[PlacementHandler] Too many occupiedCells from", player.Name, ":", #occupiedCells)
			return
		end

		-- Validate each cell has valid x, y, z numbers
		for i, cell in ipairs(occupiedCells) do
			if type(cell) ~= "table" then
				warn("[PlacementHandler] Invalid cell type at index", i, "from", player.Name)
				return
			end
			if type(cell.x) ~= "number" or type(cell.y) ~= "number" or type(cell.z) ~= "number" then
				warn("[PlacementHandler] Invalid cell coordinates at index", i, "from", player.Name)
				return
			end
			-- Bounds check for reasonable grid coordinates
			if math.abs(cell.x) > 1000 or math.abs(cell.y) > 1000 or math.abs(cell.z) > 1000 then
				warn("[PlacementHandler] Cell coordinates out of bounds at index", i, "from", player.Name)
				return
			end
		end

		-- Validate rotation
		if type(rotation) ~= "number" then
			warn("[PlacementHandler] Invalid rotation type from", player.Name, ":", type(rotation))
			return
		end
		-- Normalize rotation to 0-3 range
		rotation = math.floor(rotation) % 4

		-- Validate copiedMetadata (optional)
		if copiedMetadata ~= nil and type(copiedMetadata) ~= "table" then
			warn("[PlacementHandler] Invalid copiedMetadata type from", player.Name)
			copiedMetadata = nil  -- Ignore invalid metadata
		end

		-- ===== PROCESS PLACEMENT =====
		local success, objectId, errorMsg, finalCFrame, plotId, gridOrigin = processPlacement(player, templateName, occupiedCells, rotation, copiedMetadata)

		if success then
			-- Broadcast to ALL clients (including the placer for confirmation)
			ObjectPlacedEvent:FireAllClients({
				objectId = objectId,
				templateName = templateName,
				position = finalCFrame.Position,
				cframe = finalCFrame,
				rotation = rotation,
				plotId = plotId,
				ownerId = player.UserId,
				color = nil,  -- Default, will be set when configured
				material = nil,  -- Default, will be set when configured
				ownerName = player.Name,
				occupiedCells = occupiedCells,  -- Send cells to clients (from request)
				gridOrigin = gridOrigin  -- Send plot's grid origin for correct positioning
			})
		else
			-- Notify placer of failure
			warn("[PlacementHandler] Placement failed for", player.Name, ":", errorMsg)
			-- Send failure notification to client
			PlacementFailedEvent:FireClient(player, {
				reason = errorMsg,
				templateName = templateName,
			})
		end
	end)

	-- Handle removal requests
	RemoveObjectEvent.OnServerEvent:Connect(function(player, objectId)
		local success, errorMsg, plotId, refundAmount = processRemoval(player, objectId)

		if success then
			-- Broadcast removal to all clients
			ObjectRemovedEvent:FireAllClients({
				objectId = objectId,
				plotId = plotId,
				removedBy = player.UserId,
				refundAmount = refundAmount or 0,  -- For client-side feedback animation
			})
		else
			warn("[PlacementHandler] Removal failed for", player.Name, ":", errorMsg)
		end
	end)

	-- Handle plot claiming
	ClaimPlotEvent.OnServerEvent:Connect(function(player, plotId)
		-- Get current plot BEFORE claiming (needed for cleanup when switching plots)
		local currentPlot = PlotManager.getPlayerPlot(player)

		-- Clean up old plot if switching (same logic as LeavePlotEvent)
		if currentPlot and currentPlot.id ~= plotId then
			-- Save current build before clearing
			if _G.DataManager and _G.DataManager.savePlayerData then
				_G.DataManager.savePlayerData(player)
			end

			-- Clear blocks from old plot (bulk clear fires PlotCleared event to all clients)
			if _G.PlacementHandler and _G.PlacementHandler.clearPlotObjectsBulk then
				_G.PlacementHandler.clearPlotObjectsBulk(currentPlot.id)
			end

			-- Remove plot icon from old plot
			if _G.PlotIconManager and _G.PlotIconManager.removeIcon then
				_G.PlotIconManager.removeIcon(currentPlot.id)
			end
		end

		local success, message = PlotManager.claimPlot(player, plotId)
		if success then
			-- Send plot data to the player
			local plot = PlotManager.getPlot(plotId)
			if plot then
				InitializePlotDataEvent:FireClient(player, {
					plotId = plotId,
					gridOriginX = plot.gridOriginX or 0,
					gridOriginY = plot.gridOriginY,
					gridOriginZ = plot.gridOriginZ or 0,
					cellsX = plot.cellsX,
					cellsY = plot.cellsY,
					cellsZ = plot.cellsZ,
					hasPreMadeGrid = plot.hasPreMadeGrid,
					bounds = plot.bounds,
					objects = PlotManager.getPlotObjects(plotId)
				})

				-- Create icon for new plot
				if _G.PlotIconManager and _G.PlotIconManager.createIcon then
					_G.PlotIconManager.createIcon(plot, player)
				end

				-- Reset the loadedPlayers flag so DataManager will restore the build
				if _G.DataManager and _G.DataManager.resetPlayerLoaded then
					_G.DataManager.resetPlayerLoaded(player)
				end
			end
		end
		-- PlotManager already fires PlotOwnershipChanged event
	end)

	-- Handle plot leaving
	LeavePlotEvent.OnServerEvent:Connect(function(player)
		-- Get current plot BEFORE releasing (needed for cleanup)
		local currentPlot = PlotManager.getPlayerPlot(player)

		if currentPlot then
			-- Save current build before clearing
			if _G.DataManager and _G.DataManager.savePlayerData then
				_G.DataManager.savePlayerData(player)
			end

			-- Clear blocks from old plot (bulk clear fires PlotCleared event to all clients)
			if _G.PlacementHandler and _G.PlacementHandler.clearPlotObjectsBulk then
				_G.PlacementHandler.clearPlotObjectsBulk(currentPlot.id)
			end

			-- Remove plot icon
			if _G.PlotIconManager and _G.PlotIconManager.removeIcon then
				_G.PlotIconManager.removeIcon(currentPlot.id)
			end
		end

		PlotManager.releasePlot(player)
	end)

	-- ==================== REMOTE FUNCTIONS ====================

	-- Get available plots
	GetAvailablePlotsFunc.OnServerInvoke = function(player)
		return PlotManager.getPlotStatuses()
	end

	-- Get objects on a specific plot
	GetPlotObjectsFunc.OnServerInvoke = function(player, plotId)
		return PlotManager.getPlotObjects(plotId)
	end

	-- Validate a placement (without actually placing)
	ValidatePlacementFunc.OnServerInvoke = function(player, templateName, position, rotation)
		local template = getObjectTemplate(templateName)
		if not template then
			return false, "Invalid template"
		end

		local canBuild, plotId, errorMsg = PlotManager.canBuildAt(player, position)
		if not canBuild then
			return false, errorMsg
		end

		local plot = PlotManager.getPlot(plotId)
		local footprint = GridFootprint.loadFromObject(template)
		if not footprint then
			return false, "No footprint"
		end

		local gridOrigin = {
			X = plot.gridOriginX or 0,
			Y = plot.gridOriginY,
			Z = plot.gridOriginZ or 0,
		}
		local occupiedCells = GridSnapper.getOccupiedCells(position, footprint, rotation, gridOrigin)
		local cellsAvailable = PlotManager.checkCellsAvailable(plotId, occupiedCells)

		return cellsAvailable, cellsAvailable and "Valid" or "Cells occupied"
	end

	-- ==================== PLAYER INITIALIZATION ====================

	-- When a player joins, send them all current plot statuses
	Players.PlayerAdded:Connect(function(player)
		-- Wait a moment for client to be ready
		task.wait(1)

		-- Send all plot statuses
		local statuses = PlotManager.getPlotStatuses()
		InitializePlotDataEvent:FireClient(player, {
			type = "allPlots",
			plots = statuses
		})

		-- Also send all existing placed objects
		for objectId, object in pairs(objectInstances) do
			if object and object.Parent then
				local cframe
				if object:IsA("Model") and object.PrimaryPart then
					cframe = object.PrimaryPart.CFrame
				elseif object:IsA("BasePart") then
					cframe = object.CFrame
				end

				if cframe then
					-- Parse saved occupied cells from attribute
					local occupiedCells = {}
					local cellsString = object:GetAttribute("OccupiedCells")
					if cellsString then
						for cellStr in string.gmatch(cellsString, "[^;]+") do
							local x, y, z = string.match(cellStr, "([^,]+),([^,]+),([^,]+)")
							local nx, ny, nz = tonumber(x), tonumber(y), tonumber(z)
							if nx and ny and nz then
								table.insert(occupiedCells, {x = nx, y = ny, z = nz})
							end
						end
					end

					-- Get grid origin from object attributes (for correct multiplayer positioning)
					local objGridOrigin = {
						X = object:GetAttribute("PlotGridOriginX") or 0,
						Y = object:GetAttribute("PlotGridOriginY") or 0,
						Z = object:GetAttribute("PlotGridOriginZ") or 0
					}

					ObjectPlacedEvent:FireClient(player, {
						objectId = objectId,
						templateName = object:GetAttribute("TemplateName"),
						position = cframe.Position,
						cframe = cframe,
						rotation = object:GetAttribute("Rotation") or 0,
						plotId = object:GetAttribute("PlotId"),
						ownerId = object:GetAttribute("OwnerId"),
						ownerName = object:GetAttribute("OwnerName"),
						color = object:GetAttribute("ConfigColor"),  -- Restore saved color
						material = object:GetAttribute("ConfigMaterial"),  -- Restore saved material
						occupiedCells = occupiedCells,  -- Include cells for proper sync
						gridOrigin = objGridOrigin,  -- Include grid origin for correct positioning
						isInitialSync = true
					})
				end
			end
		end
	end)

	-- ==================== BLOCK DESTRUCTION ====================

	-- Handle block destruction requests
	DestroyBlockEvent.OnServerEvent:Connect(function(player, block)
		-- Validate block exists
		if not block or not block:IsA("BasePart") or not block.Parent then
			warn("[PlacementHandler] Invalid block destruction request from", player.Name)
			return
		end

		-- Check if block can be destroyed using PlotManager
		local canDestroy, reason = PlotManager.canDestroyBlock(block)

		if not canDestroy then
			warn("[PlacementHandler] Block destruction denied:", reason)
			return
		end

		-- Additional permission check: find the parent object and verify permission
		local parentObject = block.Parent
		while parentObject and not parentObject:GetAttribute("ObjectId") do
			if parentObject == workspace then break end
			parentObject = parentObject.Parent
		end

		if parentObject and parentObject:GetAttribute("ObjectId") then
			local canModify, errorMsg = canPlayerModifyObject(player, parentObject)
			if not canModify then
				warn("[PlacementHandler] Block destruction denied:", errorMsg)
				return
			end
		end

		-- Get block info for syncing
		local blockId = block:GetFullName()
		local position = block.Position
		local color = block.Color
		local material = block.Material
		local size = block.Size

		-- Destroy the block on server
		block:Destroy()

		-- Broadcast to all clients for syncing
		BlockDestroyedEvent:FireAllClients({
			blockId = blockId,
			position = position,
			color = color,
			material = material,
			size = size,
			destroyedBy = player.UserId,
			destroyedByName = player.Name,
		})
	end)

	-- ==================== BLOCK CONFIGURATION ====================

	-- Handle block configuration requests (color/material changes)
	ConfigureBlockEvent.OnServerEvent:Connect(function(player, objectId, configType, value)
		-- Get the object
		local object = objectInstances[objectId]
		if not object or not object.Parent then
			warn("[PlacementHandler] Configure failed: Object not found", objectId)
			return
		end

		-- Check if player can modify this object (owns it OR has build permission)
		local canModify, errorMsg = canPlayerModifyObject(player, object)
		if not canModify then
			warn("[PlacementHandler] Configure denied:", errorMsg, "-", player.Name, objectId)
			return
		end

		local plotId = object:GetAttribute("PlotId")

		-- Apply the configuration based on type
		if configType == "color" then
			-- Use O(1) color lookup table
			local colorData = getColorData(value)

			if not colorData then
				warn("[PlacementHandler] Invalid color value:", value, "- not found in BuildingConfig/Colors")
				return
			end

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

			-- Store as attribute for persistence
			object:SetAttribute("ConfigColor", value)

			-- Update object data in PlotManager
			PlotManager.updateObjectConfig(plotId, objectId, "color", value)

		elseif configType == "material" then
			-- Get material enum
			local material = Enum.Material[value]
			if not material then
				warn("[PlacementHandler] Invalid material value:", value)
				return
			end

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

			-- Store as attribute for persistence
			object:SetAttribute("ConfigMaterial", value)

			-- Update object data in PlotManager
			PlotManager.updateObjectConfig(plotId, objectId, "material", value)

		else
			warn("[PlacementHandler] Unknown config type:", configType)
			return
		end

		-- Mark player as having unsaved changes
		DataManager.markUnsaved(player)

		-- Broadcast to ALL clients (including the requester) for proper attribute setting
		BlockConfiguredEvent:FireAllClients(objectId, configType, value)
	end)

	-- ==================== CLEAR PLOT FUNCTION ====================

	--[[
		Clears all objects from a specific plot
		@param plotId - ID of the plot to clear
		@return number of objects removed
	]]
	local function clearPlotObjects(plotId, player)
		local count = 0
		local totalRefund = 0

		-- Get the full plot object to access plot.part directly
		local plot = PlotManager.getPlot(plotId)
		if not plot then
			warn("[PlacementHandler] Plot not found:", plotId)
			return 0, 0
		end

		-- Get the plot's PlacedObjects folder
		local plotFolder = getPlotObjectsFolder(plot)
		if not plotFolder then
			warn("[PlacementHandler] No PlacedObjects folder found for plot:", plotId)
			PlotManager.clearPlot(plotId)
			return 0, 0
		end

		-- Get all objects in the folder
		local objects = plotFolder:GetChildren()

		-- Remove them and calculate refunds
		for _, object in ipairs(objects) do
			local objectId = object:GetAttribute("ObjectId")

			-- Get refund info
			local priceMode = object:GetAttribute("PriceMode") or "None"
			local coinCost = object:GetAttribute("CoinCost") or 0

			if priceMode == "Coins" and coinCost > 0 then
				totalRefund = totalRefund + coinCost
			end

			-- Notify clients
			ObjectRemovedEvent:FireAllClients({
				objectId = objectId,
				plotId = plotId,
			})

			-- Remove from tracking table
			if objectId and objectInstances[objectId] then
				objectInstances[objectId] = nil
			end

			object:Destroy()
			count = count + 1
		end

		-- Clear from PlotManager data
		PlotManager.clearPlot(plotId)

		-- Refund the player if provided and there's something to refund
		if player and totalRefund > 0 then
			local success = PlayerStatsManager.addCoins(player, totalRefund)
			if success then
				-- Notify client of updated stats
				local newStats = PlayerStatsManager.getStats(player)
				StatsUpdatedEvent:FireClient(player, newStats)

				-- Fire bulk refund event for client-side toast (debounced with other refunds)
				local BulkRefundEvent = Remotes:FindFirstChild("BulkRefund")
				if BulkRefundEvent then
					BulkRefundEvent:FireClient(player, {
						refundAmount = totalRefund,
						reason = "clear_all"
					})
				end
			end
		end

		return count, totalRefund
	end

	--[[
		Bulk clear all objects from a plot (efficient for slot switching)
		Uses ClearAllChildren and single PlotCleared event instead of per-object events
		@param plotId - Plot to clear
		@return number of objects cleared
	]]
	local function clearPlotObjectsBulk(plotId)
		local count = 0

		local plot = PlotManager.getPlot(plotId)
		if not plot then
			warn("[PlacementHandler] Plot not found for bulk clear:", plotId)
			return 0
		end

		local plotFolder = getPlotObjectsFolder(plot)
		if not plotFolder then
			warn("[PlacementHandler] No PlacedObjects folder for bulk clear:", plotId)
			PlotManager.clearPlot(plotId)
			return 0
		end

		-- Get count and clear tracking before destroying
		local objects = plotFolder:GetChildren()
		count = #objects

		for _, object in ipairs(objects) do
			local objectId = object:GetAttribute("ObjectId")
			if objectId and objectInstances[objectId] then
				objectInstances[objectId] = nil
			end
		end

		-- Destroy all objects at once
		plotFolder:ClearAllChildren()

		-- Clear from PlotManager data
		PlotManager.clearPlot(plotId)

		-- Single bulk event to all clients
		PlotClearedEvent:FireAllClients({ plotId = plotId })

		return count
	end

	-- Register a restored object in the tracking table
	local function registerObject(objectId, objectInstance)
		if objectId and objectInstance then
			objectInstances[objectId] = objectInstance
		end
	end

	-- Expose for SaveSlotManager and DataStoreManager
	_G.PlacementHandler = _G.PlacementHandler or {}
	_G.PlacementHandler.clearPlotObjects = clearPlotObjects
	_G.PlacementHandler.clearPlotObjectsBulk = clearPlotObjectsBulk
	_G.PlacementHandler.registerObject = registerObject

	-- ==================== PLAYER CLEANUP ====================

	-- Clean up plot when player leaves (after DataStoreManager saves their data)
	Players.PlayerRemoving:Connect(function(player)
		local plot = PlotManager.getPlayerPlot(player)
		if plot then
			-- Clear all objects on plot (broadcasts ObjectRemoved to all clients)
			clearPlotObjects(plot.id)
			-- Release plot for next player
			PlotManager.releasePlot(player)
		end
	end)

	print("[PlacementHandler] Loaded!")
