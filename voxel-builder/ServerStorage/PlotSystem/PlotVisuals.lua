--[[
	PlotVisuals Module
	Handles visual elements for plots: grid lines, labels, borders
]]

local PlotVisuals = {}

local GRID_SIZE = 4

--[[
	Creates grid lines for a plot based on its grid origin
]]
function PlotVisuals.createGridLinesForPlot(plot)
	local floorPart = plot.floorPart
	if not floorPart or not floorPart:IsA("BasePart") then return end

	local parent = plot.part
	if parent:FindFirstChild("GridLines") then
		return
	end

	local gridLinesFolder = Instance.new("Folder")
	gridLinesFolder.Name = "GridLines"
	gridLinesFolder.Parent = parent

	local gridColor = Color3.fromRGB(150, 150, 160)
	local lineThickness = 0.2
	local topY = plot.gridOriginY + 0.05

	local sizeX = plot.bounds.maxX - plot.bounds.minX
	local sizeZ = plot.bounds.maxZ - plot.bounds.minZ
	local centerX = (plot.bounds.minX + plot.bounds.maxX) / 2
	local centerZ = (plot.bounds.minZ + plot.bounds.maxZ) / 2

	local cellsX = math.floor(sizeX / GRID_SIZE)
	local cellsZ = math.floor(sizeZ / GRID_SIZE)

	-- Create grid lines along X axis
	for gx = 0, cellsX do
		local lineX = plot.gridOriginX + gx * GRID_SIZE
		local line = Instance.new("Part")
		line.Name = "GridLineX_" .. gx
		line.Size = Vector3.new(lineThickness, 0.02, sizeZ)
		line.Position = Vector3.new(lineX, topY, centerZ)
		line.Anchored = true
		line.CanCollide = false
		line.Material = Enum.Material.Neon
		line.Color = gridColor
		line.Parent = gridLinesFolder
	end

	-- Create grid lines along Z axis
	for gz = 0, cellsZ do
		local lineZ = plot.gridOriginZ + gz * GRID_SIZE
		local line = Instance.new("Part")
		line.Name = "GridLineZ_" .. gz
		line.Size = Vector3.new(sizeX, 0.02, lineThickness)
		line.Position = Vector3.new(centerX, topY, lineZ)
		line.Anchored = true
		line.CanCollide = false
		line.Material = Enum.Material.Neon
		line.Color = gridColor
		line.Parent = gridLinesFolder
	end

	print("[PlotVisuals] Created grid lines for plot:", plot.id)
end

