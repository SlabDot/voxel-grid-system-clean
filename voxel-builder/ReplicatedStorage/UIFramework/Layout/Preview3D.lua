--[[
	Preview3D - 3D viewport preview helper

	Creates rotating 3D previews of objects in ViewportFrames.
	Used for item previews in inventories, shops, etc.
]]

local RunService = game:GetService("RunService")

local Preview3D = {}

-- ============================================================================
-- ROTATION SETTINGS
-- ============================================================================
-- Configurable rotation speed (degrees per frame at 60fps)
-- Adjust this value to change how fast 3D previews rotate
Preview3D.Settings = {
	rotationSpeed = 0.5,  -- Degrees per frame (higher = faster rotation)
}

-- ============================================================================
-- SET ROTATION SPEED
-- ============================================================================
-- Helper function to change rotation speed at runtime
-- @param speed: Degrees per frame (0.1 = slow, 0.5 = normal, 1.0 = fast)
function Preview3D.setRotationSpeed(speed)
	Preview3D.Settings.rotationSpeed = speed
end

-- ============================================================================
-- CREATE 3D PREVIEW
-- ============================================================================
-- Create a rotating 3D preview of an object in a ViewportFrame
-- @param object: The Model or BasePart to preview
-- @param parent: The parent GuiObject to attach the viewport to
-- @param size: Optional UDim2 size (default fills parent with padding)
-- @param connectionsTable: Optional table to store RenderStepped connection for cleanup
-- @return viewport: The created ViewportFrame
function Preview3D.create3DPreview(object, parent, size, connectionsTable)
	if not object then
		warn("[Preview3D] No object provided")
		return nil
	end

	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "Preview3D"
	viewport.Size = size or UDim2.new(1, -8, 1, -8)
	viewport.Position = UDim2.new(0.5, 0, 0.5, 0)
	viewport.AnchorPoint = Vector2.new(0.5, 0.5)
	viewport.BackgroundTransparency = 1
	-- Add lighting to viewport so objects are visible
	viewport.Ambient = Color3.fromRGB(200, 200, 200)
	viewport.LightColor = Color3.fromRGB(255, 255, 255)
	viewport.LightDirection = Vector3.new(-1, -1, -1)
	viewport.Parent = parent

	local previewModel = object:Clone()

	local cf, objSize
	if previewModel:IsA("Model") then
		cf, objSize = previewModel:GetBoundingBox()
	elseif previewModel:IsA("BasePart") then
		cf = previewModel.CFrame
		objSize = previewModel.Size
	end

	local maxSize = math.max(objSize.X, objSize.Y, objSize.Z)

	if previewModel:IsA("Model") and previewModel.PrimaryPart then
		previewModel:SetPrimaryPartCFrame(CFrame.new(0, 0, 0))
	elseif previewModel:IsA("BasePart") then
		previewModel.CFrame = CFrame.new(0, 0, 0)
	end

	-- Apply DefaultColor and DefaultMaterial from attributes
	local defaultColorName = object:GetAttribute("DefaultColor")
	local defaultMaterialName = object:GetAttribute("DefaultMaterial")

	if defaultColorName or defaultMaterialName then
		-- Helper to find color from BuildingConfig/Colors module
		local function getColorFromName(colorName)
			if not colorName then return nil end
			local ReplicatedStorage = game:GetService("ReplicatedStorage")
			local BuildingConfig = ReplicatedStorage:FindFirstChild("BuildingConfig")
			if BuildingConfig then
				local ColorsModule = BuildingConfig:FindFirstChild("Colors")
				if ColorsModule then
					local success, Colors = pcall(function() return require(ColorsModule) end)
					if success and Colors then
						for _, colorData in ipairs(Colors) do
							if colorData.name == colorName or colorData.id == colorName then
								return colorData.color
							end
						end
					end
				end
			end
			-- Fallback to white if color not found
			return Color3.fromRGB(255, 255, 255)
		end

		local defaultColor = defaultColorName and getColorFromName(defaultColorName)
		local defaultMaterial = defaultMaterialName and Enum.Material[defaultMaterialName]

		-- Apply to all BaseParts
		if previewModel:IsA("Model") then
			for _, part in ipairs(previewModel:GetDescendants()) do
				if part:IsA("BasePart") then
					if defaultColor then part.Color = defaultColor end
					if defaultMaterial then part.Material = defaultMaterial end
				end
			end
		elseif previewModel:IsA("BasePart") then
			if defaultColor then previewModel.Color = defaultColor end
			if defaultMaterial then previewModel.Material = defaultMaterial end
		end
	end

	previewModel.Parent = viewport

	local camera = Instance.new("Camera")
	camera.FieldOfView = 50
	viewport.CurrentCamera = camera

	local distance = maxSize * 1.8
	local angle = math.rad(35)
	local height = math.sin(angle) * distance
	local horizontalDist = math.cos(angle) * distance

	local rotationAngle = math.rad(45)

	local connection = RunService.RenderStepped:Connect(function()
		rotationAngle = rotationAngle + math.rad(Preview3D.Settings.rotationSpeed)
		local camX = math.sin(rotationAngle) * horizontalDist
		local camZ = math.cos(rotationAngle) * horizontalDist
		camera.CFrame = CFrame.new(Vector3.new(camX, height, camZ), Vector3.new(0, 0, 0))
	end)

	-- Store connection for cleanup if table provided
	if connectionsTable then
		table.insert(connectionsTable, connection)
	end

	-- Store connection on viewport for manual cleanup
	viewport:SetAttribute("_connectionId", tostring(connection))

	return viewport, connection
