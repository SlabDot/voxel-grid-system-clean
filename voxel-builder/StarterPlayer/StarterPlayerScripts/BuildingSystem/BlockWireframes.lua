--[[
	BlockWireframes Module
	Creates and manages wireframe visualization for all placed blocks
	Syncs with grid visibility toggle (P key)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local WireframeUtility = require(ReplicatedStorage:WaitForChild("WireframeUtility"))
local GridFootprint = require(ReplicatedStorage:WaitForChild("GridSystem"):WaitForChild("GridFootprint"))
local GridSnapper = require(ReplicatedStorage:WaitForChild("GridSystem"):WaitForChild("GridSnapper"))
local GridCore = require(ReplicatedStorage:WaitForChild("GridSystem"):WaitForChild("GridCore"))
local BuildState = require(script.Parent.BuildState)

local BlockWireframes = {}

-- Configuration
local LINE_THICKNESS = 0.08
local LINE_COLOR = Color3.fromRGB(100, 200, 255)  -- Blue wireframe
local LINE_TRANSPARENCY = 0.6

-- State
local wireframesVisible = true  -- ENABLED: Show block wireframes
local wireframeStorage = {}  -- {objectId = wireframeFolder}

--[[
	Adds wireframe to a placed object
]]
function BlockWireframes.addWireframe(object)
	if not object then return end

	local objectId = object:GetAttribute("ObjectId")
	if not objectId then return end

	-- Remove existing wireframe if any
	BlockWireframes.removeWireframe(objectId)

	-- Load footprint from object attributes
	local footprint = GridFootprint.loadFromObject(object)
	if not footprint then
		warn("[BlockWireframes] Object has no footprint:", object.Name)
		return
	end

	-- Get rotation from object attributes
	local rotation = object:GetAttribute("Rotation") or 0

	-- Get object's world position
	local objectPosition
	if object:IsA("Model") and object.PrimaryPart then
		objectPosition = object.PrimaryPart.Position
	elseif object:IsA("BasePart") then
		objectPosition = object.Position
	else
		warn("[BlockWireframes] Object has no position:", object.Name)
		return
	end

	-- Get grid origin from object's plot (stored by server) or fallback to local player's grid
	local plotOriginX = object:GetAttribute("PlotGridOriginX")
	local plotOriginY = object:GetAttribute("PlotGridOriginY")
	local plotOriginZ = object:GetAttribute("PlotGridOriginZ")

	local gridOrigin
	if plotOriginX and plotOriginY and plotOriginZ then
		-- Use the object's actual plot grid origin (correct for multiplayer)
		gridOrigin = {X = plotOriginX, Y = plotOriginY, Z = plotOriginZ}
	else
		-- Fallback for legacy objects without plot origin attributes
		gridOrigin = BuildState.getGridOrigin()
	end

	-- Try to get occupied cells from object attribute (saved by server)
	local occupiedCells = nil
	local cellsAttr = object:GetAttribute("OccupiedCells")

	if cellsAttr and type(cellsAttr) == "string" then
		-- Parse cells from attribute
		occupiedCells = {}
		for cellStr in string.gmatch(cellsAttr, "[^;]+") do
			local x, y, z = string.match(cellStr, "([^,]+),([^,]+),([^,]+)")
			local nx, ny, nz = tonumber(x), tonumber(y), tonumber(z)
			if nx and ny and nz then
				table.insert(occupiedCells, {x = nx, y = ny, z = nz})
			end
		end

		if #occupiedCells == 0 then
			occupiedCells = nil
		end
	end

	-- Fallback: calculate from position (for old objects or edge cases)
	if not occupiedCells then
		warn("[BlockWireframes] No OccupiedCells attribute, calculating from position")
		occupiedCells = GridSnapper.getOccupiedCells(objectPosition, footprint, rotation, gridOrigin)
	end

	if not occupiedCells or #occupiedCells == 0 then
		warn("[BlockWireframes] No occupied cells found for:", object.Name)
		return
	end

	-- Calculate bounding box of occupied cells
	local GRID_SIZE = GridCore.GRID_SIZE
	local minX, maxX = math.huge, -math.huge
	local minY, maxY = math.huge, -math.huge
	local minZ, maxZ = math.huge, -math.huge

	for _, cell in ipairs(occupiedCells) do
		minX = math.min(minX, cell.x)
		maxX = math.max(maxX, cell.x)
		minY = math.min(minY, cell.y)
		maxY = math.max(maxY, cell.y)
		minZ = math.min(minZ, cell.z)
		maxZ = math.max(maxZ, cell.z)
	end

	-- Convert cell bounds to world space
	local gridOriginX, gridOriginY, gridOriginZ = GridCore.parseGridOrigin(gridOrigin)

	-- Calculate the actual world position of the cell bounding box
	local minWorldX = gridOriginX + minX * GRID_SIZE
	local minWorldY = gridOriginY + minY * GRID_SIZE
	local minWorldZ = gridOriginZ + minZ * GRID_SIZE

	local maxWorldX = gridOriginX + (maxX + 1) * GRID_SIZE
	local maxWorldY = gridOriginY + (maxY + 1) * GRID_SIZE
	local maxWorldZ = gridOriginZ + (maxZ + 1) * GRID_SIZE

	local centerX = (minWorldX + maxWorldX) / 2
	local centerY = (minWorldY + maxWorldY) / 2
	local centerZ = (minWorldZ + maxWorldZ) / 2

	local sizeX = maxWorldX - minWorldX
	local sizeY = maxWorldY - minWorldY
	local sizeZ = maxWorldZ - minWorldZ

	local cellsCFrame = CFrame.new(centerX, centerY, centerZ)
	local cellsSize = Vector3.new(sizeX, sizeY, sizeZ)

	-- Create simple wireframe outline for the occupied cells
	local transparency = wireframesVisible and LINE_TRANSPARENCY or 1
	local wireframeFolder = WireframeUtility.createWireframe(
		"BlockWireframe",
		LINE_THICKNESS,
		LINE_COLOR,
		transparency
	)

	-- Update wireframe to match the cell bounds
	WireframeUtility.updateWireframe(wireframeFolder, cellsCFrame, cellsSize, 0)

	wireframeFolder.Parent = object

	-- Store reference
	wireframeStorage[objectId] = wireframeFolder
end

--[[
	Removes wireframe from a placed object
]]
function BlockWireframes.removeWireframe(objectId)
	local wireframe = wireframeStorage[objectId]
	if wireframe then
		wireframe:Destroy()
		wireframeStorage[objectId] = nil
	end
end

--[[
	Toggles wireframe visibility for all placed blocks
]]
function BlockWireframes.toggle()
	wireframesVisible = not wireframesVisible

	local transparency = wireframesVisible and LINE_TRANSPARENCY or 1

	for _, wireframeFolder in pairs(wireframeStorage) do
		if wireframeFolder and wireframeFolder.Parent then
			WireframeUtility.setTransparency(wireframeFolder, transparency)
		end
	end

	print("[BlockWireframes] Block wireframes:", wireframesVisible and "ON" or "OFF")
end

--[[
	Sets wireframe visibility
]]
function BlockWireframes.setVisible(visible)
	wireframesVisible = visible

	local transparency = visible and LINE_TRANSPARENCY or 1

	for _, wireframeFolder in pairs(wireframeStorage) do
		if wireframeFolder and wireframeFolder.Parent then
			WireframeUtility.setTransparency(wireframeFolder, transparency)
		end
	end
end

--[[
	Returns whether wireframes are currently visible
]]
function BlockWireframes.isVisible()
	return wireframesVisible
end

--[[
	Adds wireframes to all currently placed objects
]]
function BlockWireframes.addAllWireframes(placedObjects, plotObjects)
	-- Add wireframes to single-player placed objects
	if placedObjects then
		for _, object in ipairs(placedObjects) do
			BlockWireframes.addWireframe(object)
		end
	end

	-- Add wireframes to multiplayer plot objects
	if plotObjects then
		for _, object in pairs(plotObjects) do
			BlockWireframes.addWireframe(object)
		end
	end
end

--[[
	Removes all wireframes (cleanup)
]]
function BlockWireframes.clearAll()
	for objectId, wireframe in pairs(wireframeStorage) do
		if wireframe then
			wireframe:Destroy()
		end
	end
	wireframeStorage = {}
end

return BlockWireframes
