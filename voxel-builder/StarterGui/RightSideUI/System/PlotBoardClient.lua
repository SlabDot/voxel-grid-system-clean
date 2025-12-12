--[[
	PlotBoardClient - Handles PlotBoard interactions on client

	Sets up click handlers for LikeButton on all PlotBoards in the world.
	When clicked, fires LikePlot event to server.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local UIFramework = require(ReplicatedStorage.UIFramework.UIFramework)
local Toast = UIFramework.Toast

local PlotBoardClient = {}

local Remotes = nil
local LikePlotEvent = nil

local localPlayer = Players.LocalPlayer

-- Track which plots we've liked this session (UI feedback only)
local likedThisSession = {}

-- ============================================================================
-- SETUP
-- ============================================================================

local function setupLikeButton(plotBoard)
	if not plotBoard then return end

	-- Handle nested PlotBoard structure: PlotBoard > PlotBoard > SurfaceGui
	local innerPlotBoard = plotBoard:FindFirstChild("PlotBoard")
	local targetPart = innerPlotBoard or plotBoard

	local surfaceGui = targetPart:FindFirstChild("SurfaceGui")
	if not surfaceGui then
		-- Try finding SurfaceGui anywhere
		surfaceGui = plotBoard:FindFirstChildWhichIsA("SurfaceGui", true)
		if not surfaceGui then return end
	end

	local frame = surfaceGui:FindFirstChild("Frame")
	if not frame then return end

	local likeButton = frame:FindFirstChild("LikeButton")
	if not likeButton or not likeButton:IsA("TextButton") then
		print("[PlotBoardClient] LikeButton not found in frame")
		return
	end

	-- Get plot ID from parent structure
	-- PlotBoard is in: PlayersPlots/Plot 1/PlotBoard
	local plotFolder = plotBoard.Parent
	if not plotFolder then return end

	local plotName = plotFolder.Name -- "Plot 1" or "Plot_1"
	-- Use the exact folder name as plot ID (server uses same format)
	local plotId = plotName

	print("[PlotBoardClient] Setting up LikeButton for plot:", plotId)

	-- Connect click handler
	likeButton.MouseButton1Click:Connect(function()
		print("[PlotBoardClient] LikeButton clicked for", plotId)

		-- Check if unclaimed
		local playerNameLabel = frame:FindFirstChild("PlayerName")
		if playerNameLabel and playerNameLabel:IsA("TextLabel") then
			if playerNameLabel.Text == "Unclaimed" then
				Toast.warning("This plot is unclaimed")
				return
			end
		end

		-- Check if already liked this session
		if likedThisSession[plotId] then
			Toast.info("Already liked this plot!")
			return
		end

		-- Fire event to server
		if LikePlotEvent then
			print("[PlotBoardClient] Firing LikePlot event for", plotId)
			LikePlotEvent:FireServer(plotId)
			likedThisSession[plotId] = true
			Toast.success("Liked!")
		else
			warn("[PlotBoardClient] LikePlotEvent not found!")
		end
	end)

	print("[PlotBoardClient] Setup LikeButton for", plotId)
end

local function setupAllPlotBoards()
	local playersPlots = workspace:FindFirstChild("PlayersPlots")
	if not playersPlots then
		warn("[PlotBoardClient] PlayersPlots folder not found")
		return
	end

	-- Setup existing PlotBoards
	for _, plotFolder in ipairs(playersPlots:GetChildren()) do
		if plotFolder:IsA("Folder") or plotFolder:IsA("Model") then
			local plotBoard = plotFolder:FindFirstChild("PlotBoard")
			if plotBoard then
				setupLikeButton(plotBoard)
			end
		end
	end

	-- Watch for new PlotBoards
	playersPlots.DescendantAdded:Connect(function(descendant)
		if descendant.Name == "PlotBoard" then
			task.wait(0.1) -- Wait for children to be added
			setupLikeButton(descendant)
		end
	end)
end

-- ============================================================================
-- CREATE
-- ============================================================================

function PlotBoardClient.create(uiState)
	-- Wait for remotes
	Remotes = ReplicatedStorage:WaitForChild("Remotes", 10)
	if Remotes then
		LikePlotEvent = Remotes:FindFirstChild("LikePlot")
	end

	-- Setup after a short delay to ensure workspace is loaded
	task.spawn(function()
		task.wait(2)
		setupAllPlotBoards()
	end)

	print("[PlotBoardClient] Created!")
end

return PlotBoardClient
