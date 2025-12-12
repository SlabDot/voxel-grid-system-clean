--[[
	DataManager - Main Data Management Module
	Coordinates DataStoreCore, PlayerStatsManager, and PlotSaveManager

	Usage:
	local DataManager = require(ServerScriptService.DataManager.Main)
	DataManager.PlayerStats.addCoins(player, 100)
	DataManager.PlotSave.saveToSlot(player, 1)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

-- Get the DataManager folder
local DataManagerFolder = script.Parent

-- Load sub-modules
local DataStoreCore = require(DataManagerFolder.DataStoreCore)
local PlayerStatsManager = require(DataManagerFolder.PlayerStatsManager)
local PlotSaveManager = require(DataManagerFolder.PlotSaveManager)
local RewardsHandler = require(DataManagerFolder.RewardsHandler)
local InventoryHandler = require(DataManagerFolder.InventoryHandler)

-- Load DataStoreMonitor
local DataStoreMonitor = nil
local function getMonitor()
	if DataStoreMonitor then return DataStoreMonitor end
	local DebugFolder = ServerStorage:FindFirstChild("Debug")
	if DebugFolder then
		local monitorModule = DebugFolder:FindFirstChild("DataStoreMonitor")
		if monitorModule then
			local success, result = pcall(require, monitorModule)
			if success then
				DataStoreMonitor = result
			end
		end
	end
	return DataStoreMonitor
end

-- Configuration
local CONFIG = {
	AUTO_SAVE_INTERVAL = 300, -- Save every 5 minutes
	DEBOUNCE_INTERVAL = 10,   -- Minimum seconds between marking unsaved
}

-- Wait for dependencies
local PlotManager = nil
local Remotes = nil
local ObjectPlacedEvent = nil

-- Track which players have unsaved changes
local unsavedChanges = {}

-- Track debouncing for markUnsaved
local lastMarkedTime = {}

-- Track which players have been loaded
local loadedPlayers = {}

local DataManager = {}

-- Expose sub-modules
DataManager.Core = DataStoreCore
DataManager.PlayerStats = PlayerStatsManager
DataManager.PlotSave = PlotSaveManager
DataManager.Rewards = RewardsHandler
DataManager.Inventory = InventoryHandler

-- ============================================================================
-- INITIALIZATION
-- ============================================================================

function DataManager.init()
	-- Wait for remotes
	Remotes = ReplicatedStorage:WaitForChild("Remotes")
	ObjectPlacedEvent = Remotes:WaitForChild("ObjectPlaced")

	-- Initialize PlotSaveManager
	PlotSaveManager.init()
	PlotManager = require(ServerStorage:WaitForChild("PlotSystem"):WaitForChild("PlotManager"))

	-- Initialize DataStoreMonitor
	local monitor = getMonitor()
	if monitor then
		monitor.initialize()
		print("[DataManager] DataStoreMonitor initialized!")

		-- Register memory trackers for leak detection
		monitor.registerMemoryTracker("DataCache", function()
			-- Count entries in DataStoreCore's cache
			local count = 0
			local cacheRef = DataStoreCore._getCache and DataStoreCore._getCache()
			if cacheRef then
				for _ in pairs(cacheRef) do count = count + 1 end
			end
			return count
		end)

		monitor.registerMemoryTracker("LoadedPlayers", function()
			local count = 0
			for _ in pairs(loadedPlayers) do count = count + 1 end
			return count
		end)

		monitor.registerMemoryTracker("UnsavedChanges", function()
			local count = 0
			for _ in pairs(unsavedChanges) do count = count + 1 end
			return count
		end)

		monitor.registerMemoryTracker("PlotObjects", function()
			if PlotManager and PlotManager._getPlotObjects then
				local count = 0
				local plotObjs = PlotManager._getPlotObjects()
				if plotObjs then
					for _ in pairs(plotObjs) do count = count + 1 end
				end
				return count
			end
			return 0
		end)

		-- Set up debug listener toggle
		local DebugToggleListener = Remotes:FindFirstChild("DebugToggleListener")
		if DebugToggleListener then
			DebugToggleListener.OnServerEvent:Connect(function(player, enable)
				-- Only allow game owner/admin to use debug panel
				if player.UserId == game.CreatorId or game.CreatorType == Enum.CreatorType.User then
					if enable then
						monitor.addListener(player)
						print("[DataManager] Added debug listener:", player.Name)
					else
						monitor.removeListener(player)
						print("[DataManager] Removed debug listener:", player.Name)
					end
				end
			end)
		end
	end

	-- Initialize LeaderboardManager
	local ServerScriptService = game:GetService("ServerScriptService")
	local LeaderboardManager = ServerScriptService:FindFirstChild("LeaderboardManager")
	if LeaderboardManager then
		require(LeaderboardManager)
		print("[DataManager] LeaderboardManager loaded!")
	end

	-- Initialize RewardsHandler
	RewardsHandler.init()

	-- Initialize InventoryHandler
	InventoryHandler.init()

	-- Initialize PurchaseHandler
	local PurchaseHandler = ServerScriptService:FindFirstChild("PurchaseHandler")
	if PurchaseHandler then
		require(PurchaseHandler).init()
		print("[DataManager] PurchaseHandler initialized!")
	end

	-- Set up PromptRobuxPurchase remote handler
	local PromptRobuxPurchase = Remotes:FindFirstChild("PromptRobuxPurchase")
	if PromptRobuxPurchase then
		PromptRobuxPurchase.OnServerInvoke = function(player, productId)
			local purchaseHandler = ServerScriptService:FindFirstChild("PurchaseHandler")
			if purchaseHandler then
				return require(purchaseHandler).promptPurchase(player, productId)
			end
			return false, "Purchase handler not ready"
		end
	end

	print("[DataManager] Initialized!")
end

-- ============================================================================
-- RESTORE BUILD
-- ============================================================================

--[[
	Restores a player's build on their plot
	@param player - Player whose build to restore
	@param data - Saved data with objects array
]]
function DataManager.restorePlayerBuild(player, data)
	if not data or not data.objects or #data.objects == 0 then
		return
	end

	local plot = PlotManager.getPlayerPlot(player)
	if not plot then
		warn("[DataManager] Cannot restore build - player has no plot")
		return
	end

	local objects = PlotSaveManager.deserializeObjects(data.objects, plot)
	local blocksFolder = ReplicatedStorage:FindFirstChild("Blocks")

	-- Get the plot-specific PlacedObjects folder
	local plotPart = plot.part
	if not plotPart then
		warn("[DataManager] Cannot restore build - plot.part is nil")
		return
	end

	local placedFolder = plotPart:FindFirstChild("PlacedObjects")
	if not placedFolder then
		placedFolder = Instance.new("Folder")
		placedFolder.Name = "PlacedObjects"
		placedFolder.Parent = plotPart
		print("[DataManager] Created PlacedObjects folder in:", plotPart:GetFullName())
	end

	print("[DataManager] Using PlacedObjects folder:", placedFolder:GetFullName())

	if not blocksFolder then
		warn("[DataManager] Blocks folder not found in ReplicatedStorage")
		return
	end

	local GridFootprint = require(ReplicatedStorage:WaitForChild("GridSystem"):WaitForChild("GridFootprint"))
	local GridSnapper = require(ReplicatedStorage:WaitForChild("GridSystem"):WaitForChild("GridSnapper"))
	local HttpService = game:GetService("HttpService")

	local function findTemplate(templateName)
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

	local restoredCount = 0

	for _, objData in ipairs(objects) do
		local template = findTemplate(objData.templateName)
		if template then
			local objectId = HttpService:GenerateGUID(false)
			local newObject = template:Clone()
			newObject.Name = objData.templateName .. "_" .. objectId:sub(1, 8)
			newObject:SetAttribute("ObjectId", objectId)
			newObject:SetAttribute("PlotId", plot.id)
			newObject:SetAttribute("OwnerId", player.UserId)
			newObject:SetAttribute("OwnerName", player.Name)
			newObject:SetAttribute("TemplateName", objData.templateName)
			newObject:SetAttribute("Rotation", objData.rotation)

			-- Restore color and material
			if objData.color or objData.material then
				local function getColorFromName(colorName)
					if not colorName then return nil end
					local BuildingConfig = ReplicatedStorage:FindFirstChild("BuildingConfig")
					if BuildingConfig then
						local ColorsModule = BuildingConfig:FindFirstChild("Colors")
						if ColorsModule then
							local success, Colors = pcall(function() return require(ColorsModule) end)
							if success and Colors then
								for _, colorData in ipairs(Colors) do
									if colorData.name == colorName or colorData.id == colorName then
										return colorData.color
									end
								end
							end
						end
					end
					return nil
				end

				local restoredColor = objData.color and getColorFromName(objData.color)
				local restoredMaterial = objData.material and Enum.Material[objData.material]

				if newObject:IsA("Model") then
					for _, part in ipairs(newObject:GetDescendants()) do
						if part:IsA("BasePart") then
							if restoredColor then part.Color = restoredColor end
							if restoredMaterial then part.Material = restoredMaterial end
						end
					end
				elseif newObject:IsA("BasePart") then
					if restoredColor then newObject.Color = restoredColor end
					if restoredMaterial then newObject.Material = restoredMaterial end
				end

				if objData.color then
					newObject:SetAttribute("ConfigColor", objData.color)
				end
				if objData.material then
					newObject:SetAttribute("ConfigMaterial", objData.material)
				end
			end

			local footprint = GridFootprint.loadFromObject(template)
			if footprint then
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

				local gridOrigin = {
					X = plot.gridOriginX or 0,
					Y = plot.gridOriginY,
					Z = plot.gridOriginZ or 0,
				}

				local finalCFrame = GridSnapper.snapObjectWithFootprint(
					objData.position,
					footprint,
					objData.rotation,
					gridOrigin,
					objectSize,
					bottomOffset
				)

				if newObject:IsA("Model") and newObject.PrimaryPart then
					newObject:SetPrimaryPartCFrame(finalCFrame)
				elseif newObject:IsA("BasePart") then
					newObject.CFrame = finalCFrame
				end

				newObject.Parent = placedFolder or workspace

				-- Register in PlacementHandler
				if _G.PlacementHandler and _G.PlacementHandler.registerObject then
					_G.PlacementHandler.registerObject(objectId, newObject)
				end

				local occupiedCells = GridSnapper.getOccupiedCells(
					finalCFrame.Position,
					footprint,
					objData.rotation,
					gridOrigin
				)

				local cellsData = {}
				for _, cell in ipairs(occupiedCells) do
					table.insert(cellsData, cell.x .. "," .. cell.y .. "," .. cell.z)
				end
				newObject:SetAttribute("OccupiedCells", table.concat(cellsData, ";"))

				PlotManager.recordPlacement(plot.id, {
					id = objectId,
					templateName = objData.templateName,
					position = finalCFrame.Position,
					rotation = objData.rotation,
					occupiedCells = occupiedCells,
					ownerId = player.UserId,
					ownerName = player.Name,
					timestamp = os.time(),
					color = objData.color,
					material = objData.material
				})

				ObjectPlacedEvent:FireAllClients({
					objectId = objectId,
					templateName = objData.templateName,
					position = finalCFrame.Position,
					cframe = finalCFrame,
					rotation = objData.rotation,
					plotId = plot.id,
					ownerId = player.UserId,
					ownerName = player.Name,
					isInitialSync = true
				})

				restoredCount = restoredCount + 1
			end
		else
			warn("[DataManager] Template not found:", objData.templateName)
		end
	end

	print("[DataManager] Restored", restoredCount, "objects for", player.Name)
end

-- ============================================================================
-- AUTO-SAVE SYSTEM
-- ============================================================================

function DataManager.markUnsaved(player)
	local userId = player.UserId
	local now = os.time()

	-- Debounce: Only mark if enough time has passed since last mark
	if lastMarkedTime[userId] and (now - lastMarkedTime[userId]) < CONFIG.DEBOUNCE_INTERVAL then
		-- Already marked recently, skip
		return
	end

	lastMarkedTime[userId] = now
	unsavedChanges[userId] = true
end

function DataManager.savePlayerData(player)
	return PlotSaveManager.saveCurrentBuild(player)
end

-- Reset the loaded flag so the player's build will be restored to their new plot
function DataManager.resetPlayerLoaded(player)
	if player then
		loadedPlayers[player.UserId] = nil
		print("[DataManager] Reset loaded flag for", player.Name, "- build will restore to new plot")
	end
end

-- Auto-save loop
task.spawn(function()
	while true do
		task.wait(CONFIG.AUTO_SAVE_INTERVAL)

		for userId, _ in pairs(unsavedChanges) do
			local player = Players:GetPlayerByUserId(userId)
			if player then
				DataManager.savePlayerData(player)
				unsavedChanges[userId] = nil
			else
				unsavedChanges[userId] = nil
			end
		end
	end
end)

-- ============================================================================
-- PLAYER LOAD/JOIN
-- ============================================================================

-- Load player data when they claim a plot
task.spawn(function()
	-- Wait for initialization
	task.wait(2)
	DataManager.init()

	while true do
		task.wait(2)

		for _, player in ipairs(Players:GetPlayers()) do
			if not loadedPlayers[player.UserId] then
				local plot = PlotManager.getPlayerPlot(player)
				if plot then
					loadedPlayers[player.UserId] = true

					local success, data = DataStoreCore.loadPlayerData(player)
					if success and data then
						task.wait(1)

						data = PlotSaveManager.migrateData(data)
						local activeSlot = data.activeSlot or 1

						if data.version >= 2 and data.slots and data.slots[activeSlot] then
							local slotData = data.slots[activeSlot]
							print("[DataManager] Loading from active slot", activeSlot, "for", player.Name)
							DataManager.restorePlayerBuild(player, {
								objects = slotData.objects,
								plotId = plot.id
							})
						elseif data.currentBuild then
							DataManager.restorePlayerBuild(player, data.currentBuild)
						elseif data.objects then
							DataManager.restorePlayerBuild(player, data)
						end
					end
				end
			end
		end
	end
end)

-- Save when player leaves
Players.PlayerRemoving:Connect(function(player)
	DataManager.savePlayerData(player)
	loadedPlayers[player.UserId] = nil
	lastMarkedTime[player.UserId] = nil
	unsavedChanges[player.UserId] = nil
end)

-- Save all on server shutdown
game:BindToClose(function()
	print("[DataManager] Server shutting down, saving all player data...")

	local saveTasks = {}
	for _, player in ipairs(Players:GetPlayers()) do
		table.insert(saveTasks, task.spawn(function()
			DataManager.savePlayerData(player)
		end))
	end

	task.wait(math.min(30, #saveTasks * 2))
	print("[DataManager] Shutdown save complete")
end)

-- ============================================================================
-- LEGACY COMPATIBILITY
-- ============================================================================

-- Expose via _G for backwards compatibility
_G.DataManager = DataManager

print("[DataManager] Loaded!")
print("[DataManager] DataStore", DataStoreCore.isEnabled() and "enabled" or "DISABLED")

return DataManager
