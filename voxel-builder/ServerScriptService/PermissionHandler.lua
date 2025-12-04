--[[
	PermissionHandler - Server Script
	Handles network events for the plot permission/manage system
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

-- Wait for remotes to be created
local Remotes = ReplicatedStorage:WaitForChild("Remotes", 10)
if not Remotes then
	warn("[PermissionHandler] Remotes folder not found!")
	return
end

local GetPlotPermissions = Remotes:WaitForChild("GetPlotPermissions", 10)
local SetPlotPermission = Remotes:WaitForChild("SetPlotPermission", 10)
local GetOnlinePlayers = Remotes:WaitForChild("GetOnlinePlayers", 10)
local PermissionChanged = Remotes:WaitForChild("PermissionChanged", 10)
local GetBuildPermittedPlots = Remotes:WaitForChild("GetBuildPermittedPlots", 10)

-- Wait for PlotPermissionManager
local PlotPermissionManager = nil
task.spawn(function()
	local PlotSystem = ServerStorage:WaitForChild("PlotSystem", 10)
	if PlotSystem then
		local module = PlotSystem:WaitForChild("PlotPermissionManager", 5)
		if module then
			PlotPermissionManager = require(module)
			PlotPermissionManager.initialize()
		end
	end

	if not PlotPermissionManager then
		warn("[PermissionHandler] Could not load PlotPermissionManager!")
	end
end)

-- ============================================================================
-- REMOTE FUNCTION HANDLERS
-- ============================================================================

--[[
	GetPlotPermissions - Returns all permissions for the requesting player's plot
	@return table - { [targetUserId] = { hide, restrict, build } }
]]
if GetPlotPermissions then
GetPlotPermissions.OnServerInvoke = function(player)
	if not PlotPermissionManager then
		return {}
	end

	local permissions = PlotPermissionManager.getAllPermissions(player.UserId)

	-- Convert to client-friendly format (with string keys for JSON compatibility)
	local result = {}
	for targetUserId, perms in pairs(permissions) do
		result[tostring(targetUserId)] = {
			hide = perms.hide or false,
			restrict = perms.restrict or false,
			build = perms.build or false,
		}
	end

	return result
end
end -- end if GetPlotPermissions

--[[
	SetPlotPermission - Sets a single permission for a target player
	@param targetUserId - UserId of player to set permission for
	@param permType - "hide", "restrict", or "build"
	@param value - boolean value
	@return success, errorMessage
]]
if SetPlotPermission then
SetPlotPermission.OnServerInvoke = function(player, targetUserId, permType, value)
	if not PlotPermissionManager then
		return false, "Permission system not initialized"
	end

	-- Validate inputs
	if type(targetUserId) ~= "number" then
		return false, "Invalid target user ID"
	end

	if player.UserId == targetUserId then
		return false, "Cannot set permissions for yourself"
	end

	if permType ~= "hide" and permType ~= "restrict" and permType ~= "build" then
		return false, "Invalid permission type"
	end

	if type(value) ~= "boolean" then
		return false, "Value must be boolean"
	end

	-- Set the permission
	local success, err = PlotPermissionManager.setPermission(player, targetUserId, permType, value)

	if success then
		-- If restrict was enabled, check if target is on our plot and kick them
		if permType == "restrict" and value == true then
			task.spawn(function()
				enforceRestriction(player.UserId, targetUserId)
			end)
		end
	end

	return success, err
end
end -- end if SetPlotPermission

--[[
	GetOnlinePlayers - Returns list of all online players (except requester)
	@return table - array of { userId, displayName, username }
]]
if GetOnlinePlayers then
GetOnlinePlayers.OnServerInvoke = function(player)
	local result = {}

	for _, otherPlayer in ipairs(Players:GetPlayers()) do
		if otherPlayer.UserId ~= player.UserId then
			table.insert(result, {
				userId = otherPlayer.UserId,
				displayName = otherPlayer.DisplayName,
				username = otherPlayer.Name,
			})
		end
	end

	-- Sort by display name
	table.sort(result, function(a, b)
		return a.displayName:lower() < b.displayName:lower()
	end)

	return result
end
end -- end if GetOnlinePlayers

--[[
	GetBuildPermittedPlots - Returns list of plot owners who have given build permission to requester
	@return table - array of ownerUserIds
]]
if GetBuildPermittedPlots then
GetBuildPermittedPlots.OnServerInvoke = function(player)
	if not PlotPermissionManager then
		return {}
	end

	local result = {}
	for _, otherPlayer in ipairs(Players:GetPlayers()) do
		if otherPlayer.UserId ~= player.UserId then
			local canBuild = PlotPermissionManager.canPlayerBuildOnPlot(player.UserId, otherPlayer.UserId)
			if canBuild then
				table.insert(result, otherPlayer.UserId)
			end
		end
	end

	return result
end
end -- end if GetBuildPermittedPlots

-- ============================================================================
-- RESTRICTION ENFORCEMENT
-- ============================================================================

local PlotManager = nil

local function getPlotManager()
	if PlotManager then return PlotManager end

	local PlotSystem = ServerStorage:FindFirstChild("PlotSystem")
	if PlotSystem then
		local module = PlotSystem:FindFirstChild("PlotManager")
		if module then
			PlotManager = require(module)
		end
	end

	return PlotManager
end

--[[
	Enforce restriction by teleporting restricted player out of plot
]]
function enforceRestriction(plotOwnerId, restrictedUserId)
	local plotMgr = getPlotManager()
	if not plotMgr then return end

	local restrictedPlayer = Players:GetPlayerByUserId(restrictedUserId)
	if not restrictedPlayer then return end

	local character = restrictedPlayer.Character
	if not character then return end

	local rootPart = character:FindFirstChild("HumanoidRootPart")
	if not rootPart then return end

	-- Check if player is on the plot owner's plot
	local ownerPlayer = Players:GetPlayerByUserId(plotOwnerId)
	if not ownerPlayer then return end

	local ownerPlot = plotMgr.getPlayerPlot(ownerPlayer)
	if not ownerPlot then return end

	-- Check if restricted player is within owner's plot
	local playerPosition = rootPart.Position
	local isInPlot = plotMgr.isPositionInPlot(playerPosition, ownerPlot)

	if isInPlot then
		-- Teleport player to their own plot or spawn
		local restrictedPlot = plotMgr.getPlayerPlot(restrictedPlayer)
		if restrictedPlot and restrictedPlot.spawnPart then
			rootPart.CFrame = restrictedPlot.spawnPart.CFrame + Vector3.new(0, 3, 0)
		else
			-- Teleport to game spawn
			local spawnLocation = workspace:FindFirstChild("SpawnLocation")
			if spawnLocation then
				rootPart.CFrame = spawnLocation.CFrame + Vector3.new(0, 3, 0)
			end
		end

		print("[PermissionHandler] Teleported", restrictedPlayer.Name, "out of", ownerPlayer.Name, "'s plot (restricted)")
	end
end

-- ============================================================================
-- CONTINUOUS RESTRICTION CHECK (Optimized from O(n²) to O(n))
-- ============================================================================

-- Cache of plot assignments: { plotId = { owner = Player, plot = plotData } }
local plotAssignmentCache = {}
local plotCacheValid = false

-- Invalidate cache when plots change
local function invalidatePlotCache()
	plotCacheValid = false
end

-- Rebuild plot assignment cache
local function rebuildPlotCache()
	local plotMgr = getPlotManager()
	if not plotMgr then return end

	plotAssignmentCache = {}

	for _, player in ipairs(Players:GetPlayers()) do
		local plot = plotMgr.getPlayerPlot(player)
		if plot and plot.id then
			plotAssignmentCache[plot.id] = {
				owner = player,
				ownerId = player.UserId,
				plot = plot,
			}
		end
	end

	plotCacheValid = true
end

-- Listen for plot ownership changes to invalidate cache
Players.PlayerAdded:Connect(invalidatePlotCache)
Players.PlayerRemoving:Connect(invalidatePlotCache)

local function checkAllRestrictions()
	local plotMgr = getPlotManager()
	if not plotMgr or not PlotPermissionManager then return end

	-- Rebuild cache if invalid (only rebuild when needed)
	if not plotCacheValid then
		rebuildPlotCache()
	end

	-- O(n) loop: Check each player once
	for _, player in ipairs(Players:GetPlayers()) do
		local character = player.Character
		if not character then continue end

		local rootPart = character:FindFirstChild("HumanoidRootPart")
		if not rootPart then continue end

		local playerPosition = rootPart.Position

		-- Find which plot the player is in (check cached plots)
		for plotId, plotInfo in pairs(plotAssignmentCache) do
			-- Skip own plot
			if plotInfo.ownerId == player.UserId then continue end

			local isInPlot = plotMgr.isPositionInPlot(playerPosition, plotInfo.plot)
			if isInPlot then
				-- Check if restricted
				local isRestricted = PlotPermissionManager.isPlayerRestricted(player.UserId, plotInfo.ownerId)
				if isRestricted then
					enforceRestriction(plotInfo.ownerId, player.UserId)
				end
				break -- Player can only be in one plot
			end
		end
	end
end

-- Run restriction check periodically (every 5 seconds - optimized from 2s)
task.spawn(function()
	while true do
		task.wait(5)
		pcall(checkAllRestrictions)
	end
end)

print("[PermissionHandler] Initialized!")
