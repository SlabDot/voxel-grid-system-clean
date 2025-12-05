--[[
	Network Setup - Server Script
	Creates RemoteEvents and RemoteFunctions for multiplayer communication

	Run this once on server start to set up networking infrastructure
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Create Remotes folder if it doesn't exist
local remotesFolder = ReplicatedStorage:FindFirstChild("Remotes")
if not remotesFolder then
	remotesFolder = Instance.new("Folder")
	remotesFolder.Name = "Remotes"
	remotesFolder.Parent = ReplicatedStorage
end

-- Helper function to create RemoteEvent if it doesn't exist
local function createRemoteEvent(name)
	local existing = remotesFolder:FindFirstChild(name)
	if existing then
		return existing
	end

	local remote = Instance.new("RemoteEvent")
	remote.Name = name
	remote.Parent = remotesFolder
	return remote
end

-- Helper function to create RemoteFunction if it doesn't exist
local function createRemoteFunction(name)
	local existing = remotesFolder:FindFirstChild(name)
	if existing then
		return existing
	end

	local remote = Instance.new("RemoteFunction")
	remote.Name = name
	remote.Parent = remotesFolder
	return remote
end

-- ==================== PLACEMENT EVENTS ====================
-- Client -> Server: Request to place an object
createRemoteEvent("PlaceObject")

-- Client -> Server: Request to remove an object
createRemoteEvent("RemoveObject")

-- Client -> Server: Request to destroy a layer block
createRemoteEvent("DestroyBlock")

-- Client -> Server: Request to configure a block (color/material)
createRemoteEvent("ConfigureBlock")

-- Server -> All Clients: Block was destroyed (for syncing)
createRemoteEvent("BlockDestroyed")

-- Server -> All Clients: Object was placed (for syncing)
createRemoteEvent("ObjectPlaced")

-- Server -> All Clients: Object was removed (for syncing)
createRemoteEvent("ObjectRemoved")

-- Server -> All Clients: All objects on a plot were cleared (bulk clear for slot switching)
createRemoteEvent("PlotCleared")

-- Server -> All Clients: Block was configured (for syncing)
createRemoteEvent("BlockConfigured")

-- ==================== PLOT EVENTS ====================
-- Client -> Server: Request to claim a plot
createRemoteEvent("ClaimPlot")

-- Client -> Server: Request to leave current plot
createRemoteEvent("LeavePlot")

-- Server -> All Clients: Plot ownership changed
createRemoteEvent("PlotOwnershipChanged")

-- Server -> Client: Initial plot data when joining
createRemoteEvent("InitializePlotData")

-- ==================== REMOTE FUNCTIONS ====================
-- Client -> Server: Get list of available plots
createRemoteFunction("GetAvailablePlots")

-- Client -> Server: Get all placed objects on a plot (for loading)
createRemoteFunction("GetPlotObjects")

-- Client -> Server: Check if placement is valid (server authority)
createRemoteFunction("ValidatePlacement")

-- ==================== SAVE SYSTEM EVENTS ====================
-- Client -> Server: Get all save slot info
createRemoteFunction("GetSaveSlots")

-- Client -> Server: Save current build to slot
createRemoteFunction("SaveToSlot")

-- Client -> Server: Load slot to current build
createRemoteFunction("LoadFromSlot")

-- Client -> Server: Delete a save slot
createRemoteFunction("DeleteSlot")

-- Client -> Server: Rename a save slot
createRemoteFunction("RenameSlot")

-- Client -> Server: Check premium status
createRemoteFunction("CanAccessPremiumSlots")

-- Server -> Client: Notify slot data changed
createRemoteEvent("SlotDataChanged")

-- Client -> Server: Clear all objects from plot
createRemoteFunction("ClearPlot")

-- Client -> Server: Set active save slot
createRemoteFunction("SetActiveSlot")

-- Client -> Server: Purchase slot 3
createRemoteFunction("PurchaseSlot3")

-- ==================== PLAYER STATS EVENTS ====================
-- Client -> Server: Get player's stats
createRemoteFunction("GetPlayerStats")

-- Server -> Client: Stats were updated
createRemoteEvent("StatsUpdated")

-- Client -> Server: Like another player's plot
createRemoteEvent("LikePlot")

-- ==================== PERMISSION/MANAGE EVENTS ====================
-- Client -> Server: Get all permissions for player's plot
createRemoteFunction("GetPlotPermissions")

-- Client -> Server: Set a permission (targetUserId, permType, value)
createRemoteFunction("SetPlotPermission")

-- Client -> Server: Get list of online players
createRemoteFunction("GetOnlinePlayers")

-- Server -> Client: Permission changed notification
createRemoteEvent("PermissionChanged")

-- Client -> Server: Get list of plot owners who gave us build permission
createRemoteFunction("GetBuildPermittedPlots")

-- ==================== DEBUG/MONITORING EVENTS ====================
-- Client -> Server: Get DataStore statistics and recent events
createRemoteFunction("DebugGetDataStoreStats")

-- Server -> Client: Real-time DataStore event notification
createRemoteEvent("DebugDataStoreEvent")

-- Client -> Server: Toggle debug panel listener
createRemoteEvent("DebugToggleListener")

-- ==================== SETTINGS EVENTS ====================
-- Client -> Server: Get player settings
createRemoteFunction("GetPlayerSettings")

-- Client -> Server: Update a single setting
createRemoteFunction("UpdatePlayerSetting")

-- Server -> Client: Settings changed notification
createRemoteEvent("SettingsChanged")

print("[NetworkSetup] Remote events and functions created successfully!")
print("Available Remotes:")
for _, remote in ipairs(remotesFolder:GetChildren()) do
	print("  -", remote.Name, "(" .. remote.ClassName .. ")")
end
