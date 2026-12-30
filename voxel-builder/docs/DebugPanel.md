# Debug Panel Documentation

## Overview

The Debug Panel is an in-game monitoring tool that tracks all DataStore operations in real-time. It helps developers identify excessive saves, cache performance, potential throttling issues, and **memory leaks**.

**Added in:** v4.4 (Memory tracking added in v4.6)
**Access:** Press F9 in-game (admin only)

---

## Components

### Server Side

#### DataStoreMonitor (`ServerStorage/Debug/DataStoreMonitor.lua`)

Central monitoring module that tracks all DataStore operations.

**Features:**
- Circular event buffer (100 events max)
- Statistics tracking (saves, loads, cache hits/misses)
- Throttle detection
- Byte size tracking
- Remote event broadcasting

**API:**
```lua
local DataStoreMonitor = require(ServerStorage.Debug.DataStoreMonitor)

-- Record an event
DataStoreMonitor.recordEvent(eventType, playerName, details)
-- eventType: "save", "load", "cache_hit", "cache_miss", "throttle", "error", "info"

-- Get statistics (includes memory stats)
local stats = DataStoreMonitor.getStats()
-- Returns: { saveCount, loadCount, cacheHits, cacheMisses, throttleWarnings,
--            totalBytesSaved, playerCount, memoryStats }

-- Get recent events
local events = DataStoreMonitor.getRecentEvents(count)
-- Returns array of { timestamp, eventType, playerName, details }

-- Register a memory tracker (for custom tables)
DataStoreMonitor.registerMemoryTracker("TrackerName", function()
    local count = 0
    for _ in pairs(myTable) do count = count + 1 end
    return count
end)

-- Get all memory stats
local memStats = DataStoreMonitor.getMemoryStats()
-- Returns: { TrackerName = size, Players = count, ... }
```

### Client Side

#### DebugPanel (`StarterGui/DebugPanel/DebugPanel.lua`)

In-game UI panel for viewing DataStore activity.

**Features:**
- Real-time event log with color-coded entries
- Filter buttons by event type
- Statistics display (saves, loads, cache rate, bytes)
- **Server memory tracking** (DataCache, LoadedPlayers, etc.)
- **Client memory tracking** (PlotConns, PlacedObjs, HiddenObjs, etc.)
- Auto-refresh every 1 second for memory stats
- Toggle visibility with F9

---

## Event Types

| Type | Color | Description |
|------|-------|-------------|
| `save` | Green | DataStore write operation |
| `load` | Blue | DataStore read operation |
| `cache_hit` | Gray | Data served from cache |
| `cache_miss` | Yellow | Cache miss, loading from DataStore |
| `throttle` | Orange | Rapid save detected (potential throttle) |
| `error` | Red | DataStore operation failed |
| `info` | Dark Gray | Player join/leave, system events |

---

## Memory Tracking (v4.6+)

The debug panel monitors table sizes to detect memory leaks.

### Server Memory (from DataStoreMonitor)

| Label | Source | What It Tracks |
|-------|--------|----------------|
| **Players** | Players:GetPlayers() | Current player count |
| **Cache** | DataStoreCore.dataCache | Cached player data entries |
| **Loaded** | DataManager.loadedPlayers | Players whose data has been loaded |
| **Unsaved** | DataManager.unsavedChanges | Players with pending saves |
| **PlotObjs** | PlotManager.plotObjects | Server-side plot object tracking |

### Client Memory (local, updates every 1s)

| Label | Source | What It Tracks |
|-------|--------|----------------|
| **PlotConns** | PlotClient.plotConnections | Event connections per plot |
| **Placed** | BuildState.placedObjects | Client-side placed objects list |
| **PlotObjs** | BuildState.plotObjects | Client-side plot objects cache |
| **Hidden** | PermissionClient.hiddenObjects | Objects hidden via Hide permission |
| **BuildPerm** | PermissionClient.buildPermittedPlots | Plots where player has build permission |

### Detecting Memory Leaks

Watch these patterns to identify leaks:

1. **Player leaves but numbers don't decrease:**
   - Cache, Loaded, Unsaved should decrease when a player leaves
   - If they keep the same value = **memory leak**

2. **Numbers keep growing over time:**
   - PlotConns should stay stable (1 per active plot)
   - Hidden should return to 0 when unhiding
   - If numbers only increase = **memory leak**

3. **Expected behavior:**
   - Server Cache/Loaded ≈ Players count
   - Client PlotConns ≈ number of plots being watched
   - Hidden = 0 when no hide permissions active

---

## Remote Events

| Name | Type | Description |
|------|------|-------------|
| `DebugGetDataStoreStats` | Function | Returns current statistics |
| `DebugDataStoreEvent` | Event | Broadcasts events to listeners |
| `DebugToggleListener` | Event | Enable/disable event subscription |

---

## Usage

### Opening the Panel

1. Join the game as an admin (checked in DebugPanel.lua)
2. Press **F9** to toggle the panel

### Reading the Event Log

Events appear in real-time with format:
```
[HH:MM:SS] TYPE: PlayerName - Details
```

Example:
```
[14:23:45] save: Player1 - Saved 1247 bytes to DataStore
[14:23:46] cache_hit: Player2 - Loaded from cache
[14:23:50] throttle: Player1 - Rapid save detected (2 saves in <6s)
```

### Filtering Events

Click the filter buttons at the top to show/hide event types:
- **All** - Show all events
- **Save** - Only save operations
- **Load** - Only load operations
- **Cache** - Cache hits and misses
- **Errors** - Errors and throttle warnings

### Statistics Panel

The right side shows cumulative statistics:
- **Saves:** Total DataStore writes
- **Loads:** Total DataStore reads
- **Cache Hits:** Requests served from cache
- **Cache Misses:** Requests that needed DataStore
- **Throttle Warnings:** Potential throttle detections
- **Bytes Saved:** Total data written

---

## Integration

### Hooking DataStoreCore

The monitor is automatically hooked in `DataStoreCore.lua`:

```lua
-- In loadPlayerData
if monitor then
    if cached then
        monitor.recordEvent("cache_hit", player.Name, "Loaded from cache")
    else
        monitor.recordEvent("cache_miss", player.Name, "Loading from DataStore")
    end
    monitor.recordEvent("load", player.Name, "Loaded player data")
end

-- In savePlayerData
if monitor then
    local bytes = #HttpService:JSONEncode(data)
    monitor.recordEvent("save", player.Name, "Saved " .. bytes .. " bytes")
end
```

### Adding Custom Events

To log custom events from other modules:

```lua
local ServerStorage = game:GetService("ServerStorage")
local Debug = ServerStorage:FindFirstChild("Debug")
local DataStoreMonitor = Debug and require(Debug.DataStoreMonitor)

if DataStoreMonitor then
    DataStoreMonitor.recordEvent("custom_type", playerName, "Description")
end
```

---

## Performance Notes

- The circular buffer limits memory usage to 100 events
- Event broadcasting only occurs to subscribed clients
- Statistics use simple counters (O(1) operations)
- Filter state is cached to avoid repeated string operations

---

## Troubleshooting

### Panel not appearing

1. Check that you are an admin (userId check in DebugPanel.lua)
2. Verify F9 is not bound to another action
3. Check console for initialization errors

### Events not updating

1. Verify `DebugToggleListener` event exists in Remotes
2. Check that listener is enabled (toggle off and on)
3. Verify server is recording events (check server console)

### High throttle warnings

If you see many throttle warnings:
1. Check for rapid save loops
2. Increase `DEBOUNCE_INTERVAL` in DataManager/Main.lua
3. Review what triggers `markUnsaved()` calls
