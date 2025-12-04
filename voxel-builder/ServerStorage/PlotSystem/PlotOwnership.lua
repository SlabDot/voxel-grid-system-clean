--[[
	PlotOwnership Module
	Handles plot claiming, releasing, and permission checking
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local PlotOwnership = {}

-- Lazy-load PlotPermissionManager to avoid race conditions with _G
local _permissionManager = nil
local function getPermissionManager()
	if not _permissionManager then
		local PlotSystem = ServerStorage:FindFirstChild("PlotSystem")
		if PlotSystem then
			local module = PlotSystem:FindFirstChild("PlotPermissionManager")
			if module then
				_permissionManager = require(module)
			end
		end
	end
	return _permissionManager
end

--[[
	Claims a plot for a player
	@param plots - The plots table
	@param playerPlots - The playerPlots mapping table
	@param player - Player claiming the plot
	@param plotId - ID of the plot to claim
	@param updateVisualCallback - Function to update plot visual
	@return success, message
]]
function PlotOwnership.claimPlot(plots, playerPlots, player, plotId, updateVisualCallback)
	local plot = plots[plotId]

	if not plot then
		return false, "Plot not found"
	end

	if plot.owner then
		if plot.owner == player then
			return false, "You already own this plot"
		else
			return false, "Plot is already claimed by " .. plot.owner.Name
		end
	end

	-- Release any existing plot
	PlotOwnership.releasePlot(plots, playerPlots, player, updateVisualCallback)

	-- Assign plot to player
	plot.owner = player
	plot.ownerId = player.UserId
	playerPlots[player.UserId] = plotId

	-- Set OwnerId attribute on the plot part so clients can read it
	if plot.part then
		plot.part:SetAttribute("OwnerId", player.UserId)
		plot.part:SetAttribute("OwnerName", player.Name)
	end

	-- Update visual
	if updateVisualCallback then
		updateVisualCallback(plotId)
	end

	-- Fire event to notify clients
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if remotes then
		local event = remotes:FindFirstChild("PlotOwnershipChanged")
		if event then
			event:FireAllClients(plotId, player.UserId, player.Name)
		end
	end

	-- Update PlotBoard with player stats
	if _G.PlotBoardManager and _G.PlotBoardManager.updatePlotBoard then
		task.spawn(function()
			task.wait(0.5) -- Small delay to ensure data is ready
			_G.PlotBoardManager.updatePlotBoard(plot, player)
		end)
	end

	-- Create floating player icon above plot
	if _G.PlotIconManager and _G.PlotIconManager.createIcon then
		task.spawn(function()
			task.wait(0.5)
			_G.PlotIconManager.createIcon(plot, player)
		end)
	end

	print("[PlotOwnership]", player.Name, "claimed plot:", plotId)
	return true, "Plot claimed successfully!"
end

--[[
	Releases a player's plot
	@param plots - The plots table
	@param playerPlots - The playerPlots mapping table
	@param player - Player releasing their plot
	@param updateVisualCallback - Function to update plot visual
]]
function PlotOwnership.releasePlot(plots, playerPlots, player, updateVisualCallback)
	local plotId = playerPlots[player.UserId]
	if not plotId then
		return false, "You don't own a plot"
	end

	local plot = plots[plotId]
	if plot then
		plot.owner = nil
		plot.ownerId = nil

		-- Clear OwnerId attribute on the plot part
		if plot.part then
			plot.part:SetAttribute("OwnerId", nil)
			plot.part:SetAttribute("OwnerName", nil)
		end

		-- Update visual
		if updateVisualCallback then
			updateVisualCallback(plotId)
		end

		-- Fire event to notify clients
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		if remotes then
			local event = remotes:FindFirstChild("PlotOwnershipChanged")
			if event then
				event:FireAllClients(plotId, nil, nil)
			end
		end

		-- Clear PlotBoard
		if _G.PlotBoardManager and _G.PlotBoardManager.clearPlotBoard then
			_G.PlotBoardManager.clearPlotBoard(plot)
		end

		-- Remove floating player icon
		if _G.PlotIconManager and _G.PlotIconManager.removeIcon then
			_G.PlotIconManager.removeIcon(plotId)
		end
	end

	playerPlots[player.UserId] = nil
	print("[PlotOwnership]", player.Name, "released plot:", plotId)
	return true, "Plot released"
end

--[[
	Checks if a player can build at a position
	@param plots - The plots table
	@param player - Player attempting to build
	@param position - World position
	@param isPositionInPlotFunc - Function to check position in plot
	@return canBuild, plotId or nil, errorMessage
]]
function PlotOwnership.canBuildAt(plots, player, position, isPositionInPlotFunc)
	for plotId, plot in pairs(plots) do
		if isPositionInPlotFunc(position, plot) then
			if plot.owner == player then
				return true, plotId, nil
			elseif plot.owner then
				-- Check if player has build permission from plot owner
				local permManager = getPermissionManager()
				if permManager then
					local canBuild = permManager.canPlayerBuildOnPlot(player.UserId, plot.owner.UserId)
					if canBuild then
						return true, plotId, nil
					end
				end
				return false, plotId, "This plot belongs to " .. plot.owner.Name
			else
				return false, plotId, "You must claim this plot first"
			end
		end
	end

	return false, nil, "Not within any plot"
end

--[[
	Gets a player's current plot
	@param plots - The plots table
	@param playerPlots - The playerPlots mapping table
	@param player - Player to check
	@return plot or nil
]]
function PlotOwnership.getPlayerPlot(plots, playerPlots, player)
	local plotId = playerPlots[player.UserId]
	if plotId then
		return plots[plotId]
	end
	return nil
end

--[[
	Helper to get position and size from a plot
]]
local function getPlotPositionAndSize(plot)
	-- Priority: limitPart > floorPart > bounds calculation
	if plot.limitPart and plot.limitPart:IsA("BasePart") then
		return plot.limitPart.Position, plot.limitPart.Size
	elseif plot.floorPart and plot.floorPart:IsA("BasePart") then
		return plot.floorPart.Position, plot.floorPart.Size
	elseif plot.bounds then
		local position = Vector3.new(
			(plot.bounds.minX + plot.bounds.maxX) / 2,
			plot.gridOriginY or 0,
			(plot.bounds.minZ + plot.bounds.maxZ) / 2
		)
		local size = Vector3.new(
			plot.bounds.maxX - plot.bounds.minX,
			1,
			plot.bounds.maxZ - plot.bounds.minZ
		)
		return position, size
	end
	return Vector3.new(0, 0, 0), Vector3.new(1, 1, 1)
end

--[[
	Gets list of available (unclaimed) plots
]]
function PlotOwnership.getAvailablePlots(plots)
	local available = {}
	for plotId, plot in pairs(plots) do
		if not plot.owner then
			local position, size = getPlotPositionAndSize(plot)
			table.insert(available, {
				id = plotId,
				position = position,
				size = size
			})
		end
	end
	return available
end

--[[
	Gets all plots with their current status
]]
function PlotOwnership.getPlotStatuses(plots)
	local statuses = {}
	for plotId, plot in pairs(plots) do
		local position, size = getPlotPositionAndSize(plot)
		table.insert(statuses, {
			id = plotId,
			position = position,
			size = size,
			ownerName = plot.owner and plot.owner.Name or nil,
			ownerId = plot.ownerId
		})
	end
	return statuses
end

return PlotOwnership
