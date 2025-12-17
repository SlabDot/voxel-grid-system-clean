--[[
	Building System
	Main controller for block placement and removal

	Features:
	- Mouse-based placement with grid snapping
	- Rotation support (via UI)
	- Visual preview with collision detection
	- Multiplayer support with plot-based permissions

	Controls (handled by UI layer):
	- R, C, Q = Action buttons (GridBuilderUI)
	- P = Toggle Grid
	- X = Remove Mode
	- ESC = Cancel
]]

local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Load modules (organized in subfolders)
local BuildState = require(script.Core.BuildState)
local BlockWireframes = require(script.Core.BlockWireframes)

local PlaceMode = require(script.Modes.PlaceMode)
local RemoveMode = require(script.Modes.RemoveMode)
local CopyMode = require(script.Modes.CopyMode)
local ConfigMode = require(script.Modes.ConfigMode)

local BuildRegion = require(script.Plot.BuildRegion)
local PlotClient = require(script.Plot.PlotClient)
local PermissionClient = require(script.Plot.PermissionClient)

local GridVisualizer = BuildState.GridVisualizer

-- Set cross-references to avoid circular require issues
PlotClient.setPermissionClient(PermissionClient)

-- Initialize multiplayer
PlotClient.initialize()

-- Initialize permission client (for hide/restrict/build permissions)
PermissionClient.initialize()

-- Initialize build region (single-player)
BuildRegion.autoDetect()

-- Listen for placement failures from server (for currency errors, etc.)
local Remotes = ReplicatedStorage:WaitForChild("Remotes", 10)
if Remotes then
	local PlacementFailedEvent = Remotes:FindFirstChild("PlacementFailed")
	if PlacementFailedEvent then
		PlacementFailedEvent.OnClientEvent:Connect(function(data)
			local reason = data and data.reason or "Placement failed"

			-- Use UIFramework Toast if available
			local UIFramework = ReplicatedStorage:FindFirstChild("UIFramework")
			local Toast = nil
			if UIFramework then
				local success, framework = pcall(require, UIFramework:FindFirstChild("UIFramework"))
				if success and framework and framework.Toast then
					Toast = framework.Toast
				end
			end

			-- Check for insufficient funds error
			if reason:match("^NOT_ENOUGH_COINS:") then
				local parts = reason:split(":")
				local required = tonumber(parts[2]) or 0
				local current = tonumber(parts[3]) or 0
				if Toast then
					Toast.error("Not enough coins! Need " .. required .. " (have " .. current .. ")", 3)
				end
			elseif reason == "AMOUNT_MODE_NOT_IMPLEMENTED" then
				if Toast then
					Toast.error("Block inventory system coming soon!", 3)
				end
			else
				-- Generic error
				if Toast then
					Toast.error(reason, 3)
				end
			end
		end)
	end

	-- Shared debounce state for batching refund toasts (used by both ObjectRemoved and BulkRefund)
	local Players = game:GetService("Players")
	local localPlayer = Players.LocalPlayer

	local pendingRefund = 0
	local refundDebounceThread = nil
	local REFUND_DEBOUNCE_TIME = 0.8 -- seconds to wait before showing toast

	-- Helper function to show refund toast with debouncing
	local function queueRefundToast(amount)
		if amount <= 0 then return end

		-- Accumulate refund amount
		pendingRefund = pendingRefund + amount

		-- Cancel existing debounce thread if any
		if refundDebounceThread then
			task.cancel(refundDebounceThread)
		end

		-- Start new debounce thread
		refundDebounceThread = task.delay(REFUND_DEBOUNCE_TIME, function()
			if pendingRefund > 0 then
				local UIFramework = ReplicatedStorage:FindFirstChild("UIFramework")
				if UIFramework then
					local success, framework = pcall(require, UIFramework:FindFirstChild("UIFramework"))
					if success and framework and framework.Toast then
						framework.Toast.success("+" .. pendingRefund .. " coins refunded", 2)
					end
				end
				pendingRefund = 0
			end
			refundDebounceThread = nil
		end)
	end

	-- Listen for object removals to show refund toast (with debouncing)
	local ObjectRemovedEvent = Remotes:FindFirstChild("ObjectRemoved")
	if ObjectRemovedEvent then
		ObjectRemovedEvent.OnClientEvent:Connect(function(data)
			-- Only track refunds for the player who removed the block
			if data.removedBy == localPlayer.UserId and data.refundAmount and data.refundAmount > 0 then
				queueRefundToast(data.refundAmount)
			end
		end)
	end

	-- Listen for bulk refund events (Clear All, Load Slot, etc.)
	local BulkRefundEvent = Remotes:FindFirstChild("BulkRefund")
	if BulkRefundEvent then
		BulkRefundEvent.OnClientEvent:Connect(function(data)
			if data.refundAmount and data.refundAmount > 0 then
				queueRefundToast(data.refundAmount)
			end
		end)
	end
end

