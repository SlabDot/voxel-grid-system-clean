--[[
	Plot Auto-Assign System
	Automatically assigns players to an available plot when they join
]]

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Wait for PlotManager
local PlotManager = require(ServerStorage:WaitForChild("PlotSystem"):WaitForChild("PlotManager"))

-- Initialize plots
PlotManager.initialize()

-- Wait for remotes
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local InitializePlotData = Remotes:WaitForChild("InitializePlotData")
local ClaimPlot = Remotes:WaitForChild("ClaimPlot")
local LeavePlot = Remotes:WaitForChild("LeavePlot")
local GetAvailablePlots = Remotes:WaitForChild("GetAvailablePlots")

--[[
	Teleports player to their plot's spawn point
]]
local function teleportToPlot(player, plot)
	local character = player.Character
	if not character then return end

	local humanoidRootPart = character:FindFirstChild("HumanoidRootPart")
	if not humanoidRootPart then return end

	-- Calculate spawn position
	local spawnPos

	-- Priority: spawnPart > limitPart > bounds > floorPart
	if plot.spawnPart then
		-- Spawn part can be a Model or BasePart
		if plot.spawnPart:IsA("BasePart") then
			spawnPos = plot.spawnPart.Position + Vector3.new(0, 3, 0)
		elseif plot.spawnPart:IsA("Model") then
			-- Get position from model's primary part or first BasePart
			local spawnBasePart = plot.spawnPart.PrimaryPart or plot.spawnPart:FindFirstChildWhichIsA("BasePart")
			if spawnBasePart then
				spawnPos = spawnBasePart.Position + Vector3.new(0, 3, 0)
			end
		end
	end

	-- Fallback positions
	if not spawnPos then
		if plot.limitPart and plot.limitPart:IsA("BasePart") then
			spawnPos = plot.limitPart.Position + Vector3.new(0, 5, 0)
		elseif plot.bounds then
			local centerX = (plot.bounds.minX + plot.bounds.maxX) / 2
			local centerZ = (plot.bounds.minZ + plot.bounds.maxZ) / 2
			spawnPos = Vector3.new(centerX, plot.gridOriginY + 3, centerZ)
		elseif plot.floorPart and plot.floorPart:IsA("BasePart") then
			spawnPos = plot.floorPart.Position + Vector3.new(0, 5, 0)
		else
			warn("[PlotAutoAssign] Could not find spawn position for plot:", plot.id)
			return
		end
	end

	humanoidRootPart.CFrame = CFrame.new(spawnPos)
	print("[PlotAutoAssign] Teleported", player.Name, "to plot:", plot.id)
end

--[[
	Assigns an available plot to a player
]]
local function assignPlotToPlayer(player)
	-- Get available plots
	local availablePlots = PlotManager.getAvailablePlots()

	if #availablePlots == 0 then
		warn("[PlotAutoAssign] No available plots for", player.Name)
		return false
	end

	-- Pick the first available plot
	local plotInfo = availablePlots[1]
	local success, message = PlotManager.claimPlot(player, plotInfo.id)

	if success then
		print("[PlotAutoAssign] Assigned", player.Name, "to plot:", plotInfo.id)

		-- Get the full plot data for teleporting
		local plot = PlotManager.getPlot(plotInfo.id)

		-- Ensure PlacedObjects folder exists for this plot
		local plotsFolder = workspace:FindFirstChild("PlayerPlots")
			or workspace:FindFirstChild("PlayersPlots")
		if plotsFolder then
			local plotPart = plotsFolder:FindFirstChild(plot.id)
			if plotPart and not plotPart:FindFirstChild("PlacedObjects") then
				local folder = Instance.new("Folder")
				folder.Name = "PlacedObjects"
				folder.Parent = plotPart
				print("[PlotAutoAssign] Created PlacedObjects folder for plot:", plot.id)
			end
		end

		-- Wait for character then teleport
		local character = player.Character or player.CharacterAdded:Wait()
		task.wait(0.5) -- Small delay for character to fully load
		teleportToPlot(player, plot)

		-- Send plot data to client (must match PlacementHandler format)
		InitializePlotData:FireClient(player, {
			plotId = plot.id,
			gridOriginX = plot.gridOriginX or 0,
			gridOriginY = plot.gridOriginY,
			gridOriginZ = plot.gridOriginZ or 0,
			cellsX = plot.cellsX,
			cellsY = plot.cellsY,
			cellsZ = plot.cellsZ,
			hasPreMadeGrid = plot.hasPreMadeGrid,
			bounds = plot.bounds,
			objects = PlotManager.getPlotObjects(plot.id)
		})

		return true
	else
		warn("[PlotAutoAssign] Failed to assign plot to", player.Name, "-", message)
		return false
	end
end

-- Auto-assign on player join
Players.PlayerAdded:Connect(function(player)
	-- Wait a moment for everything to load
	task.wait(1)
	assignPlotToPlayer(player)

	-- Also handle respawning - teleport back to plot
	player.CharacterAdded:Connect(function(character)
		task.wait(0.5)
		local plot = PlotManager.getPlayerPlot(player)
		if plot then
			teleportToPlot(player, plot)
		end
	end)
end)

-- NOTE: Manual plot claiming, leaving, and GetAvailablePlots are handled by PlacementHandler.lua
-- This avoids duplicate event handlers and ensures consistent data format

-- Assign plots to any players already in game (for Studio testing)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(function()
		assignPlotToPlayer(player)
	end)
end

print("[PlotAutoAssign] System loaded!")
