--[[
	BlockFinder - Shared block detection for all building modes

	Consolidates the duplicated findPlacedObject/canModifyBlock logic
	from RemoveMode, ConfigMode, and CopyMode into one place.

	Features:
	- Find placed blocks from raycast hits
	- Permission checking (owner or build permission)
	- Hit instance caching (only recalculate when hit changes)

	Uses BlockUtility from ReplicatedStorage for shared hierarchy walking
	and plot lookup functions.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BuildState = require(script.Parent.BuildState)
local BlockUtility = require(ReplicatedStorage:WaitForChild("BlockUtility"))

local BlockFinder = {}

-- Cache for hit instance to placed object mapping
local cachedHitInstance = nil
local cachedPlacedObject = nil
local cachedRequiresPermission = nil -- Track if last lookup required permission

-- PermissionClient lazy loaded to avoid circular require
local PermissionClient = nil

--[[
	Clears all caches (call when switching modes)
]]
function BlockFinder.clearCache()
	cachedHitInstance = nil
	cachedPlacedObject = nil
	cachedRequiresPermission = nil
end

--[[
	Gets PermissionClient (lazy loaded)
]]
local function getPermissionClient()
	if not PermissionClient then
		-- Navigate from Core to Plot folder
		local BuildingSystem = script.Parent.Parent
		local PlotFolder = BuildingSystem:FindFirstChild("Plot")
		if PlotFolder then
			local permModule = PlotFolder:FindFirstChild("PermissionClient")
			if permModule then
				PermissionClient = require(permModule)
			end
		end
	end
	return PermissionClient
end

--[[
	Checks if player can modify a block (owns it or has build permission)
	@param obj - The object to check
	@return boolean - true if player can modify this block
]]
function BlockFinder.canModifyBlock(obj)
	-- Must have ObjectId attribute (set by placement system)
	if not obj:GetAttribute("ObjectId") then
		return false
	end

	-- Check 1: Player owns the object (fast check)
	local ownerId = obj:GetAttribute("OwnerId")
	if ownerId == BuildState.player.UserId then
		return true
	end

	-- Check 2: Player has build permission on this plot
	local plotId = obj:GetAttribute("PlotId")
	if plotId then
		local permClient = getPermissionClient()
		local plotPart = BlockUtility.getPlotById(plotId)

		if plotPart and permClient then
			local plotOwnerId = plotPart:GetAttribute("OwnerId")
			if plotOwnerId and permClient.isPlotPermitted(plotOwnerId) then
				return true
			end
		end
	end

	return false
end

--[[
	Checks if an object is a placed block (has ObjectId)
	@param obj - The object to check
	@return boolean
]]
function BlockFinder.isPlacedBlock(obj)
	return obj:GetAttribute("ObjectId") ~= nil
end

--[[
	Finds the placed object from a hit instance (no permission check)
	Use this for CopyMode where you can copy any block
	@param hitInstance - The instance that was hit by raycast
	@return Instance or nil - The placed block, or nil if not found
]]
function BlockFinder.findBlock(hitInstance)
	-- Use shared utility for hierarchy walking
	return BlockUtility.findBlockInHierarchy(hitInstance)
end

--[[
	Finds the placed object from a hit instance WITH permission check
	Use this for RemoveMode/ConfigMode where player needs modify permission
	@param hitInstance - The instance that was hit by raycast
	@return Instance or nil - The placed block the player can modify, or nil
]]
function BlockFinder.findModifiableBlock(hitInstance)
	-- First find the block using shared utility
	local block = BlockUtility.findBlockInHierarchy(hitInstance)

	-- Then check if player can modify it
	if block and BlockFinder.canModifyBlock(block) then
		return block
	end

	return nil
end

--[[
	Finds placed block with caching - only recalculates when hit instance changes
	@param hitInstance - The instance that was hit by raycast
	@param requirePermission - If true, checks canModifyBlock (for Remove/Config modes)
	@return Instance or nil - The placed block, or nil
]]
function BlockFinder.findBlockCached(hitInstance, requirePermission)
	-- Check if we can use cached result
	if hitInstance == cachedHitInstance and cachedRequiresPermission == requirePermission then
		return cachedPlacedObject
	end

	-- New hit instance or different permission requirement - recalculate
	cachedHitInstance = hitInstance
	cachedRequiresPermission = requirePermission

	if not hitInstance then
		cachedPlacedObject = nil
	elseif requirePermission then
		cachedPlacedObject = BlockFinder.findModifiableBlock(hitInstance)
	else
		cachedPlacedObject = BlockFinder.findBlock(hitInstance)
	end

	return cachedPlacedObject
end

--[[
	Gets the cached placed object without recalculating
	@return Instance or nil
]]
function BlockFinder.getCachedBlock()
	return cachedPlacedObject
end

--[[
	Gets the cached hit instance
	@return Instance or nil
]]
function BlockFinder.getCachedHitInstance()
	return cachedHitInstance
end

return BlockFinder
