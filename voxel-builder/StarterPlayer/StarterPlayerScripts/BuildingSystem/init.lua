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
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

-- FPS Counter
local fpsLabel = nil
local fpsConnection = nil
local fpsVisible = false
local frameCount = 0
local lastFpsUpdate = 0

local function createFpsCounter()
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "FPSCounter"
	screenGui.ResetOnSpawn = false
	screenGui.DisplayOrder = 999
	screenGui.Parent = playerGui

	fpsLabel = Instance.new("TextLabel")
	fpsLabel.Name = "FPSLabel"
	fpsLabel.Size = UDim2.new(0, 120, 0, 30)
	fpsLabel.Position = UDim2.new(0, 10, 0, 10)
	fpsLabel.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
	fpsLabel.BackgroundTransparency = 0.3
	fpsLabel.TextColor3 = Color3.fromRGB(0, 255, 100)
	fpsLabel.TextSize = 16
	fpsLabel.Font = Enum.Font.RobotoMono
	fpsLabel.Text = "FPS: --"
	fpsLabel.TextXAlignment = Enum.TextXAlignment.Left
	fpsLabel.Visible = false
	fpsLabel.Parent = screenGui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = fpsLabel

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 8)
	padding.Parent = fpsLabel

	-- Update FPS every 0.5 seconds
	fpsConnection = RunService.RenderStepped:Connect(function()
		frameCount = frameCount + 1
		local now = tick()
		if now - lastFpsUpdate >= 0.5 then
			local fps = math.floor(frameCount / (now - lastFpsUpdate))
			fpsLabel.Text = "FPS: " .. fps

			-- Color code: green > 50, yellow 30-50, red < 30
			if fps >= 50 then
				fpsLabel.TextColor3 = Color3.fromRGB(0, 255, 100)
			elseif fps >= 30 then
				fpsLabel.TextColor3 = Color3.fromRGB(255, 200, 0)
			else
				fpsLabel.TextColor3 = Color3.fromRGB(255, 80, 80)
			end

			frameCount = 0
			lastFpsUpdate = now
		end
	end)
end

local function toggleFpsCounter()
	if not fpsLabel then
		createFpsCounter()
	end
	fpsVisible = not fpsVisible
	fpsLabel.Visible = fpsVisible
	print("[FPS] Counter:", fpsVisible and "ON" or "OFF")
end

-- Load modules from organized subfolders
-- Core: State management and utilities
local BuildState = require(script.Core.BuildState)
local BlockWireframes = require(script.Core.BlockWireframes)
local DebugProfiler = require(script.Core.DebugProfiler)

-- Modes: Building interaction modes
local PlaceMode = require(script.Modes.PlaceMode)
local RemoveMode = require(script.Modes.RemoveMode)
local CopyMode = require(script.Modes.CopyMode)
local ConfigMode = require(script.Modes.ConfigMode)

-- Plot: Multiplayer and permission management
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

-- Input handling
UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end

	-- Toggle FPS counter (F3)
	if input.KeyCode == Enum.KeyCode.F3 then
		toggleFpsCounter()
		return
	end

	-- Toggle Debug Profiler (F4)
	if input.KeyCode == Enum.KeyCode.F4 then
		DebugProfiler.toggle()
		return
	end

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
print("Controls: P = Toggle Grid | X = Remove Mode | F3 = FPS | F4 = Profiler | ESC = Cancel")
print("UI Controls (R/C/Q): Handled by GridBuilderUI")

return BuildingSystem
