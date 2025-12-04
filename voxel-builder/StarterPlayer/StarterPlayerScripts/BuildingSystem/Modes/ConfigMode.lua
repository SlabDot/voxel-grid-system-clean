--[[
	ConfigMode Module
	Handles clicking on placed blocks to configure them (color/material)
]]

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BuildState = require(script.Parent.Parent.Core.BuildState)
local RaycastManager = require(script.Parent.Parent.Core.RaycastManager)
local BlockFinder = require(script.Parent.Parent.Core.BlockFinder)
local DebugProfiler = require(script.Parent.Parent.Core.DebugProfiler)
local ObjectHighlight = require(ReplicatedStorage.ObjectHighlight)

local ConfigMode = {}

-- State
local hoveredObject = nil
local isConfiguring = false
local renderConnection = nil

-- Config highlight color (yellow/orange)
local CONFIG_OUTLINE_COLOR = Color3.fromRGB(251, 191, 36)
local CONFIG_FILL_COLOR = Color3.fromRGB(255, 200, 80)

--[[
	Updates config preview (highlights object under mouse in yellow)
	Uses RaycastManager for throttled/cached raycasting
	Uses BlockFinder for cached block detection
]]
local function updatePreview()
	DebugProfiler.start("ConfigMode.updatePreview")

	if not isConfiguring then
		DebugProfiler.stop("ConfigMode.updatePreview")
		return
	end

	-- Use RaycastManager for throttled raycasting
	local result = RaycastManager.getMouseTarget()
	local hitInstance = result and result.Instance or nil

	-- Use BlockFinder for cached block detection (with permission check)
	local targetObject = BlockFinder.findBlockCached(hitInstance, true)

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

	DebugProfiler.stop("ConfigMode.updatePreview")
end

--[[
	Starts config mode
]]
function ConfigMode.start()
	if isConfiguring then return end

	isConfiguring = true

	-- Set up RaycastManager filter and enable placed blocks only mode
	RaycastManager.setFilter(RaycastManager.getDefaultFilter())
	RaycastManager.setPlacedBlocksOnly(true)  -- Only raycast against placed blocks for performance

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

	-- Destroy shared highlight (clean up on mode exit)
	ObjectHighlight.destroy()

	-- Clear BlockFinder cache
	BlockFinder.clearCache()

	-- Disable placed blocks only mode
	RaycastManager.setPlacedBlocksOnly(false)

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
