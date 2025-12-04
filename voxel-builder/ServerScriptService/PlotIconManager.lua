--[[
	PlotIconManager - Server Module
	Creates floating player icons above plots so players can find their plot

	Shows player's avatar thumbnail floating above their claimed plot.
]]

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")

-- Will be initialized later
local PlotManager = nil

local PlotIconManager = {}

-- Store icon parts for cleanup
local plotIcons = {} -- {plotId = Part}

-- Configuration
local CONFIG = {
	ICON_HEIGHT = 25, -- How high above the plot center
	ICON_SIZE = UDim2.new(0, 100, 0, 100), -- Size of the icon
	BILLBOARD_SIZE = UDim2.new(0, 120, 0, 120), -- Size of billboard
	THUMBNAIL_TYPE = Enum.ThumbnailType.HeadShot,
	THUMBNAIL_SIZE = Enum.ThumbnailSize.Size150x150,
}

-- ============================================================================
-- HELPER FUNCTIONS
-- ============================================================================

--[[
	Gets or creates the Icons folder inside a plot
	Icons parented here will auto-cleanup when plot is cleared
	@param plot - Plot data with plot.part reference
	@return Folder - The Icons folder
]]
local function getIconsFolder(plot)
	if not plot or not plot.part then
		return nil
	end

	local iconsFolder = plot.part:FindFirstChild("Icons")
	if not iconsFolder then
		iconsFolder = Instance.new("Folder")
		iconsFolder.Name = "Icons"
		iconsFolder.Parent = plot.part
	end
	return iconsFolder
end

-- ============================================================================
-- INITIALIZATION
-- ============================================================================

function PlotIconManager.init()
	PlotManager = require(ServerStorage:WaitForChild("PlotSystem"):WaitForChild("PlotManager"))
	print("[PlotIconManager] Initialized!")
end

-- ============================================================================
-- ICON CREATION
-- ============================================================================

--[[
	Gets the position above the PlotBoard
	@param plot - Plot data with id
	@return Vector3 position or nil
]]
local function getIconPosition(plot)
	if not plot or not plot.id then
		return nil
	end

	local playersPlots = workspace:FindFirstChild("PlayersPlots")
	if not playersPlots then
		return nil
	end

	-- Extract plot number from id
	local plotNumber = plot.id:match("Plot[_%s]?(%d+)")
	if not plotNumber then
		return nil
	end

	-- Find the plot folder
	local plotFolder = playersPlots:FindFirstChild("Plot " .. plotNumber)
		or playersPlots:FindFirstChild("Plot_" .. plotNumber)
		or playersPlots:FindFirstChild(plot.id)

	if not plotFolder then
		return nil
	end

	-- Find the PlotBoard and position above it
	local plotBoard = plotFolder:FindFirstChild("PlotBoard")
	if plotBoard then
		-- Handle nested PlotBoard structure
		local innerPlotBoard = plotBoard:FindFirstChild("PlotBoard")
		local targetPart = innerPlotBoard or plotBoard

		if targetPart:IsA("BasePart") then
			-- Position above the PlotBoard
			return targetPart.Position + Vector3.new(0, CONFIG.ICON_HEIGHT, 0)
		elseif targetPart:IsA("Model") then
			local cf, size = targetPart:GetBoundingBox()
			return cf.Position + Vector3.new(0, CONFIG.ICON_HEIGHT + size.Y/2, 0)
		end
	end

	-- Fallback: Find any part named PlotBoard in descendants
	local anyPlotBoard = plotFolder:FindFirstChild("PlotBoard", true)
	if anyPlotBoard and anyPlotBoard:IsA("BasePart") then
		return anyPlotBoard.Position + Vector3.new(0, CONFIG.ICON_HEIGHT, 0)
	end

	-- Last fallback: use plot base center
	local plotBase = plotFolder:FindFirstChild("PlotBase")
		or plotFolder:FindFirstChild("Base")
		or plotFolder:FindFirstChild("Floor")

	if plotBase and plotBase:IsA("BasePart") then
		return plotBase.Position + Vector3.new(0, CONFIG.ICON_HEIGHT + 10, 0)
	end

	return nil
end