end

-- ============================================================================
-- CREATE STATIC PREVIEW
-- ============================================================================
-- Create a static (non-rotating) 3D preview
-- @param object: The Model or BasePart to preview
-- @param parent: The parent GuiObject
-- @param size: Optional UDim2 size
-- @param cameraAngle: Optional camera angle in degrees (default 35)
-- @return viewport: The created ViewportFrame
function Preview3D.createStaticPreview(object, parent, size, cameraAngle)
	if not object then
		warn("[Preview3D] No object provided for static preview")
		return nil
	end

	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "Preview3D"
	viewport.Size = size or UDim2.new(1, -8, 1, -8)
	viewport.Position = UDim2.new(0.5, 0, 0.5, 0)
	viewport.AnchorPoint = Vector2.new(0.5, 0.5)
	viewport.BackgroundTransparency = 1
	-- Add lighting to viewport so objects are visible
	viewport.Ambient = Color3.fromRGB(200, 200, 200)
	viewport.LightColor = Color3.fromRGB(255, 255, 255)
	viewport.LightDirection = Vector3.new(-1, -1, -1)
	viewport.Parent = parent

	local previewModel = object:Clone()

	local cf, objSize
	if previewModel:IsA("Model") then
		cf, objSize = previewModel:GetBoundingBox()
	elseif previewModel:IsA("BasePart") then
		cf = previewModel.CFrame
		objSize = previewModel.Size
	end

	local maxSize = math.max(objSize.X, objSize.Y, objSize.Z)

	if previewModel:IsA("Model") and previewModel.PrimaryPart then
		previewModel:SetPrimaryPartCFrame(CFrame.new(0, 0, 0))
	elseif previewModel:IsA("BasePart") then
		previewModel.CFrame = CFrame.new(0, 0, 0)
	end

	-- Apply DefaultColor and DefaultMaterial from attributes
	local defaultColorName = object:GetAttribute("DefaultColor")
	local defaultMaterialName = object:GetAttribute("DefaultMaterial")

	if defaultColorName or defaultMaterialName then
		-- Helper to find color from BuildingConfig/Colors module
		local function getColorFromName(colorName)
			if not colorName then return nil end
			local ReplicatedStorage = game:GetService("ReplicatedStorage")
			local BuildingConfig = ReplicatedStorage:FindFirstChild("BuildingConfig")
			if BuildingConfig then
				local ColorsModule = BuildingConfig:FindFirstChild("Colors")
				if ColorsModule then
					local success, Colors = pcall(function() return require(ColorsModule) end)
					if success and Colors then
						for _, colorData in ipairs(Colors) do
							if colorData.name == colorName or colorData.id == colorName then
								return colorData.color
							end
						end
					end
				end
			end
			-- Fallback to white if color not found
			return Color3.fromRGB(255, 255, 255)
		end

		local defaultColor = defaultColorName and getColorFromName(defaultColorName)
		local defaultMaterial = defaultMaterialName and Enum.Material[defaultMaterialName]

		-- Apply to all BaseParts
		if previewModel:IsA("Model") then
			for _, part in ipairs(previewModel:GetDescendants()) do
				if part:IsA("BasePart") then
					if defaultColor then part.Color = defaultColor end
					if defaultMaterial then part.Material = defaultMaterial end
				end
			end
		elseif previewModel:IsA("BasePart") then
			if defaultColor then previewModel.Color = defaultColor end
			if defaultMaterial then previewModel.Material = defaultMaterial end
		end
	end

	previewModel.Parent = viewport

	local camera = Instance.new("Camera")
	camera.FieldOfView = 50
	viewport.CurrentCamera = camera

	local distance = maxSize * 1.8
	local angle = math.rad(cameraAngle or 35)
	local height = math.sin(angle) * distance
	local horizontalDist = math.cos(angle) * distance

	-- Static position at 45 degree rotation
	local rotationAngle = math.rad(45)
	local camX = math.sin(rotationAngle) * horizontalDist
	local camZ = math.cos(rotationAngle) * horizontalDist
	camera.CFrame = CFrame.new(Vector3.new(camX, height, camZ), Vector3.new(0, 0, 0))

	return viewport
end

-- ============================================================================
-- CLEANUP CONNECTIONS
-- ============================================================================
-- Disconnect all connections in a table and clear it
-- @param connectionsTable: Table of RBXScriptConnections to disconnect
function Preview3D.cleanupConnections(connectionsTable)
	if not connectionsTable then return end

	for _, connection in ipairs(connectionsTable) do
		if connection then
			connection:Disconnect()
		end
	end

	-- Clear the table
	for i = #connectionsTable, 1, -1 do
		connectionsTable[i] = nil
	end
end

return Preview3D
