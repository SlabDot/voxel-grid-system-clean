--[[
	PlotBoardManager - Server Module
	Manages PlotBoard SurfaceGui displays for player stats

	Updates TextLabels on PlotBoard when:
	- Player claims a plot
	- Player's stats change (likes, etc.)
	- Player leaves their plot
]]

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")

-- Will be initialized later
local DataManager = nil
local PlotManager = nil

local PlotBoardManager = {}

-- ============================================================================
-- INITIALIZATION
-- ============================================================================

function PlotBoardManager.init()
	DataManager = require(script.Parent.DataManager.Main)
	PlotManager = require(ServerStorage:WaitForChild("PlotSystem"):WaitForChild("PlotManager"))
end

-- ============================================================================
-- PLOTBOARD HELPERS
-- ============================================================================

--[[
	Finds the PlotBoard for a given plot
	@param plot - Plot data with id like "Plot_1"
	@return PlotBoard Part or nil
]]
local function findPlotBoard(plot)
	if not plot or not plot.id then
		return nil
	end

	-- Try to find in PlayersPlots folder
	local playersPlots = workspace:FindFirstChild("PlayersPlots")
	if not playersPlots then
		return nil
	end

	-- Plot id can be "Plot_1" or "Plot 1" - extract the number
	local plotNumber = plot.id:match("Plot[_%s]?(%d+)")
	if not plotNumber then
		return nil
	end

	-- Try both naming conventions
	local plotFolder = playersPlots:FindFirstChild("Plot " .. plotNumber)
		or playersPlots:FindFirstChild("Plot_" .. plotNumber)
		or playersPlots:FindFirstChild(plot.id) -- Try exact match

	if not plotFolder then
		return nil
	end

	local plotBoard = plotFolder:FindFirstChild("PlotBoard")
	return plotBoard
end

--[[
	Gets the SurfaceGui Frame from a PlotBoard
	@param plotBoard - PlotBoard Part/Model
	@return Frame or nil
]]
local function getPlotBoardFrame(plotBoard)
	if not plotBoard then
		return nil
	end

	-- Handle nested PlotBoard structure: PlotBoard > PlotBoard > SurfaceGui > Frame
	local innerPlotBoard = plotBoard:FindFirstChild("PlotBoard")
	local targetPart = innerPlotBoard or plotBoard

	local surfaceGui = targetPart:FindFirstChild("SurfaceGui")
	if not surfaceGui then
		-- Try finding SurfaceGui anywhere in descendants
		surfaceGui = plotBoard:FindFirstChildWhichIsA("SurfaceGui", true)
		if not surfaceGui then
			return nil
		end
	end

	local frame = surfaceGui:FindFirstChild("Frame")
	return frame
end

--[[
	Formats a number with commas
	@param number - Number to format
	@return Formatted string
]]
local function formatNumber(number)
	local formatted = tostring(number)
	local k
	while true do
		formatted, k = string.gsub(formatted, "^(-?%d+)(%d%d%d)", "%1,%2")
		if k == 0 then
			break
		end
	end
	return formatted
end

-- ============================================================================
-- UPDATE FUNCTIONS
-- ============================================================================

--[[
	Updates a PlotBoard with player stats
	@param plot - Plot data
	@param player - Player who owns the plot
]]
function PlotBoardManager.updatePlotBoard(plot, player)
	local plotBoard = findPlotBoard(plot)
	if not plotBoard then
		warn("[PlotBoardManager] PlotBoard not found for plot:", plot and plot.id)
		return
	end

	local frame = getPlotBoardFrame(plotBoard)
	if not frame then
		warn("[PlotBoardManager] Frame not found in PlotBoard")
		return
	end

	-- Get player stats
	if not DataManager then
		PlotBoardManager.init()
	end

	local stats = DataManager.PlayerStats.getStats(player)

	-- Update TextLabels with icons and formatted text
	local playerNameLabel = frame:FindFirstChild("PlayerName")
	if playerNameLabel and playerNameLabel:IsA("TextLabel") then
		playerNameLabel.Text = (player.DisplayName or player.Name) .. "'s stats"
	end

	local coinsLabel = frame:FindFirstChild("Coins")
	if coinsLabel and coinsLabel:IsA("TextLabel") then
		coinsLabel.Text = "💰 " .. formatNumber(stats.coins or 0) .. " coins"
	end

	local likesLabel = frame:FindFirstChild("Likes")
	if likesLabel and likesLabel:IsA("TextLabel") then
		likesLabel.Text = "⭐ " .. formatNumber(stats.likes or 0) .. " likes"
	end

	local winsLabel = frame:FindFirstChild("Wins")
	if winsLabel and winsLabel:IsA("TextLabel") then
		winsLabel.Text = "🏆 " .. formatNumber(stats.wins or 0) .. " wins"
	end
end

--[[
	Clears a PlotBoard (when plot is unclaimed)
	@param plot - Plot data
]]
function PlotBoardManager.clearPlotBoard(plot)
	local plotBoard = findPlotBoard(plot)
	if not plotBoard then
		return
	end

	local frame = getPlotBoardFrame(plotBoard)
	if not frame then
		return
	end

	-- Reset TextLabels to default values with icons
	local playerNameLabel = frame:FindFirstChild("PlayerName")
	if playerNameLabel and playerNameLabel:IsA("TextLabel") then
		playerNameLabel.Text = "Unclaimed"
	end

	local coinsLabel = frame:FindFirstChild("Coins")
	if coinsLabel and coinsLabel:IsA("TextLabel") then
		coinsLabel.Text = "💰 0 coins"
	end

	local likesLabel = frame:FindFirstChild("Likes")
	if likesLabel and likesLabel:IsA("TextLabel") then
		likesLabel.Text = "⭐ 0 likes"
	end

	local winsLabel = frame:FindFirstChild("Wins")
	if winsLabel and winsLabel:IsA("TextLabel") then
		winsLabel.Text = "🏆 0 wins"
	end
end

--[[
	Refreshes a player's PlotBoard stats (when stats change)
	@param player - Player whose stats changed
]]
function PlotBoardManager.refreshPlayerStats(player)
	if not PlotManager then
		PlotBoardManager.init()
	end

	local plot = PlotManager.getPlayerPlot(player)
	if not plot then
		return
	end

	PlotBoardManager.updatePlotBoard(plot, player)
end

--[[
	Updates all PlotBoards (call on server start)
]]
function PlotBoardManager.updateAllPlotBoards()
	if not PlotManager then
		PlotBoardManager.init()
	end

	for _, player in ipairs(Players:GetPlayers()) do
		local plot = PlotManager.getPlayerPlot(player)
		if plot then
			PlotBoardManager.updatePlotBoard(plot, player)
		end
	end
end

-- ============================================================================
-- EXPOSE GLOBALLY
-- ============================================================================

_G.PlotBoardManager = PlotBoardManager

-- Initialize on load
task.spawn(function()
	task.wait(2) -- Wait for other systems to load
	PlotBoardManager.init()
end)

print("[PlotBoardManager] Loaded!")

return PlotBoardManager
