--[[
	InventoryHandler - Server-side inventory management

	Handles:
	- Item ownership tracking
	- Toolbar equipment (slots 4-9)
	- Character equipment (hats, accessories)
	- Item purchases with coins/diamonds
	- Item granting from rewards

	All inventory operations are validated server-side to prevent exploits.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Load dependencies
local DataManagerFolder = script.Parent
local DataStoreCore = require(DataManagerFolder.DataStoreCore)
local PlayerStatsManager = require(DataManagerFolder.PlayerStatsManager)
local PlotSaveManager = require(DataManagerFolder.PlotSaveManager)

-- Load configs
local ItemsConfig = require(ReplicatedStorage:WaitForChild("BuildingConfig"):WaitForChild("ItemsConfig"))

-- Remotes (will be set during init)
local Remotes = nil
local GetInventory = nil
local EquipItem = nil
local UnequipItem = nil
local PurchaseItem = nil
local InventoryChanged = nil
local UseItem = nil

local InventoryHandler = {}

-- ============================================================================
-- HELPERS
-- ============================================================================

-- Get player's inventory data (with defaults)
local function getInventoryData(player)
	local success, data = DataStoreCore.loadPlayerData(player)
	if not success or not data then
		data = PlotSaveManager.migrateData(nil)
	else
		data = PlotSaveManager.migrateData(data)
	end

	return data.inventory or {
		owned = {},
		toolbar = {},
		character = {},
	}
end

-- Save inventory data
local function saveInventoryData(player, inventory)
	local success, data = DataStoreCore.loadPlayerData(player)
	if not success or not data then
		data = PlotSaveManager.migrateData(nil)
	else
		data = PlotSaveManager.migrateData(data)
	end

	data.inventory = inventory
	DataStoreCore.savePlayerData(player, data)
end

-- Broadcast inventory change to client
local function notifyInventoryChange(player, inventory)
	if InventoryChanged then
		InventoryChanged:FireClient(player, inventory)
	end
end

-- ============================================================================
-- CORE INVENTORY FUNCTIONS
-- ============================================================================

-- Get player's full inventory
function InventoryHandler.getInventory(player)
	return getInventoryData(player)
end

-- Check if player owns an item
function InventoryHandler.ownsItem(player, itemId)
	local inventory = getInventoryData(player)
	return (inventory.owned[itemId] or 0) > 0
end

-- Get how many of an item a player owns
function InventoryHandler.getItemCount(player, itemId)
	local inventory = getInventoryData(player)
	return inventory.owned[itemId] or 0
end

-- Grant item(s) to player
function InventoryHandler.grantItem(player, itemId, count)
	count = count or 1

	-- Validate item exists
	local item = ItemsConfig.getItem(itemId)
	if not item then
		warn("[InventoryHandler] Invalid item ID:", itemId)
		return false, "Invalid item"
	end

	local inventory = getInventoryData(player)

	-- Add to owned
	inventory.owned[itemId] = (inventory.owned[itemId] or 0) + count

	saveInventoryData(player, inventory)
	notifyInventoryChange(player, inventory)

	print("[InventoryHandler]", player.Name, "received", count, "x", item.name)
	return true, "Received " .. item.name
end

-- Remove item(s) from player
function InventoryHandler.removeItem(player, itemId, count)
	count = count or 1

	local inventory = getInventoryData(player)
	local owned = inventory.owned[itemId] or 0

	if owned < count then
		return false, "Not enough items"
	end

	-- Remove from owned
	inventory.owned[itemId] = owned - count

	-- Clean up zero counts
	if inventory.owned[itemId] <= 0 then
		inventory.owned[itemId] = nil

		-- Also unequip if no longer owned
		for slot, equippedId in pairs(inventory.toolbar) do
			if equippedId == itemId then
				inventory.toolbar[slot] = nil
			end
		end
		if inventory.character.hat == itemId then
			inventory.character.hat = nil
		end
		if inventory.character.accessory == itemId then
			inventory.character.accessory = nil
		end
	end

	saveInventoryData(player, inventory)
	notifyInventoryChange(player, inventory)

	return true, "Item removed"
end

-- ============================================================================
-- EQUIPMENT FUNCTIONS
-- ============================================================================

-- Equip item to toolbar slot (4-9)
function InventoryHandler.equipToToolbar(player, itemId, slotIndex)
	-- Validate slot
	if type(slotIndex) ~= "number" or slotIndex < 4 or slotIndex > 9 then
		return false, "Invalid slot (must be 4-9)"
	end

	-- Validate item
	local item = ItemsConfig.getItem(itemId)
	if not item then
		return false, "Item not found"
	end

	-- Check if item can go in toolbar
	if not item.toolbarSlot then
		return false, "Item cannot be equipped to toolbar"
	end

	-- Check ownership
	if not InventoryHandler.ownsItem(player, itemId) then
		return false, "You don't own this item"
	end

	local inventory = getInventoryData(player)

	-- Check if item is already equipped in another slot
	for slot, equippedId in pairs(inventory.toolbar) do
		if equippedId == itemId and slot ~= tostring(slotIndex) then
			-- Unequip from other slot first
			inventory.toolbar[slot] = nil
		end
	end

	-- Equip to slot (use string key for DataStore)
	inventory.toolbar[tostring(slotIndex)] = itemId

	saveInventoryData(player, inventory)
	notifyInventoryChange(player, inventory)

	print("[InventoryHandler]", player.Name, "equipped", item.name, "to slot", slotIndex)
	return true, "Equipped " .. item.name
end

-- Unequip item from toolbar slot
function InventoryHandler.unequipFromToolbar(player, slotIndex)
	if type(slotIndex) ~= "number" or slotIndex < 4 or slotIndex > 9 then
		return false, "Invalid slot"
	end

	local inventory = getInventoryData(player)
	local key = tostring(slotIndex)

	if not inventory.toolbar[key] then
		return false, "Slot is empty"
	end

	inventory.toolbar[key] = nil

	saveInventoryData(player, inventory)
	notifyInventoryChange(player, inventory)

	return true, "Unequipped"
end

-- Equip to character slot (hat or accessory)
function InventoryHandler.equipToCharacter(player, itemId, slotType)
	-- Validate slot type
	if slotType ~= "hat" and slotType ~= "accessory" then
		return false, "Invalid slot type (must be 'hat' or 'accessory')"
	end

	-- Validate item
	local item = ItemsConfig.getItem(itemId)
	if not item then
		return false, "Item not found"
	end

	-- Check category matches slot type
	local validCategory = (slotType == "hat" and item.category == "hats") or
	                      (slotType == "accessory" and item.category == "accessories")
	if not validCategory then
		return false, "Item cannot be equipped in this slot"
	end

	-- Check ownership
	if not InventoryHandler.ownsItem(player, itemId) then
		return false, "You don't own this item"
	end

	local inventory = getInventoryData(player)

	-- Equip
	inventory.character[slotType] = itemId

	saveInventoryData(player, inventory)
	notifyInventoryChange(player, inventory)

	print("[InventoryHandler]", player.Name, "equipped", item.name, "as", slotType)
	return true, "Equipped " .. item.name
end

-- Unequip from character slot
function InventoryHandler.unequipFromCharacter(player, slotType)
	if slotType ~= "hat" and slotType ~= "accessory" then
		return false, "Invalid slot type"
	end

	local inventory = getInventoryData(player)

	if not inventory.character[slotType] then
		return false, "Slot is empty"
	end

	inventory.character[slotType] = nil

	saveInventoryData(player, inventory)
	notifyInventoryChange(player, inventory)

	return true, "Unequipped"
end

-- Get what's equipped in a specific toolbar slot
function InventoryHandler.getToolbarItem(player, slotIndex)
	local inventory = getInventoryData(player)
	local itemId = inventory.toolbar[tostring(slotIndex)]
	if itemId then
		return ItemsConfig.getItem(itemId)
	end
	return nil
end

-- Get what's equipped in a character slot
function InventoryHandler.getCharacterItem(player, slotType)
	local inventory = getInventoryData(player)
	local itemId = inventory.character[slotType]
	if itemId then
		return ItemsConfig.getItem(itemId)
	end
	return nil
end

-- ============================================================================
-- PURCHASE FUNCTIONS
-- ============================================================================

function InventoryHandler.purchaseItem(player, itemId)
	-- Validate item
	local item = ItemsConfig.getItem(itemId)
	if not item then
		return false, "Item not found"
	end

	-- Check if purchasable
	if not item.price then
		return false, "Item cannot be purchased"
	end

	-- Check if requires Robux (handled separately)
	if item.price.robux then
		return false, "Item requires Robux purchase"
	end

	-- Get player stats
	local stats = PlayerStatsManager.getStats(player)

	-- Check costs
	local coinCost = item.price.coins or 0
	local diamondCost = item.price.diamonds or 0

	if coinCost > 0 and stats.coins < coinCost then
		return false, "Not enough coins! Need " .. coinCost
	end
	if diamondCost > 0 and stats.diamonds < diamondCost then
		return false, "Not enough diamonds! Need " .. diamondCost
	end

	-- Deduct currency
	if coinCost > 0 then
		PlayerStatsManager.addCoins(player, -coinCost)
	end
	if diamondCost > 0 then
		PlayerStatsManager.addDiamonds(player, -diamondCost)
	end

	-- Grant item
	local grantSuccess, grantMsg = InventoryHandler.grantItem(player, itemId, 1)
	if not grantSuccess then
		-- Refund if grant failed (shouldn't happen)
		if coinCost > 0 then
			PlayerStatsManager.addCoins(player, coinCost)
		end
		if diamondCost > 0 then
			PlayerStatsManager.addDiamonds(player, diamondCost)
		end
		return false, grantMsg
	end

	print("[InventoryHandler]", player.Name, "purchased", item.name, "for", coinCost, "coins,", diamondCost, "diamonds")
	return true, "Purchased " .. item.name .. "!"
end

-- ============================================================================
-- ITEM USAGE (from toolbar)
-- ============================================================================

function InventoryHandler.useItem(player, slotIndex)
	local item = InventoryHandler.getToolbarItem(player, slotIndex)
	if not item then
		return false, "No item in slot"
	end

	-- TODO: Implement item-specific usage (weapons attack, tools mine, etc.)
	-- For now just log the usage
	print("[InventoryHandler]", player.Name, "used", item.name, "from slot", slotIndex)

	return true, item
end

-- ============================================================================
-- REMOTE HANDLERS
-- ============================================================================

function InventoryHandler.init()
	Remotes = ReplicatedStorage:WaitForChild("Remotes")

	-- Get remotes
	GetInventory = Remotes:FindFirstChild("GetInventory")
	EquipItem = Remotes:FindFirstChild("EquipItem")
	UnequipItem = Remotes:FindFirstChild("UnequipItem")
	PurchaseItem = Remotes:FindFirstChild("PurchaseItem")
	InventoryChanged = Remotes:FindFirstChild("InventoryChanged")
	UseItem = Remotes:FindFirstChild("UseItem")

	-- GetInventory
	if GetInventory then
		GetInventory.OnServerInvoke = function(player)
			return InventoryHandler.getInventory(player)
		end
	end

	-- EquipItem (itemId, slotType, slotIndex)
	if EquipItem then
		EquipItem.OnServerInvoke = function(player, itemId, slotType, slotIndex)
			if type(itemId) ~= "string" then
				return false, "Invalid item ID"
			end

			if slotType == "toolbar" then
				if type(slotIndex) ~= "number" then
					return false, "Invalid slot index"
				end
				return InventoryHandler.equipToToolbar(player, itemId, slotIndex)
			elseif slotType == "hat" or slotType == "accessory" then
				return InventoryHandler.equipToCharacter(player, itemId, slotType)
			else
				return false, "Invalid slot type"
			end
		end
	end

	-- UnequipItem (slotType, slotIndex)
	if UnequipItem then
		UnequipItem.OnServerInvoke = function(player, slotType, slotIndex)
			if slotType == "toolbar" then
				if type(slotIndex) ~= "number" then
					return false, "Invalid slot index"
				end
				return InventoryHandler.unequipFromToolbar(player, slotIndex)
			elseif slotType == "hat" or slotType == "accessory" then
				return InventoryHandler.unequipFromCharacter(player, slotType)
			else
				return false, "Invalid slot type"
			end
		end
	end

	-- PurchaseItem
	if PurchaseItem then
		PurchaseItem.OnServerInvoke = function(player, itemId)
			if type(itemId) ~= "string" then
				return false, "Invalid item ID"
			end
			return InventoryHandler.purchaseItem(player, itemId)
		end
	end

	-- UseItem (toolbar slot 4-9)
	if UseItem then
		UseItem.OnServerEvent:Connect(function(player, slotIndex)
			if type(slotIndex) ~= "number" then return end
			InventoryHandler.useItem(player, slotIndex)
		end)
	end

	print("[InventoryHandler] Initialized!")
end

return InventoryHandler
