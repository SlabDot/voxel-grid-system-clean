--[[
	CopyMode Module
	Handles copying placed blocks - hover to preview, click to select the block type
]]

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BuildState = require(script.Parent.BuildState)
local ObjectHighlight = require(ReplicatedStorage.ObjectHighlight)

local CopyMode = {}

-- State
local hoveredObject = nil
local isCopying = false
local renderConnection = nil

-- Cached RaycastParams to avoid allocation every frame
local cachedRaycastParams = RaycastParams.new()
cachedRaycastParams.FilterType = Enum.RaycastFilterType.Exclude
-- FilterDescendantsInstances is updated in updatePreview()

--[[
	Extracts the original template name from a placed object name
	Placed objects have format: "TemplateName_uniqueId" (e.g., "Defense_Cube_b335328b")
	We need to remove the unique ID suffix to find the original template
]]
local function getOriginalTemplateName(objectName)
	-- Check if object has a TemplateName attribute (most reliable)
	-- Otherwise, try to extract from name by removing the last _xxxxx part

	-- Pattern: remove last underscore and 8 hex characters (unique ID)
	local templateName = objectName:match("^(.+)_%x+$")
	if templateName then
		return templateName
	end

	-- Fallback: return original name
	return objectName
end

--[[
	Finds the template for a placed object by name
	Returns the template from ReplicatedStorage.Blocks
]]
local function findTemplate(placedObject)
	local blocksFolder = ReplicatedStorage:FindFirstChild("Blocks")
	if not blocksFolder then
		return nil
	end

	-- First, check if the object has a TemplateName attribute
	local templateName = placedObject:GetAttribute("TemplateName")
	if not templateName then
		-- Try to extract from the object name
		templateName = getOriginalTemplateName(placedObject.Name)
	end

	print("[CopyMode] Looking for template:", templateName)

	-- Search through all category folders
	for _, categoryFolder in ipairs(blocksFolder:GetChildren()) do
		if categoryFolder:IsA("Folder") then
			local template = categoryFolder:FindFirstChild(templateName)
			if template then
				return template
			end
		end
	end

	return nil
end

--[[
	Finds the placed object from a hit instance
]]
local function findPlacedObject(hitInstance)
	local hitObject = hitInstance
	local checkObject = hitInstance

	-- Walk up hierarchy to find parent Model
	while checkObject.Parent and checkObject.Parent ~= workspace do
		if checkObject.Parent:IsA("Model") then
			hitObject = checkObject.Parent
		end
		checkObject = checkObject.Parent
	end

	-- Helper to check if object is a valid placed block
	local function isPlacedBlock(obj)
		-- Must have ObjectId attribute (set by placement system)
		if not obj:GetAttribute("ObjectId") then
			return false
		end
		return true
	end

	-- Check the hit object directly
	if isPlacedBlock(hitObject) then
		return hitObject
	end

	-- Check in placed objects list (single-player fallback)
	for _, placedObj in ipairs(BuildState.placedObjects) do
		if placedObj == hitInstance or placedObj == hitObject then
			return placedObj
		end
		if hitInstance:IsDescendantOf(placedObj) then
			return placedObj
		end
	end

	-- Check plotObjects for multiplayer
	for _, placedObj in pairs(BuildState.plotObjects) do
		if isPlacedBlock(placedObj) then
			if placedObj == hitInstance or placedObj == hitObject then
				return placedObj
			end
			if hitInstance:IsDescendantOf(placedObj) then
				return placedObj
			end
		end
	end

	return nil
end

--[[
	Updates copy preview (highlights object under mouse in blue)
]]
local function updatePreview()
	if not isCopying then
		return
	end

	local mouse = BuildState.mouse
	local ray = mouse.UnitRay

	-- Update filter to exclude character
	local filterList = {}
	if BuildState.player.Character then
		table.insert(filterList, BuildState.player.Character)
	end
	cachedRaycastParams.FilterDescendantsInstances = filterList

	local result = workspace:Raycast(ray.Origin, ray.Direction * 1000, cachedRaycastParams)
	local targetObject = nil

	if result and result.Instance then
		targetObject = findPlacedObject(result.Instance)
	end

	if targetObject ~= hoveredObject then
		hoveredObject = targetObject

		if targetObject then
			-- Use shared highlight system
			ObjectHighlight.showCopy(targetObject)
		else
			-- No target, hide highlight
			ObjectHighlight.hide()
		end
	end
end

--[[
	Starts copy mode
]]
function CopyMode.start()
	if isCopying then return end

	isCopying = true

	-- Clear any existing connection
	if renderConnection then
		renderConnection:Disconnect()
	end

	renderConnection = RunService.RenderStepped:Connect(updatePreview)
	print("[CopyMode] Copy mode activated - hover over blocks and click to copy")
end

--[[
	Cancels copy mode
]]
function CopyMode.cancel()
	if renderConnection then
		renderConnection:Disconnect()
		renderConnection = nil
	end

	-- Hide shared highlight
	ObjectHighlight.hide()

	hoveredObject = nil
	isCopying = false
	print("[CopyMode] Copy mode cancelled")
end

--[[
	Returns whether copy mode is active
]]
function CopyMode.isActive()
	return isCopying
end

--[[
	Gets the currently hovered object
]]
function CopyMode.getHoveredObject()
	return hoveredObject
end

--[[
	Attempts to copy the hovered block
	Returns the template and metadata (color/material) if found, nil otherwise
]]
function CopyMode.confirmCopy()
	if not hoveredObject then
		return nil, nil, "No block selected"
	end

	local template = findTemplate(hoveredObject)

	if template then
		-- Extract color and material metadata from the copied block
		local metadata = {
			color = hoveredObject:GetAttribute("ConfigColor"),
			material = hoveredObject:GetAttribute("ConfigMaterial")
		}

		print("[CopyMode] Found template:", template.Name)
		if metadata.color then
			print("[CopyMode] Copying color:", metadata.color)
		end
		if metadata.material then
			print("[CopyMode] Copying material:", metadata.material)
		end

		return template, metadata, nil
	else
		local originalName = getOriginalTemplateName(hoveredObject.Name)
		warn("[CopyMode] Block not found in BuildMenu:", originalName)
		return nil, nil, "Block '" .. originalName .. "' not found in BuildMenu"
	end
end

return CopyMode
