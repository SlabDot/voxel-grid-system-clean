--[[
	PlotPermissionManager - Manages Plot Access Permissions
	Handles hide, restrict, and build permissions for player plots

	Permissions are stored per-plot-owner and persist via DataStore
]]

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlotPermissionManager = {}

-- Runtime cache for fast permission lookups
-- Structure: { [ownerUserId] = { [targetUserId] = { hide=bool, restrict=bool, build=bool } } }
local permissionCache = {}

-- Reference to PlotSaveManager (set during init)
local PlotSaveManager = nil

-- ============================================================================
-- INITIALIZATION
-- ============================================================================

function PlotPermissionManager.initialize()
	-- Get PlotSaveManager reference
	local DataManagerFolder = ServerStorage:FindFirstChild("DataManager")
		or game:GetService("ServerScriptService"):FindFirstChild("DataManager")

	if DataManagerFolder then
		local saveManagerModule = DataManagerFolder:FindFirstChild("PlotSaveManager")
		if saveManagerModule then
			PlotSaveManager = require(saveManagerModule)
		end
	end

	if not PlotSaveManager then
		warn("[PlotPermissionManager] Could not find PlotSaveManager!")
	end

	-- Load permissions for existing players
	for _, player in ipairs(Players:GetPlayers()) do
		PlotPermissionManager.loadPlayerPermissions(player)
	end

	-- Listen for new players
	Players.PlayerAdded:Connect(function(player)
		PlotPermissionManager.loadPlayerPermissions(player)
	end)

	-- Clear cache when players leave
	Players.PlayerRemoving:Connect(function(player)
		permissionCache[player.UserId] = nil
	end)

	print("[PlotPermissionManager] Initialized!")
end

-- ============================================================================
-- CACHE MANAGEMENT
-- ============================================================================

function PlotPermissionManager.loadPlayerPermissions(player)
	if not PlotSaveManager then return end

	local permissions = PlotSaveManager.getPlotPermissions(player)
	permissionCache[player.UserId] = {}

	for targetUserIdStr, perms in pairs(permissions) do
		local targetUserId = tonumber(targetUserIdStr)
		if targetUserId then
			permissionCache[player.UserId][targetUserId] = {
				hide = perms.hide or false,
				restrict = perms.restrict or false,
				build = perms.build or false,
			}
		end
	end

	print("[PlotPermissionManager] Loaded permissions for", player.Name)
end

function PlotPermissionManager.clearPlayerCache(player)
	permissionCache[player.UserId] = nil
end

-- ============================================================================
-- PERMISSION GETTERS
-- ============================================================================

function PlotPermissionManager.getPermission(ownerUserId, targetUserId, permType)
	local ownerPerms = permissionCache[ownerUserId]
	if not ownerPerms then return false end

	local targetPerms = ownerPerms[targetUserId]
	if not targetPerms then return false end

	return targetPerms[permType] or false
end

function PlotPermissionManager.getAllPermissions(ownerUserId)
	return permissionCache[ownerUserId] or {}
end

function PlotPermissionManager.getPermissionsForTarget(ownerUserId, targetUserId)
	local ownerPerms = permissionCache[ownerUserId]
	if not ownerPerms then
		return { hide = false, restrict = false, build = false }
	end

	local targetPerms = ownerPerms[targetUserId]
	if not targetPerms then
		return { hide = false, restrict = false, build = false }
	end

	return {
		hide = targetPerms.hide or false,
		restrict = targetPerms.restrict or false,
		build = targetPerms.build or false,
	}
end

-- ============================================================================
-- PERMISSION SETTERS
-- ============================================================================