--[[
	Creates grid lines on a simple BasePart plot
]]
function PlotVisuals.createGridLines(plotPart)
	if plotPart:FindFirstChild("GridLines") then
		return
	end

	local plotSize = plotPart.Size
	local x, z = plotPart.Position.X, plotPart.Position.Z

	local gridLinesFolder = Instance.new("Folder")
	gridLinesFolder.Name = "GridLines"
	gridLinesFolder.Parent = plotPart

	local gridColor = Color3.fromRGB(150, 150, 160)
	local lineThickness = 0.2
	local topY = plotPart.Position.Y + plotSize.Y / 2 + 0.05

	local cellsX = math.floor(plotSize.X / GRID_SIZE)
	local cellsZ = math.floor(plotSize.Z / GRID_SIZE)

	for gx = 0, cellsX do
		local lineX = x - plotSize.X / 2 + gx * GRID_SIZE
		local line = Instance.new("Part")
		line.Name = "GridLineX_" .. gx
		line.Size = Vector3.new(lineThickness, 0.02, plotSize.Z)
		line.Position = Vector3.new(lineX, topY, z)
		line.Anchored = true
		line.CanCollide = false
		line.Material = Enum.Material.Neon
		line.Color = gridColor
		line.Parent = gridLinesFolder
	end

	for gz = 0, cellsZ do
		local lineZ = z - plotSize.Z / 2 + gz * GRID_SIZE
		local line = Instance.new("Part")
		line.Name = "GridLineZ_" .. gz
		line.Size = Vector3.new(plotSize.X, 0.02, lineThickness)
		line.Position = Vector3.new(x, topY, lineZ)
		line.Anchored = true
		line.CanCollide = false
		line.Material = Enum.Material.Neon
		line.Color = gridColor
		line.Parent = gridLinesFolder
	end

	-- Add corner markers
	local cornerSize = 0.5
	local cornerColor = Color3.fromRGB(99, 102, 241)
	local corners = {
		{-1, -1}, {1, -1}, {-1, 1}, {1, 1}
	}
	for ci, corner in ipairs(corners) do
		local cornerPart = Instance.new("Part")
		cornerPart.Name = "Corner_" .. ci
		cornerPart.Size = Vector3.new(cornerSize, 0.05, cornerSize)
		cornerPart.Position = Vector3.new(
			x + corner[1] * (plotSize.X / 2 - cornerSize / 2),
			topY,
			z + corner[2] * (plotSize.Z / 2 - cornerSize / 2)
		)
		cornerPart.Anchored = true
		cornerPart.CanCollide = false
		cornerPart.Material = Enum.Material.Neon
		cornerPart.Color = cornerColor
		cornerPart.Parent = gridLinesFolder
	end

	-- Add border frame
	local borderColor = Color3.fromRGB(60, 60, 70)
	local borderThickness = 0.3
	local borderHeight = 0.2

	local borderN = Instance.new("Part")
	borderN.Size = Vector3.new(plotSize.X + borderThickness * 2, borderHeight, borderThickness)
	borderN.Position = Vector3.new(x, topY + borderHeight / 2, z - plotSize.Z / 2 - borderThickness / 2)
	borderN.Anchored = true
	borderN.CanCollide = false
	borderN.Material = Enum.Material.SmoothPlastic
	borderN.Color = borderColor
	borderN.Parent = gridLinesFolder

	local borderS = Instance.new("Part")
	borderS.Size = Vector3.new(plotSize.X + borderThickness * 2, borderHeight, borderThickness)
	borderS.Position = Vector3.new(x, topY + borderHeight / 2, z + plotSize.Z / 2 + borderThickness / 2)
	borderS.Anchored = true
	borderS.CanCollide = false
	borderS.Material = Enum.Material.SmoothPlastic
	borderS.Color = borderColor
	borderS.Parent = gridLinesFolder

	local borderE = Instance.new("Part")
	borderE.Size = Vector3.new(borderThickness, borderHeight, plotSize.Z)
	borderE.Position = Vector3.new(x + plotSize.X / 2 + borderThickness / 2, topY + borderHeight / 2, z)
	borderE.Anchored = true
	borderE.CanCollide = false
	borderE.Material = Enum.Material.SmoothPlastic
	borderE.Color = borderColor
	borderE.Parent = gridLinesFolder

	local borderW = Instance.new("Part")
	borderW.Size = Vector3.new(borderThickness, borderHeight, plotSize.Z)
	borderW.Position = Vector3.new(x - plotSize.X / 2 - borderThickness / 2, topY + borderHeight / 2, z)
	borderW.Anchored = true
	borderW.CanCollide = false
	borderW.Material = Enum.Material.SmoothPlastic
	borderW.Color = borderColor
	borderW.Parent = gridLinesFolder

	print("[PlotVisuals] Created grid lines for plot:", plotPart.Name)
end

--[[
	Creates a label billboard for a plot
]]
function PlotVisuals.createPlotLabel(parent, plotId)
	local billboard = parent:FindFirstChild("PlotLabel")
	if billboard then return end

	billboard = Instance.new("BillboardGui")
	billboard.Name = "PlotLabel"
	billboard.Size = UDim2.new(0, 200, 0, 50)
	billboard.StudsOffset = Vector3.new(0, 10, 0)
	billboard.AlwaysOnTop = true
	billboard.Parent = parent

	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
	label.BackgroundTransparency = 0.5
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.Text = plotId .. "\n[Available]"
	label.Parent = billboard

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = label
end

--[[
	Updates the visual label on a plot
]]
function PlotVisuals.updatePlotLabel(plot)
	if not plot then return end

	local billboard = plot.part:FindFirstChild("PlotLabel")
	if billboard then
		local label = billboard:FindFirstChild("Label")
		if label then
			if plot.owner then
				label.Text = plot.id .. "\n" .. plot.owner.Name .. "'s Plot"
				label.TextColor3 = Color3.fromRGB(100, 255, 100)
			else
				label.Text = plot.id .. "\n[Available]"
				label.TextColor3 = Color3.fromRGB(255, 255, 255)
			end
		end
	end
end

return PlotVisuals
