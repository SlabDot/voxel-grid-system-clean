--[[
	RaycastManager - Shared Raycasting for Building System

	Provides cached raycasting to avoid redundant raycasts from multiple modes.
	All building modes (PlaceMode, RemoveMode, CopyMode, ConfigMode) should use
	this manager instead of performing their own raycasts.

	Features:
	- Throttled raycasting (~60fps)
	- Cached results shared between modes
	- Configurable filter lists
]]

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local RaycastManager = {}

-- Configuration
local CONFIG = {
	RAYCAST_THROTTLE = 0.016, -- ~60fps (1/60)
	RAYCAST_DISTANCE = 500,   -- Max raycast distance in studs
}

-- State
local lastRaycastTime = 0
local cachedResult = nil
local cachedMousePosition = nil
local cachedRay = nil

-- Filter configuration
local filterList = {}
local filterType = Enum.RaycastFilterType.Exclude

-- Player references
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

--[[
	Updates the filter list for raycasts
	@param instances - Array of instances to filter
	@param type - Enum.RaycastFilterType (default: Exclude)
]]
function RaycastManager.setFilter(instances, raycastFilterType)
	filterList = instances or {}
	filterType = raycastFilterType or Enum.RaycastFilterType.Exclude
end

--[[
	Adds instances to the filter list
	@param instances - Array of instances to add
]]
function RaycastManager.addToFilter(instances)
	for _, instance in ipairs(instances) do
		table.insert(filterList, instance)
	end
end

--[[
	Clears the filter list
]]
function RaycastManager.clearFilter()
	filterList = {}
end

--[[
	Gets the default filter list (player character, preview objects, etc.)
]]
function RaycastManager.getDefaultFilter()
	local filter = {}

	-- Add player character
	if player.Character then
		table.insert(filter, player.Character)
	end

	-- Add common visualization folders
	local vizFolders = {
		workspace:FindFirstChild("GridVisualization"),
		workspace:FindFirstChild("FootprintVisualization"),
		workspace:FindFirstChild("PreviewModel"),
	}
	for _, folder in ipairs(vizFolders) do
		if folder then
			table.insert(filter, folder)
		end
	end

	return filter
end

--[[
	Performs a raycast from the mouse position, with throttling and caching
	@param forceRefresh - Skip cache and perform new raycast
	@return RaycastResult or nil
]]
function RaycastManager.getMouseTarget(forceRefresh)
	local now = tick()

	-- Return cached result if within throttle window
	if not forceRefresh and cachedResult ~= nil and (now - lastRaycastTime) < CONFIG.RAYCAST_THROTTLE then
		return cachedResult
	end

	-- Get mouse position
	local mouseLocation = UserInputService:GetMouseLocation()

	-- Create ray from camera
	local ray = camera:ViewportPointToRay(mouseLocation.X, mouseLocation.Y)

	-- Set up raycast params
	local raycastParams = RaycastParams.new()
	raycastParams.FilterDescendantsInstances = filterList
	raycastParams.FilterType = filterType

	-- Perform raycast
	local result = workspace:Raycast(ray.Origin, ray.Direction * CONFIG.RAYCAST_DISTANCE, raycastParams)

	-- Cache results
	cachedResult = result
	cachedMousePosition = mouseLocation
	cachedRay = ray
	lastRaycastTime = now

	return result
end

--[[
	Gets the cached raycast result without performing a new raycast
	@return RaycastResult or nil
]]
function RaycastManager.getCachedResult()
	return cachedResult
end

--[[
	Gets the cached ray used for the last raycast
	@return Ray { Origin, Direction }
]]
function RaycastManager.getCachedRay()
	return cachedRay
end

--[[
	Gets the cached mouse position
	@return Vector2
]]
function RaycastManager.getCachedMousePosition()
	return cachedMousePosition
end

--[[
	Performs a raycast with custom parameters (not cached)
	@param origin - Ray origin
	@param direction - Ray direction
	@param params - RaycastParams (optional)
	@return RaycastResult or nil
]]
function RaycastManager.raycast(origin, direction, params)
	params = params or RaycastParams.new()
	return workspace:Raycast(origin, direction, params)
end

--[[
	Invalidates the cache (call when filter changes, etc.)
]]
function RaycastManager.invalidateCache()
	cachedResult = nil
	lastRaycastTime = 0
end

--[[
	Sets the raycast throttle interval
	@param interval - Time in seconds between raycasts
]]
function RaycastManager.setThrottle(interval)
	CONFIG.RAYCAST_THROTTLE = interval
end

--[[
	Sets the maximum raycast distance
	@param distance - Distance in studs
]]
function RaycastManager.setDistance(distance)
	CONFIG.RAYCAST_DISTANCE = distance
end

return RaycastManager
