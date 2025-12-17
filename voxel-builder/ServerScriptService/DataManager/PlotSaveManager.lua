--[[
	PlotSaveManager - Manages Plot Save Slots
	Handles save/load/delete/rename for build slots
	(Refactored from SaveSlotManager.lua)
]]

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataManagerFolder = script.Parent
local DataStoreCore = require(DataManagerFolder.DataStoreCore)

local CONFIG = {
	MAX_SLOTS = 3,
	FREE_SLOTS = 2,  -- Slots 1-2 are free, slot 3 costs Robux
	MAX_OBJECTS_PER_PLOT = 500,
}

-- Will be set after dependencies load
local PlotManager = nil

-- Cache for slot 3 access (reduces DataStore calls)
-- { [userId] = true/false } - nil means not yet checked
local slot3AccessCache = {}

local PlotSaveManager = {}

-- ============================================================================
-- INITIALIZATION
-- ============================================================================

function PlotSaveManager.init()
	PlotManager = require(ServerStorage:WaitForChild("PlotSystem"):WaitForChild("PlotManager"))

	-- Clean up cache when players leave
	Players.PlayerRemoving:Connect(function(player)
		slot3AccessCache[player.UserId] = nil
	end)

	print("[PlotSaveManager] Initialized!")
end

-- ============================================================================
-- SERIALIZATION
-- ============================================================================

local GRID_SIZE = 4  -- Must match GridCore.GRID_SIZE

-- Serialize objects using grid cell coordinates (not world positions)
-- This allows builds to be loaded on any plot
function PlotSaveManager.serializeObjects(objects, plot)
	local serialized = {}

	-- Get plot's grid origin for converting world to grid coords
	local gridOriginX = plot and plot.gridOriginX or 0
	local gridOriginY = plot and plot.gridOriginY or 0
	local gridOriginZ = plot and plot.gridOriginZ or 0

	for i, obj in ipairs(objects) do
		if i > CONFIG.MAX_OBJECTS_PER_PLOT then
			warn("[PlotSaveManager] Object limit reached, truncating save data")
			break
		end

		-- Convert world position to grid cell coordinates
		local gridX = math.floor((obj.position.X - gridOriginX) / GRID_SIZE)
		local gridY = math.floor((obj.position.Y - gridOriginY) / GRID_SIZE)
		local gridZ = math.floor((obj.position.Z - gridOriginZ) / GRID_SIZE)

		local data = {
			t = obj.templateName,
			gx = gridX,  -- Grid cell X (integer)
			gy = gridY,  -- Grid cell Y (integer)
			gz = gridZ,  -- Grid cell Z (integer)
			r = obj.rotation or 0,
		}

		if obj.color then
			data.c = obj.color
		end
		if obj.material then
			data.m = obj.material
		end

		table.insert(serialized, data)
	end

	return serialized
end

