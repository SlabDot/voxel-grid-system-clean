--[[
	WireframeUtility - Shared wireframe creation for preview and placed blocks

	Creates 12-edge wireframe boxes around objects' bounding boxes.
	Used by PlaceMode (preview) and BlockWireframes (placed blocks).
]]

local WireframeUtility = {}

--[[
	Creates a wireframe folder with 12 edge parts for a bounding box
	@param name: Name for the wireframe folder
	@param lineThickness: Thickness of wireframe lines (optional, default 0.08)
	@param lineColor: Color3 for the lines (optional, default blue)
	@param transparency: Initial transparency (optional, default 0.6)
	@return Folder containing 12 edge parts named Edge_1 through Edge_12
]]
function WireframeUtility.createWireframe(name, lineThickness, lineColor, transparency)
	name = name or "Wireframe"
	lineThickness = lineThickness or 0.08
	lineColor = lineColor or Color3.fromRGB(100, 200, 255)
	transparency = transparency or 0.6

	local folder = Instance.new("Folder")
	folder.Name = name

	-- Create 12 edge parts (representing the 12 edges of a box)
	for i = 1, 12 do
		local edge = Instance.new("Part")
		edge.Name = "Edge_" .. i
		edge.Size = Vector3.new(lineThickness, lineThickness, lineThickness)  -- Set initial size
		edge.Anchored = true
		edge.CanCollide = false
		edge.CastShadow = false
		edge.Color = lineColor
		edge.Transparency = transparency
		edge.Material = Enum.Material.SmoothPlastic  -- No glow
		edge.Parent = folder
	end

	return folder
end

--[[
	Updates wireframe edges to match an object's bounding box
	@param wireframeFolder: The folder containing Edge_1 through Edge_12 parts
	@param boundsCFrame: CFrame of the bounding box center
	@param boundsSize: Vector3 size of the bounding box
	@param padding: Extra space around object (optional, default 0.1)
]]
function WireframeUtility.updateWireframe(wireframeFolder, boundsCFrame, boundsSize, padding)
	if not wireframeFolder then return end

	padding = padding or 0.1
	local sizeX = boundsSize.X + padding
	local sizeY = boundsSize.Y + padding
	local sizeZ = boundsSize.Z + padding

	-- Define the 12 edges of the bounding box (normalized coordinates)
	-- Each edge: {startPoint, endPoint, axis}
	local edgeDefinitions = {
		-- Bottom face edges
		{Vector3.new(-0.5, -0.5, -0.5), Vector3.new(0.5, -0.5, -0.5), "X"},
		{Vector3.new(0.5, -0.5, -0.5), Vector3.new(0.5, -0.5, 0.5), "Z"},
		{Vector3.new(0.5, -0.5, 0.5), Vector3.new(-0.5, -0.5, 0.5), "X"},
		{Vector3.new(-0.5, -0.5, 0.5), Vector3.new(-0.5, -0.5, -0.5), "Z"},
		-- Top face edges
		{Vector3.new(-0.5, 0.5, -0.5), Vector3.new(0.5, 0.5, -0.5), "X"},
		{Vector3.new(0.5, 0.5, -0.5), Vector3.new(0.5, 0.5, 0.5), "Z"},
		{Vector3.new(0.5, 0.5, 0.5), Vector3.new(-0.5, 0.5, 0.5), "X"},
		{Vector3.new(-0.5, 0.5, 0.5), Vector3.new(-0.5, 0.5, -0.5), "Z"},
		-- Vertical edges
		{Vector3.new(-0.5, -0.5, -0.5), Vector3.new(-0.5, 0.5, -0.5), "Y"},
		{Vector3.new(0.5, -0.5, -0.5), Vector3.new(0.5, 0.5, -0.5), "Y"},
		{Vector3.new(0.5, -0.5, 0.5), Vector3.new(0.5, 0.5, 0.5), "Y"},
		{Vector3.new(-0.5, -0.5, 0.5), Vector3.new(-0.5, 0.5, 0.5), "Y"},
	}

	-- Update each edge
	for i, edgeDef in ipairs(edgeDefinitions) do
		local edge = wireframeFolder:FindFirstChild("Edge_" .. i)
		if edge and edge:IsA("BasePart") then
			local startNorm, endNorm, axis = edgeDef[1], edgeDef[2], edgeDef[3]

			-- Scale normalized positions by actual size
			local startLocal = Vector3.new(
				startNorm.X * sizeX,
				startNorm.Y * sizeY,
				startNorm.Z * sizeZ
			)
			local endLocal = Vector3.new(
				endNorm.X * sizeX,
				endNorm.Y * sizeY,
				endNorm.Z * sizeZ
			)

			-- Calculate edge midpoint and length
			local midLocal = (startLocal + endLocal) / 2
			local length = (endLocal - startLocal).Magnitude

			-- Get line thickness from edge (in case it was customized)
			local thickness = edge.Size.X  -- Assume current thickness is stored in X

			-- Set edge size based on axis
			if axis == "X" then
				edge.Size = Vector3.new(length, thickness, thickness)
			elseif axis == "Y" then
				edge.Size = Vector3.new(thickness, length, thickness)
			else -- Z
				edge.Size = Vector3.new(thickness, thickness, length)
			end

			-- Position edge in world space
			edge.CFrame = boundsCFrame * CFrame.new(midLocal)
		end
	end
end

