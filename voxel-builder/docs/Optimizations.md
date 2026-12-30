# Performance Optimizations (v4.4)

This document describes the performance optimizations implemented in v4.4.

---

## Overview

| Category | Optimization | Impact |
|----------|-------------|--------|
| Rendering | GridVisualizer part reduction | 92% fewer parts (400+ → ~34) |
| Rendering | Centralized RenderStepped | Eliminates leaked connections |
| Rendering | Cached raycasting | ~60fps throttle, shared across modes |
| Data | Save debouncing | Prevents excessive DataStore writes |
| Data | Slot 3 access caching | Reduces redundant DataStore reads |
| Network | Polling interval increase | 60% fewer restriction checks |
| Network | Online player caching | 5-second cache with event invalidation |
| General | Colors module caching | Single load instead of 3x |

---

## Rendering Optimizations

### 1. GridVisualizer Part Reduction

**File:** `ReplicatedStorage/GridSystem/GridVisualizer.lua`

**Before:** Created a vertical line at every grid intersection plus horizontal lines at every Y level.
- For a 10x10x10 grid: 100 vertical lines + 400+ horizontal lines = 500+ parts

**After:** Creates only:
- 4 corner pillars (one at each corner)
- Horizontal edge lines every 4 cells vertically

**Result:** ~34 parts for the same grid (92% reduction)

```lua
-- Corner pillars only (4 instead of cellsX * cellsZ)
local corners = {{0, 0}, {cellsX, 0}, {0, cellsZ}, {cellsX, cellsZ}}
for _, corner in ipairs(corners) do
    createLine(...)
end

-- Edge lines at every 4 Y levels instead of every level
local edgeLevelInterval = 4
for y = 0, cellsY, edgeLevelInterval do
    -- Create edge lines
end
```

### 2. Centralized RenderStepped Management

**File:** `StarterPlayer/StarterPlayerScripts/BuildingSystem/BuildState.lua`

**Before:** Each mode created its own RenderStepped connection, risking leaks if not properly disconnected.

**After:** Centralized connection management with automatic cleanup:

```lua
local activeConnections = {}
local currentMode = nil

function BuildState.setActiveMode(modeName, updateFunc)
    -- Clear ALL existing connections first
    BuildState.clearAllConnections()

    if updateFunc then
        currentMode = modeName
        activeConnections[modeName] = RunService.RenderStepped:Connect(updateFunc)
    end
end

function BuildState.clearAllConnections()
    for modeName, connection in pairs(activeConnections) do
        pcall(function() connection:Disconnect() end)
    end
    activeConnections = {}
    currentMode = nil
end
```

**Benefits:**
- Only one RenderStepped connection active at a time
- Safe disconnection with pcall
- No memory leaks from orphaned connections

### 3. Cached Raycasting

**File:** `StarterPlayer/StarterPlayerScripts/BuildingSystem/RaycastManager.lua`

**Before:** Each mode (PlaceMode, RemoveMode, CopyMode, ConfigMode) performed its own raycast every frame.

**After:** Single shared RaycastManager with throttling:

```lua
local CONFIG = {
    RAYCAST_THROTTLE = 0.016, -- ~60fps
    RAYCAST_DISTANCE = 500,
}

local cachedResult = nil
local lastRaycastTime = 0

function RaycastManager.getMouseTarget(forceRefresh)
    local now = tick()

    -- Return cached result if within throttle window
    if not forceRefresh and cachedResult ~= nil and
       (now - lastRaycastTime) < CONFIG.RAYCAST_THROTTLE then
        return cachedResult
    end

    -- Perform new raycast
    local result = workspace:Raycast(...)
    cachedResult = result
    lastRaycastTime = now
    return result
end
```

**Benefits:**
- All modes share the same raycast result
- Maximum of 60 raycasts per second
- Reduces CPU usage significantly

---

## Data Optimizations

### 4. Save Debouncing

**File:** `ServerScriptService/DataManager/Main.lua`

**Before:** Every `markUnsaved()` call immediately flagged the player for save.

**After:** 10-second debounce prevents rapid marking:

```lua
local CONFIG = {
    AUTO_SAVE_INTERVAL = 300,
    DEBOUNCE_INTERVAL = 10,
}

local lastMarkedTime = {}

function DataManager.markUnsaved(player)
    local userId = player.UserId
    local now = os.time()

    if lastMarkedTime[userId] and
       (now - lastMarkedTime[userId]) < CONFIG.DEBOUNCE_INTERVAL then
        return  -- Skip if marked recently
    end

    lastMarkedTime[userId] = now
    unsavedChanges[userId] = true
end
```