-- Input handling
UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end

	-- Toggle grid (P) - toggles plot grid, block wireframes, and preview wireframe
	if input.KeyCode == Enum.KeyCode.P then
		GridVisualizer.toggle()
		BlockWireframes.toggle()  -- Toggle 4x4x4 grid on all placed blocks
		if BuildState.isPlacing then
			PlaceMode.toggleFootprint()  -- Toggle preview wireframe
		end
		-- Also toggle grids for plots where we have build permission
		local isGridVisible = GridVisualizer.isVisible()
		PermissionClient.toggleBuildPermittedGrids(isGridVisible)
		return
	end

	-- Toggle remove mode (X)
	if input.KeyCode == Enum.KeyCode.X then
		if BuildState.isRemoving then
			RemoveMode.cancel()
			-- Notify UI
			if _G.BuildingUICallback then
				_G.BuildingUICallback("deselect")
			end
		else
			-- Cancel placement if active
			if BuildState.isPlacing then
				PlaceMode.cancel()
			end
			RemoveMode.start()
			-- Notify UI
			if _G.BuildingUICallback then
				_G.BuildingUICallback("remove")
			end
		end
		return
	end

	-- Placement mode controls
	if BuildState.isPlacing then
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			PlaceMode.confirm()
		elseif input.KeyCode == Enum.KeyCode.Escape then
			PlaceMode.cancel()
		end
		return
	end

	-- Remove mode controls
	if BuildState.isRemoving then
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			RemoveMode.confirmRemoval()
		elseif input.KeyCode == Enum.KeyCode.Escape then
			RemoveMode.cancel()
		end
		return
	end

	-- Copy mode controls
	if CopyMode.isActive() then
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			local template, metadata, err = CopyMode.confirmCopy()
			if template then
				CopyMode.cancel()
				-- Notify UI about the copied block (with metadata)
				if _G.BuildingCopyCallback then
					_G.BuildingCopyCallback(template, metadata)
				end
			elseif err then
				warn(err)
			end
		elseif input.KeyCode == Enum.KeyCode.Escape then
			CopyMode.cancel()
			if _G.BuildingCopyCallback then
				_G.BuildingCopyCallback(nil) -- Signal copy cancelled
			end
		end
		return
	end

	-- Config mode controls
	if ConfigMode.isActive() then
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			local block = ConfigMode.confirmConfig()
			if block then
				-- Notify UI to open config popup
				if _G.BuildingConfigCallback then
					_G.BuildingConfigCallback(block)
				end
			end
		elseif input.KeyCode == Enum.KeyCode.Escape then
			ConfigMode.cancel()
			if _G.BuildingUICallback then
				_G.BuildingUICallback("deselect")
			end
		end
		return
	end
end)

-- Public API
local BuildingSystem = {
	-- Placement
	startPlacement = PlaceMode.start,
	cancelPlacement = PlaceMode.cancel,
	rotate = PlaceMode.rotate,

	-- Removal
	startRemoveMode = RemoveMode.start,
	cancelRemoveMode = RemoveMode.cancel,

	-- Copy mode
	startCopyMode = CopyMode.start,
	cancelCopyMode = CopyMode.cancel,
	isCopying = CopyMode.isActive,

	-- Config mode
	startConfigMode = ConfigMode.start,
	cancelConfigMode = ConfigMode.cancel,
	isConfiguring = ConfigMode.isActive,

	-- Plot management (multiplayer)
	claimPlot = PlotClient.claimPlot,
	leavePlot = PlotClient.leavePlot,
	getAvailablePlots = PlotClient.getAvailablePlots,

	-- Build region
	setBuildRegion = BuildRegion.set,

	-- State access
	isPlacing = function() return BuildState.isPlacing end,
	isRemoving = function() return BuildState.isRemoving end,
	isMultiplayer = function() return BuildState.isMultiplayer end,
	getCurrentPlotId = function() return BuildState.currentPlotId end,
}

-- Expose API globally
_G.PlacementSystem = BuildingSystem -- Backwards compatibility
_G.BuildingSystem = BuildingSystem

-- Initialize wireframes for any existing placed objects (loaded from datastore)
task.defer(function()
	task.wait(1)  -- Wait for objects to load from datastore
	local placedFolder = workspace:FindFirstChild("PlacedObjects")
	if placedFolder then
		local count = 0
		for _, object in ipairs(placedFolder:GetChildren()) do
			if object:GetAttribute("ObjectId") then
				BlockWireframes.addWireframe(object)
				count = count + 1
			end
		end
		if count > 0 then
			print("[BlockWireframes] Added wireframes to", count, "existing objects")
		end
	end
end)

print("Building System loaded! (Multiplayer:", BuildState.isMultiplayer and "ENABLED" or "DISABLED", ")")
print("API: _G.BuildingSystem.startPlacement(object)")
print("API: _G.BuildingSystem.startRemoveMode()")
print("API: _G.BuildingSystem.claimPlot(plotId)")
print("Controls: P = Toggle Grid | X = Remove Mode | ESC = Cancel")
print("UI Controls (R/C/Q): Handled by GridBuilderUI")

return BuildingSystem