-- Deserialize objects, converting grid cells to world positions for a specific plot
-- Includes validation to handle corrupted save data gracefully
function PlotSaveManager.deserializeObjects(serialized, plot)
	local objects = {}

	-- Validate input is a table
	if type(serialized) ~= "table" then
		warn("[PlotSaveManager] deserializeObjects: serialized is not a table")
		return objects
	end

	-- Get plot's grid origin for converting grid to world coords
	local gridOriginX = plot and plot.gridOriginX or 0
	local gridOriginY = plot and plot.gridOriginY or 0
	local gridOriginZ = plot and plot.gridOriginZ or 0

	for i, obj in ipairs(serialized) do
		-- Validate obj is a table
		if type(obj) ~= "table" then
			warn("[PlotSaveManager] Skipping invalid object at index", i, "- not a table")
			continue
		end

		-- Validate template name exists
		if type(obj.t) ~= "string" or obj.t == "" then
			warn("[PlotSaveManager] Skipping object at index", i, "- missing template name")
			continue
		end

		-- Handle both old format (px/py/pz) and new format (gx/gy/gz)
		local position
		if obj.gx ~= nil then
			-- New format: grid cell coordinates - validate they're numbers
			if type(obj.gx) ~= "number" or type(obj.gy) ~= "number" or type(obj.gz) ~= "number" then
				warn("[PlotSaveManager] Skipping object at index", i, "- invalid grid coordinates")
				continue
			end
			-- Don't add centering offset - GridSnapper will center based on footprint
			local worldX = gridOriginX + obj.gx * GRID_SIZE
			local worldY = gridOriginY + obj.gy * GRID_SIZE
			local worldZ = gridOriginZ + obj.gz * GRID_SIZE
			position = Vector3.new(worldX, worldY, worldZ)
		else
			-- Old format: world position (for backwards compatibility)
			if type(obj.px) ~= "number" or type(obj.py) ~= "number" or type(obj.pz) ~= "number" then
				warn("[PlotSaveManager] Skipping object at index", i, "- invalid world coordinates")
				continue
			end
			position = Vector3.new(obj.px, obj.py, obj.pz)
		end

		table.insert(objects, {
			templateName = obj.t,
			position = position,
			rotation = type(obj.r) == "number" and obj.r or 0,
			color = type(obj.c) == "string" and obj.c or nil,
			material = type(obj.m) == "string" and obj.m or nil,
		})
	end

	return objects
end

-- ============================================================================
-- SLOT ACCESS
-- ============================================================================

function PlotSaveManager.canAccessSlot(player, slotIndex)
	if slotIndex <= CONFIG.FREE_SLOTS then
		return true
	end

	if slotIndex == 3 then
		local userId = player.UserId

		-- Check cache first (includes both true and false results)
		if slot3AccessCache[userId] ~= nil then
			return slot3AccessCache[userId]
		end

		-- Check player attribute (fast, no DataStore call)
		if player:GetAttribute("HasSlot3") == true then
			slot3AccessCache[userId] = true
			return true
		end

		-- Load from DataStore (expensive, but cached after first call)
		local success, data = DataStoreCore.loadPlayerData(player)
		if success and data and data.hasSlot3 then
			slot3AccessCache[userId] = true
			return true
		end

		-- Cache the negative result to avoid repeated DataStore calls
		slot3AccessCache[userId] = false
		return false
	end

	return false
end

-- Invalidate slot 3 cache for a player (call after purchase)
function PlotSaveManager.invalidateSlot3Cache(player)
	if player then
		slot3AccessCache[player.UserId] = nil
	end
end

function PlotSaveManager.purchaseSlot3(player)
	if PlotSaveManager.canAccessSlot(player, 3) then
		return false, "Already purchased"
	end

	print("[PlotSaveManager] FAKE PURCHASE: Slot 3 for", player.Name)

	local success, data = DataStoreCore.loadPlayerData(player)
	if not success or not data then
		data = PlotSaveManager.migrateData(nil)
	end

	data.hasSlot3 = true

	local saveSuccess, saveErr = DataStoreCore.savePlayerData(player, data)
	if saveSuccess then
		-- Update cache immediately after successful purchase
		slot3AccessCache[player.UserId] = true
		print("[PlotSaveManager] Slot 3 purchase saved for", player.Name)
		return true
	else
		return false, saveErr
	end
end

-- ============================================================================
-- DATA MIGRATION
-- ============================================================================

