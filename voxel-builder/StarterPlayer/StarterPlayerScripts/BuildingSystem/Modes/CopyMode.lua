--[[
	CopyMode Module
	Handles copying placed blocks - hover to preview, click to select the block type
]]

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BuildState = require(script.Parent.Parent.Core.BuildState)
local RaycastManager = require(script.Parent.Parent.Core.RaycastManager)
local BlockFinder = require(script.Parent.Parent.Core.BlockFinder)
local DebugProfiler = require(script.Parent.Parent.Core.DebugProfiler)
local ObjectHighlight = require(ReplicatedStorage.ObjectHighlight)
local BlockUtility = require(ReplicatedStorage:WaitForChild("BlockUtility"))

local CopyMode = {}

-- State
local hoveredObject = nil
local isCopying = false
local renderConnection = nil

--[[
	Updates copy preview (highlights object under mouse in blue)
	Uses RaycastManager for throttled/cached raycasting
	Uses BlockFinder for cached block detection (no permission check - can copy any block)
]]
local function updatePreview()
	DebugProfiler.start("CopyMode.updatePreview")

	if not isCopying then
		DebugProfiler.stop("CopyMode.updatePreview")
		return
	end

	-- Use RaycastManager for throttled raycasting
	local result = RaycastManager.getMouseTarget()
	local hitInstance = result and result.Instance or nil

	-- Use BlockFinder for cached block detection (no permission check for copy)
	local targetObject = BlockFinder.findBlockCached(hitInstance, false)

	-- Only update highlight when hovered object changes (enter/leave)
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

	DebugProfiler.stop("CopyMode.updatePreview")
end

--[[
	Starts copy mode
]]
function CopyMode.start()
	if isCopying then return end

	isCopying = true

	-- Set up RaycastManager filter and enable placed blocks only mode
	RaycastManager.setFilter(RaycastManager.getDefaultFilter())
	RaycastManager.setPlacedBlocksOnly(true)  -- Only raycast against placed blocks for performance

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

	-- Destroy shared highlight (clean up on mode exit)
	ObjectHighlight.destroy()

	-- Clear BlockFinder cache
	BlockFinder.clearCache()

	-- Disable placed blocks only mode
	RaycastManager.setPlacedBlocksOnly(false)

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

	-- Use BlockUtility for template finding
	local templateName = BlockUtility.getTemplateName(hoveredObject)
	local template = BlockUtility.findTemplate(templateName)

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
		warn("[CopyMode] Block not found in BuildMenu:", templateName)
		return nil, nil, "Block '" .. templateName .. "' not found in BuildMenu"
	end
end

return CopyMode
