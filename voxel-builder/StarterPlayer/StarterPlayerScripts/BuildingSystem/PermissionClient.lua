--[[
	PermissionClient - Client-side permission effects

	Handles:
	- Hide: Makes objects from hidden players transparent (on their plot)
	- Restrict: Shows visual barrier at plot boundaries (informational only, server enforces)

	IMPORTANT: PlacedObjects folders are inside each plot's part, NOT in workspace root!
	Each plot is a Model in workspace.PlayerPlots, and PlacedObjects is inside plot.part
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer

-- References to sibling modules (will be set during initialize)
local PlotClient = nil
local BlockWireframes = nil

local PermissionClient = {}

-- Permission cache (synced from server)
local permissionCache = {}

-- Hidden object tracking
local hiddenObjects = {} -- { [objectInstance] = originalTransparency }

-- Build permission tracking - plots where we have build permission
local buildPermittedPlots = {} -- { [ownerUserId] = true }
local gridDisplayEnabled = true -- Synced with P key toggle

-- Remotes
local Remotes = nil
local GetPlotPermissions = nil
local PermissionChanged = nil
local GetPlayerPlotInfo = nil
local GetBuildPermittedPlots = nil

-- Track connected PlacedObjects folders to avoid duplicate connections
local connectedFolders = {}

-- Client-side plot ownership cache (plotId -> ownerId)
-- This is a fallback in case the OwnerId attribute isn't set yet
local plotOwnershipCache = {}

-- ============================================================================
-- HELPER: Find all PlacedObjects folders in all plots
-- ============================================================================
local function getAllPlacedObjectsFolders()
	local folders = {}
	local plotsFolder = workspace:FindFirstChild("PlayerPlots")
		or workspace:FindFirstChild("PlayersPlots")

	if not plotsFolder then
		return folders
	end

	for _, plot in ipairs(plotsFolder:GetChildren()) do
		local placedFolder = plot:FindFirstChild("PlacedObjects")
		if placedFolder then
			table.insert(folders, {
				folder = placedFolder,
				plotPart = plot,
			})
		end
	end

	return folders
end

-- ============================================================================
-- HELPER: Find PlacedObjects folder for a specific player's plot
-- ============================================================================
local function getPlayerPlacedObjectsFolder(targetUserId)
	local plotsFolder = workspace:FindFirstChild("PlayerPlots")
		or workspace:FindFirstChild("PlayersPlots")

	if not plotsFolder then
		return nil
	end

	-- Find the plot owned by this player
	for _, plot in ipairs(plotsFolder:GetChildren()) do
		-- Check OwnerId attribute first (set by server)
		local ownerId = plot:GetAttribute("OwnerId")

		-- Fallback to our local cache if attribute not set
		if not ownerId then
			ownerId = plotOwnershipCache[plot.Name]
		end

		if ownerId == targetUserId then
			return plot:FindFirstChild("PlacedObjects"), plot
		end
	end

	return nil, nil
end

-- ============================================================================
-- HELPER: Get plot owner ID (checks attribute and cache)
-- ============================================================================
local function getPlotOwnerId(plot)
	-- Check attribute first
	local ownerId = plot:GetAttribute("OwnerId")
	if ownerId then
		return ownerId
	end

	-- Fallback to cache
	return plotOwnershipCache[plot.Name]
end

-- ============================================================================
-- INITIALIZATION
-- ============================================================================
function PermissionClient.initialize()
	-- Load sibling modules (deferred to avoid circular require)
	PlotClient = require(script.Parent.PlotClient)
	BlockWireframes = require(script.Parent.BlockWireframes)

	-- Register permission checker with BuildRegion (to avoid circular dependency)
	local BuildRegion = require(script.Parent.BuildRegion)
	BuildRegion.registerPermissionChecker(
		PermissionClient.isPositionInPermittedPlot,
		PermissionClient.getPermittedPlotGridOrigin
	)

	-- Wait for remotes
	Remotes = ReplicatedStorage:WaitForChild("Remotes", 10)
	if Remotes then
		GetPlotPermissions = Remotes:FindFirstChild("GetPlotPermissions")
		PermissionChanged = Remotes:FindFirstChild("PermissionChanged")
		GetPlayerPlotInfo = Remotes:FindFirstChild("GetPlayerPlotInfo")
		GetBuildPermittedPlots = Remotes:FindFirstChild("GetBuildPermittedPlots")

		-- Listen for permission changes
		if PermissionChanged then
			PermissionChanged.OnClientEvent:Connect(function(plotOwnerId, targetUserId, permissions)
				PermissionClient.onPermissionChanged(plotOwnerId, targetUserId, permissions)
			end)
		end

		-- Listen for plot ownership changes to update our local cache
		local PlotOwnershipChanged = Remotes:FindFirstChild("PlotOwnershipChanged")
		if PlotOwnershipChanged then
			PlotOwnershipChanged.OnClientEvent:Connect(function(plotId, ownerId, ownerName)
				PermissionClient.onPlotOwnershipChanged(plotId, ownerId, ownerName)
			end)
		end

		-- Initial load of hide permissions (what we set on others)
		if GetPlotPermissions then
			task.spawn(function()
				local perms = GetPlotPermissions:InvokeServer()
				if perms then
					permissionCache = perms
					PermissionClient.applyAllHideFilters()
				end
			end)
		end

		-- Initial load of build permissions (what others gave us)
		if GetBuildPermittedPlots then
			task.spawn(function()
				task.wait(0.5) -- Wait a bit for plots to be set up
				local permittedOwners = GetBuildPermittedPlots:InvokeServer()
				if permittedOwners then
					for _, ownerUserId in ipairs(permittedOwners) do
						PermissionClient.showBuildPermittedGrid(ownerUserId)
					end
					if #permittedOwners > 0 then
						print("[PermissionClient] Loaded", #permittedOwners, "build permission(s) from server")
					end
				end
			end)
		end
	end

	-- Listen for new objects being added to ALL plot PlacedObjects folders
	PermissionClient.setupPlotListeners()

	-- Also watch for new plots being added (in case plots are created dynamically)
	local plotsFolder = workspace:FindFirstChild("PlayerPlots")
		or workspace:FindFirstChild("PlayersPlots")

	if plotsFolder then
		plotsFolder.ChildAdded:Connect(function(plot)
			task.wait(0.5) -- Wait for plot to be set up
			PermissionClient.setupPlotListener(plot)
		end)

		-- Initialize ownership cache from existing plot attributes
		for _, plot in ipairs(plotsFolder:GetChildren()) do
			local ownerId = plot:GetAttribute("OwnerId")
			if ownerId then
				plotOwnershipCache[plot.Name] = ownerId
				print("[PermissionClient] Cached owner for plot:", plot.Name, "->", ownerId)
			end

			-- Also watch for attribute changes on this plot
			plot:GetAttributeChangedSignal("OwnerId"):Connect(function()
				local newOwnerId = plot:GetAttribute("OwnerId")
				if newOwnerId then
					plotOwnershipCache[plot.Name] = newOwnerId
					print("[PermissionClient] Attribute changed - plot:", plot.Name, "owner:", newOwnerId)

					-- Check if this player should be hidden
					local key = tostring(newOwnerId)
					local perms = permissionCache[key]
					if perms and perms.hide then
						PermissionClient.hideObjectsFromPlayer(newOwnerId)
					end
				else
					plotOwnershipCache[plot.Name] = nil
					print("[PermissionClient] Attribute cleared - plot:", plot.Name)
				end
			end)
		end
	end

	print("[PermissionClient] Initialized!")
end

-- ============================================================================
-- PLOT OWNERSHIP CHANGE HANDLER
-- ============================================================================
function PermissionClient.onPlotOwnershipChanged(plotId, ownerId, ownerName)
	-- Update our local ownership cache
	if ownerId then
		plotOwnershipCache[plotId] = ownerId
		print("[PermissionClient] Plot ownership updated:", plotId, "->", ownerId, "(", ownerName, ")")
	else
		plotOwnershipCache[plotId] = nil
		print("[PermissionClient] Plot ownership cleared:", plotId)

		-- Plot was released - clean up build permissions for owners who no longer have plots
		for trackedOwnerId, _ in pairs(buildPermittedPlots) do
			local plotPart = getPlayerPlacedObjectsFolder(trackedOwnerId)
			if not plotPart then
				-- This owner no longer has a plot, remove from tracking
				PermissionClient.hideBuildPermittedGrid(trackedOwnerId)
				print("[PermissionClient] Cleaned up build permission for departed player:", trackedOwnerId)
			end
		end
	end

	-- Check if we need to apply/remove hide filters for this plot owner
	if ownerId then
		local key = tostring(ownerId)
		local perms = permissionCache[key]
		if perms and perms.hide then
			-- This player is hidden, hide their objects
			PermissionClient.hideObjectsFromPlayer(ownerId)
		end
	end
end

-- ============================================================================
-- SETUP LISTENERS FOR ALL PLOTS
-- ============================================================================
function PermissionClient.setupPlotListeners()
	local folders = getAllPlacedObjectsFolders()

	for _, data in ipairs(folders) do
		PermissionClient.connectToPlacedFolder(data.folder)
	end

	-- Also listen for PlacedObjects folders being created in existing plots
	local plotsFolder = workspace:FindFirstChild("PlayerPlots")
		or workspace:FindFirstChild("PlayersPlots")

	if plotsFolder then
		for _, plot in ipairs(plotsFolder:GetChildren()) do
			PermissionClient.setupPlotListener(plot)
		end
	end
end

function PermissionClient.setupPlotListener(plot)
	-- Listen for PlacedObjects folder being created
	plot.ChildAdded:Connect(function(child)
		if child.Name == "PlacedObjects" and child:IsA("Folder") then
			PermissionClient.connectToPlacedFolder(child)
		end
	end)

	-- Also connect to existing PlacedObjects if it exists
	local existing = plot:FindFirstChild("PlacedObjects")
	if existing then
		PermissionClient.connectToPlacedFolder(existing)
	end
end

function PermissionClient.connectToPlacedFolder(folder)
	-- Avoid duplicate connections
	if connectedFolders[folder] then
		return
	end
	connectedFolders[folder] = true

	-- Listen for new objects in this folder
	folder.DescendantAdded:Connect(function(descendant)
		if descendant:IsA("BasePart") then
			task.defer(function()
				PermissionClient.checkAndHideObject(descendant)
			end)
		end
	end)

	print("[PermissionClient] Connected to PlacedObjects folder:", folder:GetFullName())
end

-- ============================================================================
-- PERMISSION CHANGE HANDLER
-- ============================================================================
function PermissionClient.onPermissionChanged(plotOwnerId, targetUserId, permissions)
	print("[PermissionClient] PermissionChanged received - plotOwner:", plotOwnerId, "target:", targetUserId, "LocalPlayer:", LocalPlayer.UserId)
	print("[PermissionClient] Permissions:", permissions.hide, permissions.restrict, permissions.build)

	-- Case 1: We are the plot owner who set this permission (handle hide)
	if plotOwnerId == LocalPlayer.UserId then
		local key = tostring(targetUserId)
		local oldPerms = permissionCache[key] or { hide = false, restrict = false, build = false }
		permissionCache[key] = permissions

		-- Handle hide state change
		if oldPerms.hide ~= permissions.hide then
			print("[PermissionClient] Hide state changed:", oldPerms.hide, "->", permissions.hide)
			if permissions.hide then
				PermissionClient.hideObjectsFromPlayer(targetUserId)
			else
				PermissionClient.showObjectsFromPlayer(targetUserId)
			end
		end
		return
	end

	-- Case 2: We are the TARGET receiving build permission
	if targetUserId == LocalPlayer.UserId then
		local hadBuildPerm = buildPermittedPlots[plotOwnerId] ~= nil
		local hasBuildPerm = permissions.build or false

		if hadBuildPerm ~= hasBuildPerm then
			if hasBuildPerm then
				print("[PermissionClient] Build permission GRANTED by:", plotOwnerId)
				PermissionClient.showBuildPermittedGrid(plotOwnerId)
			else
				print("[PermissionClient] Build permission REVOKED by:", plotOwnerId)
				PermissionClient.hideBuildPermittedGrid(plotOwnerId)
			end
		end
	end
end

-- ============================================================================
-- HIDE FUNCTIONALITY
-- ============================================================================

--[[
	Check if an object should be hidden and hide it if needed
]]
function PermissionClient.checkAndHideObject(part)
	-- Get the model/parent that has OwnerId
	local object = part
	while object and object.Parent ~= workspace do
		if object:GetAttribute("OwnerId") then
			break
		end
		object = object.Parent
	end

	if not object then return end

	local ownerId = object:GetAttribute("OwnerId")
	if not ownerId then return end

	-- Check if this owner is hidden
	local key = tostring(ownerId)
	local perms = permissionCache[key]
	if perms and perms.hide then
		PermissionClient.hideObject(part)
	end
end

--[[
	Hide objects placed by a specific player (on their plot)
]]
function PermissionClient.hideObjectsFromPlayer(targetUserId)
	print("[PermissionClient] hideObjectsFromPlayer called for userId:", targetUserId)

	-- Debug: print all plots and their owners
	local plotsFolder = workspace:FindFirstChild("PlayerPlots")
		or workspace:FindFirstChild("PlayersPlots")
	if plotsFolder then
		print("[PermissionClient] Checking plots for owner", targetUserId)
		for _, plot in ipairs(plotsFolder:GetChildren()) do
			local ownerId = plot:GetAttribute("OwnerId")
			local cachedOwner = plotOwnershipCache[plot.Name]
			print("[PermissionClient]   Plot:", plot.Name, "OwnerId attr:", ownerId, "cached:", cachedOwner)
		end
	end

	-- Find the target player's plot PlacedObjects folder
	local placedFolder, plotPart = getPlayerPlacedObjectsFolder(targetUserId)

	if not placedFolder then
		print("[PermissionClient] No PlacedObjects folder found for userId:", targetUserId)
		return
	end

	print("[PermissionClient] Found PlacedObjects folder:", placedFolder:GetFullName())
	local childCount = #placedFolder:GetChildren()
	print("[PermissionClient] PlacedObjects has", childCount, "children")

	for _, object in ipairs(placedFolder:GetChildren()) do
		-- Hide all BaseParts in this object
		if object:IsA("BasePart") then
			print("[PermissionClient] Hiding BasePart:", object.Name)
			PermissionClient.hideObject(object)
		end
		for _, descendant in ipairs(object:GetDescendants()) do
			if descendant:IsA("BasePart") then
				print("[PermissionClient] Hiding descendant:", descendant.Name)
				PermissionClient.hideObject(descendant)
			end
		end
	end

	print("[PermissionClient] Hidden objects from userId:", targetUserId)
end

--[[
	Show objects from a specific player (unhide)
]]
function PermissionClient.showObjectsFromPlayer(targetUserId)
	-- Find the target player's plot PlacedObjects folder
	local placedFolder = getPlayerPlacedObjectsFolder(targetUserId)

	if not placedFolder then
		print("[PermissionClient] No PlacedObjects folder found for userId:", targetUserId)
		return
	end

	for _, object in ipairs(placedFolder:GetChildren()) do
		-- Show all BaseParts in this object
		if object:IsA("BasePart") then
			PermissionClient.showObject(object)
		end
		for _, descendant in ipairs(object:GetDescendants()) do
			if descendant:IsA("BasePart") then
				PermissionClient.showObject(descendant)
			end
		end
	end

	print("[PermissionClient] Shown objects from userId:", targetUserId)
end

--[[
	Hide a single object (store original transparency, set to 1)
]]
function PermissionClient.hideObject(part)
	if not part:IsA("BasePart") then return end
	if hiddenObjects[part] then return end -- Already hidden

	-- Store original transparency
	hiddenObjects[part] = part.Transparency

	-- Make invisible
	part.Transparency = 1

	-- Also disable collisions for hidden objects
	if part.CanCollide then
		part:SetAttribute("WasCanCollide", true)
		part.CanCollide = false
	end
end

--[[
	Show a single object (restore original transparency)
]]
function PermissionClient.showObject(part)
	if not part:IsA("BasePart") then return end
	if not hiddenObjects[part] then return end -- Not hidden

	-- Restore original transparency
	part.Transparency = hiddenObjects[part]
	hiddenObjects[part] = nil

	-- Restore collisions
	if part:GetAttribute("WasCanCollide") then
		part.CanCollide = true
		part:SetAttribute("WasCanCollide", nil)
	end
end

--[[
	Apply hide filters to all existing objects in all plots
]]
function PermissionClient.applyAllHideFilters()
	local folders = getAllPlacedObjectsFolders()

	for _, data in ipairs(folders) do
		local folder = data.folder
		local plotPart = data.plotPart

		-- Get the plot owner (using helper that checks both attribute and cache)
		local plotOwnerId = getPlotOwnerId(plotPart)
		if not plotOwnerId then
			print("[PermissionClient] No owner found for plot:", plotPart.Name)
			continue
		end

		-- Check if this plot owner is hidden
		local key = tostring(plotOwnerId)
		local perms = permissionCache[key]
		if perms and perms.hide then
			-- Hide all objects in this folder
			for _, object in ipairs(folder:GetChildren()) do
				if object:IsA("BasePart") then
					PermissionClient.hideObject(object)
				end
				for _, descendant in ipairs(object:GetDescendants()) do
					if descendant:IsA("BasePart") then
						PermissionClient.hideObject(descendant)
					end
				end
			end
			print("[PermissionClient] Applied hide filter to plot:", plotPart.Name, "owner:", plotOwnerId)
		end
	end

	print("[PermissionClient] Applied all hide filters")
end

-- ============================================================================
-- UTILITY
-- ============================================================================

--[[
	Get current hide status for a player
]]
function PermissionClient.isPlayerHidden(targetUserId)
	local key = tostring(targetUserId)
	local perms = permissionCache[key]
	return perms and perms.hide or false
end

--[[
	Get all permissions for a player
]]
function PermissionClient.getPermissions(targetUserId)
	local key = tostring(targetUserId)
	return permissionCache[key] or { hide = false, restrict = false, build = false }
end

-- ============================================================================
-- BUILD PERMISSION GRID/WIREFRAME FUNCTIONS
-- ============================================================================

--[[
	Helper to get plot part by owner ID
]]
local function getPlotPartByOwnerId(ownerUserId)
	local plotsFolder = workspace:FindFirstChild("PlayerPlots")
		or workspace:FindFirstChild("PlayersPlots")
	if not plotsFolder then return nil end

	for _, plot in ipairs(plotsFolder:GetChildren()) do
		local ownerId = plot:GetAttribute("OwnerId")
		if not ownerId then
			ownerId = plotOwnershipCache[plot.Name]
		end
		if ownerId == ownerUserId then
			return plot
		end
	end
	return nil
end

--[[
	Show grid and add wireframes for a plot where we have build permission
]]
function PermissionClient.showBuildPermittedGrid(plotOwnerId)
	buildPermittedPlots[plotOwnerId] = true

	local plotPart = getPlotPartByOwnerId(plotOwnerId)
	if not plotPart then
		print("[PermissionClient] Could not find plot for owner:", plotOwnerId)
		return
	end

	-- Show grid (if grid display is enabled)
	if gridDisplayEnabled and PlotClient then
		PlotClient.setPlotGridVisible(plotPart, true)
	end

	-- Add wireframes to existing objects on this plot
	local placedFolder = plotPart:FindFirstChild("PlacedObjects")
	if placedFolder and BlockWireframes then
		for _, object in ipairs(placedFolder:GetChildren()) do
			if object:GetAttribute("ObjectId") then
				BlockWireframes.addWireframe(object)
			end
		end
	end

	print("[PermissionClient] Showing grid + wireframes for plot owner:", plotOwnerId)
end

--[[
	Hide grid and remove wireframes for a plot where permission was revoked
]]
function PermissionClient.hideBuildPermittedGrid(plotOwnerId)
	local plotPart = getPlotPartByOwnerId(plotOwnerId)
	if plotPart then
		-- Hide grid
		if PlotClient then
			PlotClient.setPlotGridVisible(plotPart, false)
		end

		-- Remove wireframes from objects on this plot
		local placedFolder = plotPart:FindFirstChild("PlacedObjects")
		if placedFolder and BlockWireframes then
			for _, object in ipairs(placedFolder:GetChildren()) do
				local objectId = object:GetAttribute("ObjectId")
				if objectId then
					BlockWireframes.removeWireframe(objectId)
				end
			end
		end
	end

	buildPermittedPlots[plotOwnerId] = nil
	print("[PermissionClient] Hiding grid + wireframes for plot owner:", plotOwnerId)
end

--[[
	Toggle grid visibility for all permitted plots (called by P key handler)
]]
function PermissionClient.toggleBuildPermittedGrids(enabled)
	gridDisplayEnabled = enabled
	for ownerUserId, _ in pairs(buildPermittedPlots) do
		local plotPart = getPlotPartByOwnerId(ownerUserId)
		if plotPart and PlotClient then
			PlotClient.setPlotGridVisible(plotPart, enabled)
		end
	end
	-- Note: BlockWireframes.toggle() is called separately in init.lua
end

--[[
	Check if we have build permission on a plot (used by PlotClient for wireframes)
]]
function PermissionClient.isPlotPermitted(plotOwnerId)
	return buildPermittedPlots[plotOwnerId] == true
end

--[[
	Get list of all permitted plot owner IDs
]]
function PermissionClient.getPermittedPlotOwners()
	local owners = {}
	for ownerUserId, _ in pairs(buildPermittedPlots) do
		table.insert(owners, ownerUserId)
	end
	return owners
end

--[[
	Get plot part for a permitted plot by owner ID
]]
function PermissionClient.getPermittedPlotPart(ownerUserId)
	if not buildPermittedPlots[ownerUserId] then
		return nil
	end
	return getPlotPartByOwnerId(ownerUserId)
end

--[[
	Check if a world position is inside any permitted plot
	Returns: isPermitted, plotPart, plotOwnerId (or nil if not in any permitted plot)
]]
function PermissionClient.isPositionInPermittedPlot(position)
	for ownerUserId, _ in pairs(buildPermittedPlots) do
		local plotPart = getPlotPartByOwnerId(ownerUserId)
		if plotPart then
			-- Find the Limit part or use the plot part itself
			local boundsPart = plotPart:FindFirstChild("Limit")
			if not boundsPart or not boundsPart:IsA("BasePart") then
				boundsPart = plotPart:FindFirstChildWhichIsA("BasePart")
			end

			if boundsPart then
				-- Check if position is within this plot's XZ bounds
				local relativePos = boundsPart.CFrame:PointToObjectSpace(position)
				local halfSize = boundsPart.Size / 2

				local inXZ = math.abs(relativePos.X) <= halfSize.X
					and math.abs(relativePos.Z) <= halfSize.Z

				-- Check if above the plot floor
				local plotFloorY = boundsPart.Position.Y + (boundsPart.Size.Y / 2)
				local aboveFloor = position.Y >= plotFloorY

				if inXZ and aboveFloor then
					return true, plotPart, ownerUserId
				end
			end
		end
	end
	return false, nil, nil
end

--[[
	Get grid origin for a permitted plot
	Returns: {X, Y, Z} grid origin or nil if not permitted
]]
function PermissionClient.getPermittedPlotGridOrigin(ownerUserId)
	if not buildPermittedPlots[ownerUserId] then
		return nil
	end

	local plotPart = getPlotPartByOwnerId(ownerUserId)
	if not plotPart then
		return nil
	end

	-- Find the Limit part or use the plot part itself
	local boundsPart = plotPart:FindFirstChild("Limit")
	if not boundsPart or not boundsPart:IsA("BasePart") then
		boundsPart = plotPart:FindFirstChildWhichIsA("BasePart")
	end

	if not boundsPart then
		return nil
	end

	-- Calculate grid origin (same logic as BuildRegion.set)
	return {
		X = boundsPart.Position.X - (boundsPart.Size.X / 2),
		Y = boundsPart.Position.Y + (boundsPart.Size.Y / 2),
		Z = boundsPart.Position.Z - (boundsPart.Size.Z / 2)
	}
end

-- Module is initialized by BuildingSystem/init.lua calling PermissionClient.initialize()

-- ============================================================================
-- DEBUG HELPERS
-- ============================================================================

--[[
	Internal: Get hidden objects table for debugging/monitoring
	@return hiddenObjects table reference
]]
function PermissionClient._getHiddenObjects()
	return hiddenObjects
end

--[[
	Internal: Get build permitted plots table for debugging/monitoring
	@return buildPermittedPlots table reference
]]
function PermissionClient._getBuildPermittedPlots()
	return buildPermittedPlots
end

return PermissionClient