function PlotSaveManager.migrateData(data)
	-- Default inventory structure for new players
	local defaultInventory = {
		owned = {},      -- { [itemId] = count }
		toolbar = {},    -- { [slotIndex] = itemId } for slots 4-9
		character = {},  -- { hat = itemId, accessory = itemId }
	}

	if not data then
		return {
			version = 6,
			slots = {},
			activeSlot = 1,
			stats = { coins = 0, diamonds = 0, likes = 0, wins = 0 },
			plotPermissions = {},
			rewards = {
				dailyStreak = 0,
				lastDailyClaim = 0,
				totalPlaytime = 0,
				claimedPlaytimeRewards = {},
				spins = 3, -- Starting spins for new players
				lastFreeSpin = 0,
			},
			inventory = defaultInventory,
		}
	end

	-- Already v6
	if data.version == 6 then
		return data
	end

	-- Migrate v5 to v6 (add inventory)
	if data.version == 5 then
		data.version = 6
		if not data.inventory then
			data.inventory = defaultInventory
		end
		return data
	end

	-- Migrate v4 to v6 (add rewards tracking + inventory)
	if data.version == 4 then
		data.version = 6
		if not data.rewards then
			data.rewards = {
				dailyStreak = 0,
				lastDailyClaim = 0,
				totalPlaytime = 0,
				claimedPlaytimeRewards = {},
				spins = 3,
				lastFreeSpin = 0,
			}
		end
		if not data.inventory then
			data.inventory = defaultInventory
		end
		return data
	end

	-- Migrate v3 to v6 (add plotPermissions + rewards + inventory)
	if data.version == 3 then
		data.version = 6
		if not data.plotPermissions then
			data.plotPermissions = {}
		end
		if not data.rewards then
			data.rewards = {
				dailyStreak = 0,
				lastDailyClaim = 0,
				totalPlaytime = 0,
				claimedPlaytimeRewards = {},
				spins = 3,
				lastFreeSpin = 0,
			}
		end
		if not data.inventory then
			data.inventory = defaultInventory
		end
		return data
	end

	-- Migrate v2 to v6 (add stats, plotPermissions, rewards, inventory)
	if data.version == 2 then
		data.version = 6
		if not data.stats then
			data.stats = { coins = 0, diamonds = 0, likes = 0, wins = 0 }
		end
		if not data.plotPermissions then
			data.plotPermissions = {}
		end
		if not data.rewards then
			data.rewards = {
				dailyStreak = 0,
				lastDailyClaim = 0,
				totalPlaytime = 0,
				claimedPlaytimeRewards = {},
				spins = 3,
				lastFreeSpin = 0,
			}
		end
		if not data.inventory then
			data.inventory = defaultInventory
		end
		return data
	end

	-- Migrate v1 to v6
	local migrated = {
		version = 6,
		slots = {},
		activeSlot = 1,
		stats = { coins = 0, diamonds = 0, likes = 0, wins = 0 },
		plotPermissions = {},
		rewards = {
			dailyStreak = 0,
			lastDailyClaim = 0,
			totalPlaytime = 0,
			claimedPlaytimeRewards = {},
			spins = 3,
			lastFreeSpin = 0,
		},
		inventory = defaultInventory,
	}

	if data.objects then
		migrated.currentBuild = {
			plotId = data.plotId,
			objects = data.objects,
			savedAt = data.savedAt or os.time(),
		}
	end

	return migrated
end

-- ============================================================================
-- SLOT INFO
-- ============================================================================

function PlotSaveManager.getSlotInfo(player)
	local success, data = DataStoreCore.loadPlayerData(player)

	if not success or not data then
		local emptySlots = {}
		for i = 1, CONFIG.MAX_SLOTS do
			emptySlots[i] = {
				isEmpty = true,
				isPremium = i > CONFIG.FREE_SLOTS,
				isLocked = not PlotSaveManager.canAccessSlot(player, i),
			}
		end
		return { slots = emptySlots, currentBuild = nil, activeSlot = 1 }
	end

	data = PlotSaveManager.migrateData(data)

	local slotInfo = {}
	for i = 1, CONFIG.MAX_SLOTS do
		local slot = data.slots and data.slots[i]
		if slot and slot.objects and #slot.objects > 0 then
			slotInfo[i] = {
				name = slot.name or ("Slot " .. i),
				objectCount = slot.objectCount or #slot.objects,
				savedAt = slot.savedAt,
				isPremium = i > CONFIG.FREE_SLOTS,
				isLocked = not PlotSaveManager.canAccessSlot(player, i),
				isEmpty = false,
			}
		else
			slotInfo[i] = {
				isEmpty = true,
				isPremium = i > CONFIG.FREE_SLOTS,
				isLocked = not PlotSaveManager.canAccessSlot(player, i),
			}
		end
	end

	local currentBuildInfo = nil
	if data.currentBuild and data.currentBuild.objects and #data.currentBuild.objects > 0 then
		currentBuildInfo = {
			objectCount = #data.currentBuild.objects,
			savedAt = data.currentBuild.savedAt,
		}
	end

	return {
		slots = slotInfo,
		currentBuild = currentBuildInfo,
		activeSlot = data.activeSlot or 1,
	}
