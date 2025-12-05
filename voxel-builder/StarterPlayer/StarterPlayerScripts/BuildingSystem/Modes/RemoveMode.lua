--[[
	RemoveMode Module
	Handles block removal logic
]]

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BuildState = require(script.Parent.Parent.Core.BuildState)
local RaycastManager = require(script.Parent.Parent.Core.RaycastManager)
local BlockFinder = require(script.Parent.Parent.Core.BlockFinder)
local DebugProfiler = require(script.Parent.Parent.Core.DebugProfiler)
local ObjectHighlight = require(ReplicatedStorage.ObjectHighlight)

local RemoveMode = {}

--[[
	Starts remove mode for deleting placed objects
]]
function RemoveMode.start()
	-- Cancel placement if active
	if BuildState.isPlacing then
		local PlaceMode = require(script.Parent.PlaceMode)
		PlaceMode.cancel()
	end

	BuildState.isRemoving = true

	-- Set up RaycastManager filter and enable placed blocks only mode
	RaycastManager.setFilter(RaycastManager.getDefaultFilter())
	RaycastManager.setPlacedBlocksOnly(true)

	BuildState.clearRenderConnection()
	BuildState.renderConnection = RunService.RenderStepped:Connect(function()
		RemoveMode.updatePreview()
	end)

	print("Remove mode activated - hover over objects and click to remove")
end

--[[
	Cancels remove mode
]]
function RemoveMode.cancel()
	BuildState.clearRenderConnection()

	-- Destroy shared highlight (clean up on mode exit)
	ObjectHighlight.destroy()

	-- Clear BlockFinder cache
	BlockFinder.clearCache()

	-- Disable placed blocks only mode
	RaycastManager.setPlacedBlocksOnly(false)

	BuildState.isRemoving = false
	BuildState.hoveredObject = nil
	print("Remove mode cancelled")
end

--[[
	Removes a placed object and clears its grid cells (multiplayer-only)
]]
function RemoveMode.remove(object)
	if not object or not object.Parent then
		return false
	end

	-- Send removal request to server
	local objectId = object:GetAttribute("ObjectId")
	if objectId then
		local RemoveObjectEvent = BuildState.Remotes:WaitForChild("RemoveObject")
		RemoveObjectEvent:FireServer(objectId)
		print("Sent removal request to server for:", objectId)
		return true
	else
		warn("Object has no ObjectId attribute")
		return false
	end
end

--[[
	Updates remove preview (highlights object under mouse in red)
	Uses RaycastManager for throttled/cached raycasting
	Uses BlockFinder for cached block detection
]]
function RemoveMode.updatePreview()
	if not BuildState.isRemoving then return end

	DebugProfiler.start("RM.Total")

	-- Use RaycastManager for throttled raycasting
	DebugProfiler.start("RM.Raycast")
	local result = RaycastManager.getMouseTarget()
	local hitInstance = result and result.Instance or nil
	DebugProfiler.stop("RM.Raycast")

	-- Use BlockFinder for cached block detection (with permission check)
	DebugProfiler.start("RM.BlockFind")
	local targetObject = BlockFinder.findBlockCached(hitInstance, true)
	DebugProfiler.stop("RM.BlockFind")

	-- Only update highlight when object changes
	if targetObject ~= BuildState.hoveredObject then
		BuildState.hoveredObject = targetObject

		DebugProfiler.start("RM.Highlight")
		if targetObject then
			ObjectHighlight.showRemove(targetObject)
		else
			ObjectHighlight.hide()
		end
		DebugProfiler.stop("RM.Highlight")
	end

	DebugProfiler.stop("RM.Total")
end

--[[
	Confirms removal of hovered object
]]
function RemoveMode.confirmRemoval()
	if BuildState.hoveredObject then
		return RemoveMode.remove(BuildState.hoveredObject)
	end
	return false
end

return RemoveMode
