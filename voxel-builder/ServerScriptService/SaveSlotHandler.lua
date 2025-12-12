--[[
	SaveSlotHandler - Server Script
	Wires up RemoteFunctions to DataManager.PlotSave

	Handles all save slot network communication between client and server.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

-- Wait for dependencies - use new DataManager
local DataManager = require(script.Parent.DataManager.Main)
local PlotSaveManager = DataManager.PlotSave
local PlayerStatsManager = DataManager.PlayerStats

-- Initialize PlotBoardManager (sets up _G.PlotBoardManager)
local PlotBoardManager = require(script.Parent:WaitForChild("PlotBoardManager"))

-- Initialize LeaderboardManager (sets up _G.LeaderboardManager)
local LeaderboardManager = require(script.Parent:WaitForChild("LeaderboardManager"))

-- Initialize PlotIconManager (sets up _G.PlotIconManager)
local PlotIconManager = require(script.Parent:WaitForChild("PlotIconManager"))

-- Legacy alias for backwards compatibility
local SaveSlotManager = PlotSaveManager

-- Wait for remotes folder
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

-- ============================================================================
-- REMOTE HANDLERS
-- ============================================================================

-- GetSaveSlots - Get all slot info for the player
local GetSaveSlots = Remotes:WaitForChild("GetSaveSlots")
GetSaveSlots.OnServerInvoke = function(player)
	return SaveSlotManager.getSlotInfo(player)
end

-- SaveToSlot - Save current build to a slot
local SaveToSlot = Remotes:WaitForChild("SaveToSlot")
SaveToSlot.OnServerInvoke = function(player, slotIndex, name)
	-- Validate inputs
	if type(slotIndex) ~= "number" then
		return false, "Invalid slot index"
	end

	if name ~= nil and type(name) ~= "string" then
		return false, "Invalid name"
	end

	local success, err = SaveSlotManager.saveToSlot(player, slotIndex, name)

	-- Notify client of changes
	if success then
		local SlotDataChanged = Remotes:FindFirstChild("SlotDataChanged")
		if SlotDataChanged then
			SlotDataChanged:FireClient(player, slotIndex)
		end
	end

	return success, err
end

-- LoadFromSlot - Load a slot to current build
local LoadFromSlot = Remotes:WaitForChild("LoadFromSlot")
LoadFromSlot.OnServerInvoke = function(player, slotIndex)
	-- Validate inputs
	if type(slotIndex) ~= "number" then
		return false, "Invalid slot index"
	end

	-- Save dirty data before switching slots
	local DataStoreCore = require(script.Parent:WaitForChild("DataManager"):WaitForChild("DataStoreCore"))
	if DataStoreCore.isDirty(player) then
		local cachedData = DataStoreCore.getCachedData(player)
		if cachedData then
			print("[SaveSlotHandler] Saving dirty data before slot switch for", player.Name)
			DataStoreCore.savePlayerData(player, cachedData)
			DataStoreCore.clearDirty(player)
		end
	end

	return SaveSlotManager.loadFromSlot(player, slotIndex)
end

-- DeleteSlot - Delete a save slot
local DeleteSlot = Remotes:WaitForChild("DeleteSlot")
DeleteSlot.OnServerInvoke = function(player, slotIndex)
	-- Validate inputs
	if type(slotIndex) ~= "number" then
		return false, "Invalid slot index"
	end

	local success, err = SaveSlotManager.deleteSlot(player, slotIndex)

	-- Notify client of changes
	if success then
		local SlotDataChanged = Remotes:FindFirstChild("SlotDataChanged")
		if SlotDataChanged then
			SlotDataChanged:FireClient(player, slotIndex)
		end
	end

	return success, err
end

-- RenameSlot - Rename a save slot
local RenameSlot = Remotes:WaitForChild("RenameSlot")
RenameSlot.OnServerInvoke = function(player, slotIndex, newName)
	-- Validate inputs
	if type(slotIndex) ~= "number" then
		return false, "Invalid slot index"
	end

	if type(newName) ~= "string" then
		return false, "Invalid name"
	end

	local success, err = SaveSlotManager.renameSlot(player, slotIndex, newName)

	-- Notify client of changes
	if success then
		local SlotDataChanged = Remotes:FindFirstChild("SlotDataChanged")
		if SlotDataChanged then
			SlotDataChanged:FireClient(player, slotIndex)
		end
	end

	return success, err
end

-- CanAccessPremiumSlots - Check if player has premium access
local CanAccessPremiumSlots = Remotes:WaitForChild("CanAccessPremiumSlots")
CanAccessPremiumSlots.OnServerInvoke = function(player)
	return SaveSlotManager.canAccessSlot(player, 2) -- Check slot 2 (first premium slot)
end

-- ClearPlot - Clear all objects from player's plot
local ClearPlot = Remotes:WaitForChild("ClearPlot")
ClearPlot.OnServerInvoke = function(player)
	print("[SaveSlotHandler] ClearPlot called by", player.Name)

	-- Get player's plot
	local ServerStorage = game:GetService("ServerStorage")
	local PlotManager = require(ServerStorage:WaitForChild("PlotSystem"):WaitForChild("PlotManager"))

	local plot = PlotManager.getPlayerPlot(player)
	if not plot then
		return false, "No plot found"
	end

	print("[SaveSlotHandler] Found plot:", plot.id)

	-- Clear using PlacementHandler (pass player for refunds)
	if _G.PlacementHandler and _G.PlacementHandler.clearPlotObjects then
		local count, refundAmount = _G.PlacementHandler.clearPlotObjects(plot.id, player)
		print("[SaveSlotHandler] Cleared", count, "objects, refunded", refundAmount, "coins")
		return true, count, refundAmount
	else
		warn("[SaveSlotHandler] PlacementHandler.clearPlotObjects not found!")
		return false, "Clear function not available"
	end
end

-- SetActiveSlot - Set the active save slot for auto-save
local SetActiveSlot = Remotes:WaitForChild("SetActiveSlot")
SetActiveSlot.OnServerInvoke = function(player, slotIndex)
	-- Validate inputs
	if type(slotIndex) ~= "number" then
		return false, "Invalid slot index"
	end

	return SaveSlotManager.setActiveSlot(player, slotIndex)
end

-- PurchaseSlot3 - Purchase slot 3 (fake for now)
local PurchaseSlot3 = Remotes:WaitForChild("PurchaseSlot3")
PurchaseSlot3.OnServerInvoke = function(player)
	return SaveSlotManager.purchaseSlot3(player)
end

-- ============================================================================
-- PLAYER STATS HANDLERS
-- ============================================================================

-- GetPlayerStats - Get player's stats (coins, diamonds, likes, wins)
local GetPlayerStats = Remotes:WaitForChild("GetPlayerStats")
GetPlayerStats.OnServerInvoke = function(player)
	return PlayerStatsManager.getStats(player)
end

-- LikePlot - Player likes a plot (persistent - once per player per player)
local LikePlotEvent = Remotes:WaitForChild("LikePlot")
LikePlotEvent.OnServerEvent:Connect(function(player, targetPlotId)
	print("[SaveSlotHandler] ========== LIKE PLOT EVENT ==========")
	print("[SaveSlotHandler] LikePlot received from", player.Name, "(UserId:", player.UserId, ") for plot:", targetPlotId)

	-- Find target plot owner
	local ServerStorage = game:GetService("ServerStorage")
	local PlotManager = require(ServerStorage:WaitForChild("PlotSystem"):WaitForChild("PlotManager"))

	-- Get all plots and find the owner
	local targetUserId = nil
	local targetPlayer = nil

	-- Find who owns the target plot
	for _, p in ipairs(Players:GetPlayers()) do
		local plot = PlotManager.getPlayerPlot(p)
		if plot and plot.id == targetPlotId then
			targetUserId = p.UserId
			targetPlayer = p
			break
		end
	end

	if not targetUserId then
		warn("[SaveSlotHandler] Target plot not found:", targetPlotId)
		return
	end

	print("[SaveSlotHandler] Found plot owner:", targetPlayer.Name, "(UserId:", targetUserId, ")")

	-- Check if already liked this player (persistent check)
	print("[SaveSlotHandler] Checking if", player.Name, "already liked", targetPlayer.Name, "...")
	local alreadyLiked = PlayerStatsManager.hasLiked(player, targetUserId)
	print("[SaveSlotHandler] Already liked result:", alreadyLiked)

	if alreadyLiked then
		print("[SaveSlotHandler]", player.Name, "ALREADY liked", targetPlayer.Name, "- blocking")
		return
	end

	-- Record the like given (persistent)
	print("[SaveSlotHandler] Recording like...")
	local recordSuccess = PlayerStatsManager.recordLikeGiven(player, targetUserId)
	if not recordSuccess then
		warn("[SaveSlotHandler] Failed to record like! DataStore may not be enabled.")
	end

	-- Add like to target player
	local success, newLikes = PlayerStatsManager.addLike(targetPlayer)
	if success then
		print("[SaveSlotHandler]", player.Name, "liked", targetPlayer.Name, "'s plot. Total likes:", newLikes)

		-- Notify the target player
		local StatsUpdated = Remotes:FindFirstChild("StatsUpdated")
		if StatsUpdated then
			StatsUpdated:FireClient(targetPlayer, PlayerStatsManager.getStats(targetPlayer))
		end

		-- Update PlotBoard
		if _G.PlotBoardManager and _G.PlotBoardManager.refreshPlayerStats then
			_G.PlotBoardManager.refreshPlayerStats(targetPlayer)
		end
	end
	print("[SaveSlotHandler] ========== LIKE COMPLETE ==========")
end)

print("[SaveSlotHandler] Remote handlers connected!")
