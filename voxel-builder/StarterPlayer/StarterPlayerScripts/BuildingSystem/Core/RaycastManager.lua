--[[
	RaycastManager - Shared Raycasting for Building System

	Provides cached raycasting to avoid redundant raycasts from multiple modes.
	All building modes (PlaceMode, RemoveMode, CopyMode, ConfigMode) should use
	this manager instead of performing their own raycasts.

	Features:
	- Throttled raycasting (~30fps for hover detection)
	- Cached results shared between modes
	- Tracks hit instance changes to avoid redundant processing
	- Configurable filter lists
	- "Placed blocks only" mode for efficient block detection
]]

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local RaycastManager = {}

-- Configuration
local CONFIG = {
	RAYCAST_THROTTLE = 0.033, -- ~30fps (1/30) - sufficient for hover detection
	RAYCAST_DISTANCE = 500,   -- Max raycast distance in studs
}

-- State
local lastRaycastTime = 0
local cachedResult = nil
local cachedHitInstance = nil  -- Track which instance was hit (for change detection)
local cachedMousePosition = nil
local cachedRay = nil
local cacheValid = false  -- Separate flag to handle nil results

-- Filter configuration
local filterList = {}
local filterType = Enum.RaycastFilterType.Exclude

-- "Placed blocks only" mode - uses collision group for efficient block detection
local PLACED_BLOCKS_GROUP = "PlacedBlocks"
local placedBlocksOnlyMode = false

-- Reusable RaycastParams (avoid allocation every frame)
local raycastParams = RaycastParams.new()
local placedBlocksParams = RaycastParams.new()  -- Params for placed blocks mode
placedBlocksParams.CollisionGroup = PLACED_BLOCKS_GROUP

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
	-- Update reusable params
	raycastParams.FilterDescendantsInstances = filterList
	raycastParams.FilterType = filterType
	-- Invalidate cache when filter changes
	cacheValid = false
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

	-- Return cached result if within throttle window (works for nil results too)
	if not forceRefresh and cacheValid and (now - lastRaycastTime) < CONFIG.RAYCAST_THROTTLE then
		return cachedResult
	end

	-- Get mouse position
	local mouseLocation = UserInputService:GetMouseLocation()

	-- Create ray from camera
	local ray = camera:ViewportPointToRay(mouseLocation.X, mouseLocation.Y)

	-- Choose params based on mode
	local paramsToUse = raycastParams
	if placedBlocksOnlyMode then
		-- Use collision group filtering for efficient placed block detection
		placedBlocksParams.FilterDescendantsInstances = filterList  -- Still exclude player, previews
		placedBlocksParams.FilterType = Enum.RaycastFilterType.Exclude
		paramsToUse = placedBlocksParams
	end

	-- Perform raycast
	local result = workspace:Raycast(ray.Origin, ray.Direction * CONFIG.RAYCAST_DISTANCE, paramsToUse)

	-- Track if hit instance changed
	local newHitInstance = result and result.Instance or nil

	-- Cache results
	cachedResult = result
	cachedHitInstance = newHitInstance
	cachedMousePosition = mouseLocation
	cachedRay = ray
	lastRaycastTime = now
	cacheValid = true

	return result
end

--[[
	Checks if the hit instance changed since last check
	Useful for modes to skip expensive processing when hovering same object
	@return boolean - true if hit instance is different from last call
]]
function RaycastManager.didHitInstanceChange()
	local currentHit = cachedResult and cachedResult.Instance or nil
	return currentHit ~= cachedHitInstance
end

--[[
	Gets the currently cached hit instance (or nil)
	@return Instance or nil
]]
function RaycastManager.getCachedHitInstance()
	return cachedHitInstance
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
	cachedHitInstance = nil
	lastRaycastTime = 0
	cacheValid = false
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

--[[
	Enables/disables placed blocks only mode
	When enabled, raycasts only hit objects in the "PlacedBlocks" collision group
	This dramatically improves performance for RemoveMode/ConfigMode/CopyMode
	@param enabled - true to enable, false to disable
]]
function RaycastManager.setPlacedBlocksOnly(enabled)
	placedBlocksOnlyMode = enabled
	cacheValid = false  -- Invalidate cache when mode changes
end

--[[
	Returns whether placed blocks only mode is enabled
	@return boolean
]]
function RaycastManager.isPlacedBlocksOnly()
	return placedBlocksOnlyMode
end

return RaycastManager