--[[
	Sets the transparency of all wireframe edges
	@param wireframeFolder: The folder containing the wireframe edges
	@param transparency: New transparency value (0-1)
]]
function WireframeUtility.setTransparency(wireframeFolder, transparency)
	if not wireframeFolder then return end

	for _, edge in ipairs(wireframeFolder:GetChildren()) do
		if edge:IsA("BasePart") then
			edge.Transparency = transparency
		end
	end
end

--[[
	Sets the color of all wireframe edges
	@param wireframeFolder: The folder containing the wireframe edges
	@param color: Color3 value
]]
function WireframeUtility.setColor(wireframeFolder, color)
	if not wireframeFolder then return end

	for _, edge in ipairs(wireframeFolder:GetChildren()) do
		if edge:IsA("BasePart") then
			edge.Color = color
		end
	end
end

--[[
	Creates a grid overlay showing voxel cells on a block
	@param name: Name for the grid folder
	@param boundsCFrame: CFrame of the block center
	@param boundsSize: Vector3 size of the block
	@param gridSize: Size of each grid cell (default 4 studs)
	@param lineThickness: Thickness of grid lines
	@param lineColor: Color3 for the lines
	@param transparency: Transparency value
	@return Folder containing all grid line parts
]]
function WireframeUtility.createBlockGrid(name, boundsCFrame, boundsSize, gridSize, lineThickness, lineColor, transparency)
	name = name or "BlockGrid"
	gridSize = gridSize or 4
	lineThickness = lineThickness or 0.05
	lineColor = lineColor or Color3.fromRGB(100, 200, 255)
	transparency = transparency or 0.7

	local folder = Instance.new("Folder")
	folder.Name = name

	-- Calculate number of grid divisions in each direction
	local cellsX = math.ceil(boundsSize.X / gridSize)
	local cellsY = math.ceil(boundsSize.Y / gridSize)
	local cellsZ = math.ceil(boundsSize.Z / gridSize)

	-- Create grid lines on each face

	-- XY plane grid lines (front and back faces)
	for x = 0, cellsX do
		for y = 0, cellsY do
			-- Vertical line (Y axis)
			if x <= cellsX then
				local line = Instance.new("Part")
				line.Size = Vector3.new(lineThickness, boundsSize.Y, lineThickness)
				line.CFrame = boundsCFrame * CFrame.new(
					-boundsSize.X/2 + x * gridSize,
					0,
					0
				)
				line.Anchored = true
				line.CanCollide = false
				line.CastShadow = false
				line.Color = lineColor
				line.Transparency = transparency
				line.Material = Enum.Material.SmoothPlastic
				line.Parent = folder
			end
			-- Horizontal line (X axis)
			if y <= cellsY then
				local line = Instance.new("Part")
				line.Size = Vector3.new(boundsSize.X, lineThickness, lineThickness)
				line.CFrame = boundsCFrame * CFrame.new(
					0,
					-boundsSize.Y/2 + y * gridSize,
					0
				)
				line.Anchored = true
				line.CanCollide = false
				line.CastShadow = false
				line.Color = lineColor
				line.Transparency = transparency
				line.Material = Enum.Material.SmoothPlastic
				line.Parent = folder
			end
		end
	end

	-- XZ plane grid lines (top and bottom faces)
	for x = 0, cellsX do
		for z = 0, cellsZ do
			-- Line along Z axis
			if x <= cellsX then
				local line = Instance.new("Part")
				line.Size = Vector3.new(lineThickness, lineThickness, boundsSize.Z)
				line.CFrame = boundsCFrame * CFrame.new(
					-boundsSize.X/2 + x * gridSize,
					boundsSize.Y/2,
					0
				)
				line.Anchored = true
				line.CanCollide = false
				line.CastShadow = false
				line.Color = lineColor
				line.Transparency = transparency
				line.Material = Enum.Material.SmoothPlastic
				line.Parent = folder
			end
			-- Line along X axis
			if z <= cellsZ then
				local line = Instance.new("Part")
				line.Size = Vector3.new(boundsSize.X, lineThickness, lineThickness)
				line.CFrame = boundsCFrame * CFrame.new(
					0,
					boundsSize.Y/2,
					-boundsSize.Z/2 + z * gridSize
				)
				line.Anchored = true
				line.CanCollide = false
				line.CastShadow = false
				line.Color = lineColor
				line.Transparency = transparency
				line.Material = Enum.Material.SmoothPlastic
				line.Parent = folder
			end
		end
	end

	-- YZ plane grid lines (left and right faces)
	for y = 0, cellsY do
		for z = 0, cellsZ do
			-- Line along Y axis
			if z <= cellsZ then
				local line = Instance.new("Part")
				line.Size = Vector3.new(lineThickness, boundsSize.Y, lineThickness)
				line.CFrame = boundsCFrame * CFrame.new(
					boundsSize.X/2,
					0,
					-boundsSize.Z/2 + z * gridSize
				)
				line.Anchored = true
				line.CanCollide = false
				line.CastShadow = false
				line.Color = lineColor
				line.Transparency = transparency
				line.Material = Enum.Material.SmoothPlastic
				line.Parent = folder
			end
			-- Line along Z axis
			if y <= cellsY then
				local line = Instance.new("Part")
				line.Size = Vector3.new(lineThickness, lineThickness, boundsSize.Z)
				line.CFrame = boundsCFrame * CFrame.new(
					boundsSize.X/2,
					-boundsSize.Y/2 + y * gridSize,
					0
				)
				line.Anchored = true
				line.CanCollide = false
				line.CastShadow = false
				line.Color = lineColor
				line.Transparency = transparency
				line.Material = Enum.Material.SmoothPlastic
				line.Parent = folder
			end
		end
	end

	return folder
end

return WireframeUtility