--[[
	Creates a floating icon above a plot for a player
	@param plot - Plot data
	@param player - Player who owns the plot
]]
function PlotIconManager.createIcon(plot, player)
	if not plot or not player then
		return
	end

	-- Remove existing icon for this plot
	PlotIconManager.removeIcon(plot.id)

	local position = getIconPosition(plot)
	if not position then
		warn("[PlotIconManager] Could not find position for plot:", plot.id)
		return
	end

	-- Get player thumbnail
	local success, content, isReady = pcall(function()
		return Players:GetUserThumbnailAsync(
			player.UserId,
			CONFIG.THUMBNAIL_TYPE,
			CONFIG.THUMBNAIL_SIZE
		)
	end)

	if not success then
		warn("[PlotIconManager] Failed to get thumbnail for", player.Name)
		content = "rbxasset://textures/ui/GuiImagePlaceholder.png"
	end

	-- Create anchor part (invisible)
	local iconPart = Instance.new("Part")
	iconPart.Name = "PlotIcon_" .. plot.id
	iconPart.Size = Vector3.new(1, 1, 1)
	iconPart.Position = position
	iconPart.Anchored = true
	iconPart.CanCollide = false
	iconPart.Transparency = 1
	iconPart.CastShadow = false

	-- Create BillboardGui
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "IconBillboard"
	billboard.Size = CONFIG.BILLBOARD_SIZE
	billboard.StudsOffset = Vector3.new(0, 0, 0)
	billboard.AlwaysOnTop = false
	billboard.MaxDistance = 200

	-- Create circular frame for the icon
	local frame = Instance.new("Frame")
	frame.Name = "IconFrame"
	frame.Size = CONFIG.ICON_SIZE
	frame.Position = UDim2.new(0.5, -50, 0.5, -50)
	frame.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
	frame.BorderSizePixel = 0

	-- Make it circular with UICorner
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0) -- Fully circular
	corner.Parent = frame

	-- Add stroke/border
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(255, 255, 255)
	stroke.Thickness = 3
	stroke.Parent = frame

	-- Create ImageLabel for the avatar
	local imageLabel = Instance.new("ImageLabel")
	imageLabel.Name = "AvatarImage"
	imageLabel.Size = UDim2.new(1, -6, 1, -6)
	imageLabel.Position = UDim2.new(0, 3, 0, 3)
	imageLabel.BackgroundTransparency = 1
	imageLabel.Image = content
	imageLabel.ScaleType = Enum.ScaleType.Crop

	-- Make image circular too
	local imageCorner = Instance.new("UICorner")
	imageCorner.CornerRadius = UDim.new(1, 0)
	imageCorner.Parent = imageLabel

	-- Assemble hierarchy
	imageLabel.Parent = frame
	frame.Parent = billboard
	billboard.Parent = iconPart

	-- Parent to plot's Icons folder (auto-cleanup when plot cleared)
	local iconsFolder = getIconsFolder(plot)
	if iconsFolder then
		iconPart.Parent = iconsFolder
	else
		-- Fallback to workspace if plot.part not available
		iconPart.Parent = workspace
		warn("[PlotIconManager] Could not get Icons folder, using workspace as fallback")
	end

	-- Store reference
	plotIcons[plot.id] = iconPart

	print("[PlotIconManager] Created icon for", player.Name, "in", plot.id, "/Icons")
end

--[[
	Removes the icon for a plot
	@param plotId - Plot ID to remove icon for
]]
function PlotIconManager.removeIcon(plotId)
	-- Remove tracked icon
	if plotIcons[plotId] then
		plotIcons[plotId]:Destroy()
		plotIcons[plotId] = nil
	end

	-- Clean up orphaned icon in workspace (legacy)
	local orphan = workspace:FindFirstChild("PlotIcon_" .. plotId)
	if orphan then
		orphan:Destroy()
	end
end

--[[
	Updates icon for a player (call when they claim a plot)
	@param player - Player who claimed the plot
]]
function PlotIconManager.updatePlayerIcon(player)
	if not PlotManager then
		PlotIconManager.init()
	end

	local plot = PlotManager.getPlayerPlot(player)
	if plot then
		PlotIconManager.createIcon(plot, player)
	end
end

--[[
	Removes icon when player leaves their plot
	@param player - Player who left
]]
function PlotIconManager.clearPlayerIcon(player)
	if not PlotManager then
		PlotIconManager.init()
	end

	local plot = PlotManager.getPlayerPlot(player)
	if plot then
		PlotIconManager.removeIcon(plot.id)
	end
end

-- ============================================================================
-- AUTO-SETUP
-- ============================================================================

-- Initialize on load
task.spawn(function()
	task.wait(2)
	PlotIconManager.init()

	-- Create icons for players already in game with plots
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(function()
			local plot = PlotManager.getPlayerPlot(player)
			if plot then
				PlotIconManager.createIcon(plot, player)
			end
		end)
	end
end)

-- Remove icon when player leaves
Players.PlayerRemoving:Connect(function(player)
	if not PlotManager then return end

	local plot = PlotManager.getPlayerPlot(player)
	if plot then
		PlotIconManager.removeIcon(plot.id)
	end
end)

-- Expose globally
_G.PlotIconManager = PlotIconManager

print("[PlotIconManager] Loaded!")

return PlotIconManager
