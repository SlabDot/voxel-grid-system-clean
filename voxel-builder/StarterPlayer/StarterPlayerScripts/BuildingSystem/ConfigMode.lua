--[[
	ConfigMode Module
	Handles clicking on placed blocks to configure them (color/material)
]]

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BuildState = require(script.Parent.BuildState)
local ObjectHighlight = require(ReplicatedStorage.ObjectHighlight)

-- PermissionClient loaded lazily to avoid circular require
local PermissionClient = nil

local ConfigMode = {}

-- State
local hoveredObject = nil
local isConfiguring = false
local renderConnection = nil

-- Config highlight color (yellow/orange)
local CONFIG_OUTLINE_COLOR = Color3.fromRGB(251, 191, 36)
local CONFIG_FILL_COLOR = Color3.fromRGB(255, 200, 80)

-- Cached RaycastParams to avoid allocation every frame
local cachedRaycastParams = RaycastParams.new()
cachedRaycastParams.FilterType = Enum.RaycastFilterType.Exclude
-- FilterDescendantsInstances is updated in updatePreview()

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

	-- Lazy load PermissionClient
	if not PermissionClient then
		PermissionClient = require(script.Parent.PermissionClient)
	end

	-- Helper to check if object is a valid placed block that player can modify
	-- Player can modify if they own the object OR have build permission on the plot
	local function canModifyBlock(obj)
		-- Must have ObjectId attribute (set by placement system)
		if not obj:GetAttribute("ObjectId") then
			return false
		end

		-- Check 1: Player owns the object
		local ownerId = obj:GetAttribute("OwnerId")
		if ownerId == BuildState.player.UserId then
			return true
		end

		-- Check 2: Player has build permission on this plot
		local plotId = obj:GetAttribute("PlotId")
		if plotId then
			-- Find the plot owner
			local plotsFolder = workspace:FindFirstChild("PlayerPlots")
				or workspace:FindFirstChild("PlayersPlots")
			if plotsFolder then
				local plotPart = plotsFolder:FindFirstChild(plotId)
				if plotPart then
					local plotOwnerId = plotPart:GetAttribute("OwnerId")
					if plotOwnerId and PermissionClient.isPlotPermitted(plotOwnerId) then
						return true
					end
				end
			end
		end

		return false
	end

	-- Check the hit object directly
	if canModifyBlock(hitObject) then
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
		if canModifyBlock(placedObj) then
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
	Updates config preview (highlights object under mouse in yellow)
]]
local function updatePreview()
	if not isConfiguring then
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
			-- Use custom yellow highlight for config mode
			ObjectHighlight.show(targetObject, CONFIG_OUTLINE_COLOR, CONFIG_FILL_COLOR, 0.5)
		else
			-- No target, hide highlight
			ObjectHighlight.hide()
		end
	end
end

--[[
	Starts config mode
]]
function ConfigMode.start()
	if isConfiguring then return end

	isConfiguring = true

	-- Clear any existing connection
	if renderConnection then
		renderConnection:Disconnect()
	end

	renderConnection = RunService.RenderStepped:Connect(updatePreview)
	print("[ConfigMode] Config mode activated - hover over blocks and click to configure")
end

--[[
	Cancels config mode
]]
function ConfigMode.cancel()
	if renderConnection then
		renderConnection:Disconnect()
		renderConnection = nil
	end

	-- Hide shared highlight
	ObjectHighlight.hide()

	hoveredObject = nil
	isConfiguring = false
	print("[ConfigMode] Config mode cancelled")
end

--[[
	Returns whether config mode is active
]]
function ConfigMode.isActive()
	return isConfiguring
end

--[[
	Gets the currently hovered object
]]
function ConfigMode.getHoveredObject()
	return hoveredObject
end

--[[
	Confirms configuration of hovered block
	Returns the block if found, nil otherwise
]]
function ConfigMode.confirmConfig()
	if not hoveredObject then
		return nil
	end

	local block = hoveredObject
	print("[ConfigMode] Opening config for:", block.Name)
	return block
end

return ConfigMode