function PlotPermissionManager.setPermission(owner, targetUserId, permType, value)
	if not owner or not owner:IsA("Player") then
		return false, "Invalid owner"
	end

	if type(targetUserId) ~= "number" then
		return false, "Invalid target user ID"
	end

	if owner.UserId == targetUserId then
		return false, "Cannot set permissions for yourself"
	end

	if permType ~= "hide" and permType ~= "restrict" and permType ~= "build" then
		return false, "Invalid permission type"
	end

	-- Update cache
	if not permissionCache[owner.UserId] then
		permissionCache[owner.UserId] = {}
	end

	if not permissionCache[owner.UserId][targetUserId] then
		permissionCache[owner.UserId][targetUserId] = { hide = false, restrict = false, build = false }
	end

	permissionCache[owner.UserId][targetUserId][permType] = value

	-- Clean up if all permissions are false
	local perms = permissionCache[owner.UserId][targetUserId]
	if not perms.hide and not perms.restrict and not perms.build then
		permissionCache[owner.UserId][targetUserId] = nil
	end

	-- Persist to DataStore
	if PlotSaveManager then
		local success, err = PlotSaveManager.setPlotPermission(owner, targetUserId, permType, value)
		if not success then
			warn("[PlotPermissionManager] Failed to persist permission:", err)
		end
	end

	-- Fire event to notify clients
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if remotes then
		local event = remotes:FindFirstChild("PermissionChanged")
		if event then
			-- Send to all clients so they can update UI and effects
			event:FireAllClients(owner.UserId, targetUserId, PlotPermissionManager.getPermissionsForTarget(owner.UserId, targetUserId))
		end
	end

	print("[PlotPermissionManager]", owner.Name, "set", permType, "=", value, "for userId", targetUserId)
	return true
end

-- ============================================================================
-- PERMISSION CHECKS (for other modules to use)
-- ============================================================================

--[[
	Check if a player can build on another player's plot
	@param builderId - UserId of player trying to build
	@param plotOwnerId - UserId of plot owner
	@return bool - true if allowed to build
]]
function PlotPermissionManager.canPlayerBuildOnPlot(builderId, plotOwnerId)
	-- Owner can always build on their own plot
	if builderId == plotOwnerId then
		return true
	end

	-- Check if owner has granted build permission
	return PlotPermissionManager.getPermission(plotOwnerId, builderId, "build")
end

--[[
	Check if a player is restricted from a plot
	@param playerId - UserId of player to check
	@param plotOwnerId - UserId of plot owner
	@return bool - true if player is restricted
]]
function PlotPermissionManager.isPlayerRestricted(playerId, plotOwnerId)
	-- Owner is never restricted from their own plot
	if playerId == plotOwnerId then
		return false
	end

	return PlotPermissionManager.getPermission(plotOwnerId, playerId, "restrict")
end

--[[
	Check if a player's objects should be hidden from a viewer
	@param viewerUserId - UserId of player viewing
	@param objectOwnerUserId - UserId of player who placed the object
	@return bool - true if objects should be hidden
]]
function PlotPermissionManager.shouldHideObjectsFrom(viewerUserId, objectOwnerUserId)
	-- Never hide own objects
	if viewerUserId == objectOwnerUserId then
		return false
	end

	return PlotPermissionManager.getPermission(viewerUserId, objectOwnerUserId, "hide")
end

--[[
	Get list of user IDs whose objects should be hidden for a viewer
	@param viewerUserId - UserId of the viewing player
	@return table - array of userIds to hide
]]
function PlotPermissionManager.getHiddenPlayerIds(viewerUserId)
	local hidden = {}
	local ownerPerms = permissionCache[viewerUserId]

	if ownerPerms then
		for targetUserId, perms in pairs(ownerPerms) do
			if perms.hide then
				table.insert(hidden, targetUserId)
			end
		end
	end

	return hidden
end

--[[
	Get list of user IDs who are restricted from a plot
	@param plotOwnerId - UserId of plot owner
	@return table - array of restricted userIds
]]
function PlotPermissionManager.getRestrictedPlayerIds(plotOwnerId)
	local restricted = {}
	local ownerPerms = permissionCache[plotOwnerId]

	if ownerPerms then
		for targetUserId, perms in pairs(ownerPerms) do
			if perms.restrict then
				table.insert(restricted, targetUserId)
			end
		end
	end

	return restricted
end

--[[
	Get list of user IDs who can build on a plot
	@param plotOwnerId - UserId of plot owner
	@return table - array of userIds with build permission
]]
function PlotPermissionManager.getBuildersForPlot(plotOwnerId)
	local builders = {}
	local ownerPerms = permissionCache[plotOwnerId]

	if ownerPerms then
		for targetUserId, perms in pairs(ownerPerms) do
			if perms.build then
				table.insert(builders, targetUserId)
			end
		end
	end

	return builders
end

-- Make globally accessible for other scripts
_G.PlotPermissionManager = PlotPermissionManager

print("[PlotPermissionManager] Loaded!")

return PlotPermissionManager