**Benefits:**
- Reduces DataStore write frequency
- Prevents throttling during rapid building

### 5. Slot 3 Access Caching

**File:** `ServerScriptService/DataManager/PlotSaveManager.lua`

**Before:** Every `canAccessSlot(3)` call loaded from DataStore if not in `purchasedSlot3` cache.

**After:** Dedicated cache that stores both true AND false results:

```lua
local slot3AccessCache = {}

function PlotSaveManager.canAccessSlot(player, slotIndex)
    if slotIndex <= CONFIG.FREE_SLOTS then
        return true
    end

    if slotIndex == 3 then
        local userId = player.UserId

        -- Check dedicated cache (stores true AND false)
        if slot3AccessCache[userId] ~= nil then
            return slot3AccessCache[userId]
        end

        -- Load and cache result
        local success, data = DataStoreCore.loadPlayerData(player)
        if success and data then
            slot3AccessCache[userId] = data.hasSlot3 or false
            return slot3AccessCache[userId]
        end

        -- Cache failure as false
        slot3AccessCache[userId] = false
        return false
    end
end

-- Clear on player leave
Players.PlayerRemoving:Connect(function(player)
    slot3AccessCache[player.UserId] = nil
end)
```

**Benefits:**
- Single DataStore read per player session
- Caches both positive and negative results

---

## Network Optimizations

### 6. Restriction Check Polling Interval

**File:** `ServerScriptService/PermissionHandler.lua`

**Before:** Restriction enforcement checked every 2 seconds.

**After:** Increased to 5 seconds:

```lua
-- Run restriction check periodically (every 5 seconds - optimized from 2s)
task.spawn(function()
    while true do
        task.wait(5)
        pcall(checkAllRestrictions)
    end
end)
```

**Benefits:**
- 60% reduction in restriction check frequency
- Still responsive enough for gameplay

### 7. Online Player List Caching

**File:** `StarterGui/RightSideUI/ManageMenu.lua`

**Before:** Every menu open called `GetOnlinePlayers` remote.

**After:** 5-second cache with event-based invalidation:

```lua
local onlinePlayersCache = nil
local onlinePlayersCacheTime = 0
local PLAYER_CACHE_DURATION = 5

local function getOnlinePlayers()
    local now = tick()

    -- Return cached if fresh
    if onlinePlayersCache and (now - onlinePlayersCacheTime) < PLAYER_CACHE_DURATION then
        return onlinePlayersCache
    end

    -- Fetch fresh data
    onlinePlayersCache = GetOnlinePlayers:InvokeServer()
    onlinePlayersCacheTime = now
    return onlinePlayersCache
end

-- Invalidate cache on player join/leave
Players.PlayerAdded:Connect(function()
    onlinePlayersCache = nil
    onlinePlayersCacheTime = 0
    if UIState.state.manageMenuOpen then
        ManageMenu.refreshPlayerList()
    end
end)

Players.PlayerRemoving:Connect(function()
    onlinePlayersCache = nil
    onlinePlayersCacheTime = 0
end)
```

**Benefits:**
- Reduces network calls when rapidly opening/closing menu
- Automatically refreshes when players join/leave

---

## General Optimizations

### 8. Colors Module Caching

**File:** `ServerScriptService/PlacementHandler.lua`

**Before:** Colors module loaded 3 times in different functions.

**After:** Single cached load:

```lua
local CachedColors = nil

local function getColors()
    if CachedColors then return CachedColors end

    local success, result = pcall(function()
        local BuildingConfig = ReplicatedStorage:FindFirstChild("BuildingConfig")
        if BuildingConfig then
            local Colors = BuildingConfig:FindFirstChild("Colors")
            if Colors then
                return require(Colors)
            end
        end
        return nil
    end)

    if success and result then
        CachedColors = result
        return CachedColors
    end
    return nil
end
```

**Benefits:**
- Single require() call instead of 3
- Cached for entire server lifetime

---

## Monitoring

To verify these optimizations are working, use the Debug Panel (F9):

- **Low save count** - Debouncing is working
- **High cache hit ratio** - Caching is effective
- **No throttle warnings** - DataStore limits not exceeded

See [DebugPanel.md](./DebugPanel.md) for detailed monitoring instructions.

---

## Future Optimization Opportunities

| Category | Opportunity | Priority |
|----------|-------------|----------|
| Data | Implement UpdateAsync for atomic operations | High |
| Data | Add validation in deserializeObjects | High |
| Network | Batch multiple permission changes | Medium |
| Rendering | Object pooling for placed blocks | Medium |
| General | Replace _G globals with proper dependencies | Medium |
