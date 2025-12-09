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

-- Load modules
local parentScript = script.Parent
local BuildState = require(parentScript.BuildState)
local BuildRegion = require(parentScript.BuildRegion)
local PlaceMode = require(parentScript.PlaceMode)
local RemoveMode = require(parentScript.RemoveMode)
local CopyMode = require(parentScript.CopyMode)
local ConfigMode = require(parentScript.ConfigMode)
local PlotClient = require(parentScript.PlotClient)
local BlockWireframes = require(parentScript.BlockWireframes)
local PermissionClient = require(parentScript.PermissionClient)

local GridVisualizer = BuildState.GridVisualizer

-- Set cross-references to avoid circular require issues
PlotClient.setPermissionClient(PermissionClient)

-- Initialize multiplayer
PlotClient.initialize()

-- Initialize permission client (for hide/restrict/build permissions)
PermissionClient.initialize()

-- Initialize build region (single-player)
BuildRegion.autoDetect()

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