end

function PlotSaveManager.getActiveSlot(player)
	local success, data = DataStoreCore.loadPlayerData(player)
	if not success or not data then
		return 1
	end
	return data.activeSlot or 1
end

function PlotSaveManager.setActiveSlot(player, slotIndex)
	-- Type validation
	if type(slotIndex) ~= "number" then
		return false, "Invalid slot index type"
	end
	slotIndex = math.floor(slotIndex)  -- Ensure integer

	if slotIndex < 1 or slotIndex > CONFIG.MAX_SLOTS then
		return false, "Invalid slot index"
	end

	if not PlotSaveManager.canAccessSlot(player, slotIndex) then
		return false, "Slot requires premium"
	end

	local success, data = DataStoreCore.loadPlayerData(player)
	if not success or not data then
		data = PlotSaveManager.migrateData(nil)
	end

	data = PlotSaveManager.migrateData(data)
	data.activeSlot = slotIndex

	local saveSuccess, saveErr = DataStoreCore.savePlayerData(player, data)
	if saveSuccess then
		print("[PlotSaveManager] Set active slot to", slotIndex, "for", player.Name)
		return true
	else
		return false, saveErr
	end
end

-- ============================================================================
-- SAVE TO SLOT
-- ============================================================================

function PlotSaveManager.saveToSlot(player, slotIndex, name)
	-- Type validation
	if type(slotIndex) ~= "number" then
		return false, "Invalid slot index type"
	end
	slotIndex = math.floor(slotIndex)  -- Ensure integer

	if slotIndex < 1 or slotIndex > CONFIG.MAX_SLOTS then
		return false, "Invalid slot index"
	end

	-- Validate name if provided
	if name ~= nil and type(name) ~= "string" then
		return false, "Invalid slot name type"
	end

	if not PlotSaveManager.canAccessSlot(player, slotIndex) then
		return false, "Slot requires premium"
	end

	if not PlotManager then
		PlotSaveManager.init()
	end

	local plot = PlotManager.getPlayerPlot(player)
	if not plot then
		return false, "No plot found"
	end

	local objects = PlotManager.getPlotObjects(plot.id)
	-- Allow saving empty builds (0 objects is valid - creates an empty slot)

	local serialized = PlotSaveManager.serializeObjects(objects, plot)

	local success, data = DataStoreCore.loadPlayerData(player)
	if not success or not data then
		data = PlotSaveManager.migrateData(nil)
	end

	data = PlotSaveManager.migrateData(data)
	data.slots = data.slots or {}

	local existingName = data.slots[slotIndex] and data.slots[slotIndex].name
	local slotName = name or existingName or ("Build " .. os.date("%m/%d"))

	data.slots[slotIndex] = {
		name = slotName,
		objects = serialized,
		objectCount = #objects,
		savedAt = os.time(),
	}

	local saveSuccess, saveErr = DataStoreCore.savePlayerData(player, data)
	if saveSuccess then
		print("[PlotSaveManager] Saved", #objects, "objects to slot", slotIndex, "for", player.Name)
		return true
	else
		return false, saveErr or "Save failed"
	end
end

-- ============================================================================
-- LOAD FROM SLOT
-- ============================================================================

function PlotSaveManager.loadFromSlot(player, slotIndex)
	-- Type validation
	if type(slotIndex) ~= "number" then
		return false, "Invalid slot index type"
	end
	slotIndex = math.floor(slotIndex)  -- Ensure integer

	if slotIndex < 1 or slotIndex > CONFIG.MAX_SLOTS then
		return false, "Invalid slot index"
	end

	if not PlotSaveManager.canAccessSlot(player, slotIndex) then
		return false, "Slot requires premium"
	end

	local success, data = DataStoreCore.loadPlayerData(player)
	if not success then
		return false, "Failed to load data"
	end

	data = PlotSaveManager.migrateData(data)

	-- Check if slot exists (but allow empty objects array)
	if not data.slots or not data.slots[slotIndex] then
		return false, "Slot is empty"
	end

	local slot = data.slots[slotIndex]
	local slotObjects = slot.objects or {}  -- Empty array is valid

	if not PlotManager then
		PlotSaveManager.init()
	end

	-- Get player's plot (with retry for race condition when switching physical plots)
	local plot = PlotManager.getPlayerPlot(player)
	if not plot then
		-- Retry once after short wait (handles race condition when player switches plots)
		task.wait(0.5)
		plot = PlotManager.getPlayerPlot(player)
	end
	if not plot then
		return false, "No plot found - please claim a plot first"
	end

	-- Clear current plot (NO refunds - blocks are being replaced with saved ones, not truly deleted)
	if _G.PlacementHandler and _G.PlacementHandler.clearPlotObjectsBulk then
		_G.PlacementHandler.clearPlotObjectsBulk(plot.id)
	elseif _G.PlacementHandler and _G.PlacementHandler.clearPlotObjects then
		_G.PlacementHandler.clearPlotObjects(plot.id)  -- No player = no refund
	else
		PlotManager.clearPlot(plot.id)
	end

	-- Use DataManager to restore (will be set up in init.lua)
	-- Only restore if there are objects (empty slot just clears the plot)
	if #slotObjects > 0 and _G.DataManager and _G.DataManager.restorePlayerBuild then
		_G.DataManager.restorePlayerBuild(player, {
			objects = slotObjects,
			plotId = plot.id,
		})
	end

	print("[PlotSaveManager] Loaded slot", slotIndex, "for", player.Name)
	return true
end

-- ============================================================================
-- DELETE SLOT
-- ============================================================================

function PlotSaveManager.deleteSlot(player, slotIndex)
	-- Type validation
	if type(slotIndex) ~= "number" then
		return false, "Invalid slot index type"
	end
	slotIndex = math.floor(slotIndex)  -- Ensure integer

	if slotIndex < 1 or slotIndex > CONFIG.MAX_SLOTS then
		return false, "Invalid slot index"
	end

	local success, data = DataStoreCore.loadPlayerData(player)
	if not success or not data then
		return false, "No data found"
	end

	data = PlotSaveManager.migrateData(data)

	if not data.slots or not data.slots[slotIndex] then
		return false, "Slot is empty"
	end

	data.slots[slotIndex] = nil

	local saveSuccess, saveErr = DataStoreCore.savePlayerData(player, data)
	if saveSuccess then
		print("[PlotSaveManager] Deleted slot", slotIndex, "for", player.Name)
		return true
	else
		return false, saveErr or "Delete failed"
	end
end

-- ============================================================================
-- RENAME SLOT
-- ============================================================================

function PlotSaveManager.renameSlot(player, slotIndex, newName)
	if slotIndex < 1 or slotIndex > CONFIG.MAX_SLOTS then
		return false, "Invalid slot index"
	end

	if not newName or type(newName) ~= "string" or #newName == 0 then
		return false, "Invalid name"
	end

	if #newName > 32 then
		newName = newName:sub(1, 32)
	end

	local success, data = DataStoreCore.loadPlayerData(player)
	if not success or not data then
		return false, "No data found"
	end

	data = PlotSaveManager.migrateData(data)

	if not data.slots or not data.slots[slotIndex] then
		return false, "Slot is empty"
	end

	data.slots[slotIndex].name = newName

	local saveSuccess, saveErr = DataStoreCore.savePlayerData(player, data)
	if saveSuccess then
		print("[PlotSaveManager] Renamed slot", slotIndex, "to", newName, "for", player.Name)
		return true
	else
		return false, saveErr or "Rename failed"
	end
end

-- ============================================================================
-- SAVE CURRENT BUILD (for auto-save)
-- ============================================================================

function PlotSaveManager.saveCurrentBuild(player)
	if not PlotManager then
		PlotSaveManager.init()
	end

	local plot = PlotManager.getPlayerPlot(player)
	if not plot then
		return true, "No plot to save"
	end

	local objects = PlotManager.getPlotObjects(plot.id)
	if #objects == 0 then
		return true, "No objects to save"
	end

	local serialized = PlotSaveManager.serializeObjects(objects, plot)

	local success, data = DataStoreCore.loadPlayerData(player)
	if not success or not data then
		data = PlotSaveManager.migrateData(nil)
	end

	data = PlotSaveManager.migrateData(data)

	local activeSlot = data.activeSlot or 1

	-- Save to active slot
	data.slots = data.slots or {}
	data.slots[activeSlot] = {
		name = data.slots[activeSlot] and data.slots[activeSlot].name or ("Slot " .. activeSlot),
		objects = serialized,
		objectCount = #objects,
		savedAt = os.time(),
	}

	-- Also update currentBuild for quick restore
	data.currentBuild = {
		plotId = plot.id,
		objects = serialized,
		savedAt = os.time(),
		activeSlot = activeSlot,
	}

	local saveSuccess, saveErr = DataStoreCore.savePlayerData(player, data)
	if saveSuccess then
		print("[PlotSaveManager] Auto-saved", #objects, "objects to slot", activeSlot, "for", player.Name)
		return true
	else
		return false, saveErr
	end
end

-- ============================================================================
-- PLOT PERMISSIONS
-- ============================================================================

function PlotSaveManager.getPlotPermissions(player)
	local success, data = DataStoreCore.loadPlayerData(player)
	if not success or not data then
		return {}
	end

	data = PlotSaveManager.migrateData(data)
	return data.plotPermissions or {}
end

function PlotSaveManager.setPlotPermission(player, targetUserId, permType, value)
	if type(targetUserId) ~= "number" then
		return false, "Invalid target user ID"
	end

	if permType ~= "hide" and permType ~= "restrict" and permType ~= "build" then
		return false, "Invalid permission type"
	end

	local success, data = DataStoreCore.loadPlayerData(player)
	if not success or not data then
		data = PlotSaveManager.migrateData(nil)
	end

	data = PlotSaveManager.migrateData(data)
	data.plotPermissions = data.plotPermissions or {}

	-- Use string key for DataStore compatibility
	local key = tostring(targetUserId)
	if not data.plotPermissions[key] then
		data.plotPermissions[key] = { hide = false, restrict = false, build = false }
	end

	data.plotPermissions[key][permType] = value

	-- Clean up if all permissions are false (save space)
	local perms = data.plotPermissions[key]
	if not perms.hide and not perms.restrict and not perms.build then
		data.plotPermissions[key] = nil
	end

	local saveSuccess, saveErr = DataStoreCore.savePlayerData(player, data)
	if saveSuccess then
		print("[PlotSaveManager] Set", permType, "=", value, "for target", targetUserId, "by", player.Name)
		return true
	else
		return false, saveErr or "Save failed"
	end
end

function PlotSaveManager.getPermission(player, targetUserId, permType)
	local permissions = PlotSaveManager.getPlotPermissions(player)
	local key = tostring(targetUserId)
	if permissions[key] then
		return permissions[key][permType] or false
	end
	return false
end

print("[PlotSaveManager] Loaded!")

return PlotSaveManager
