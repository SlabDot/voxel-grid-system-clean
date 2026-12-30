# Data Format Documentation

## DataStore Structure

**DataStore Name:** `VoxelBuilderData_v1`
**Key Format:** `player_{userId}`

### Current Version: v4

```lua
{
    version = 4,

    -- Save slots (3 total, first 2 free)
    slots = {
        [1] = {
            objects = {
                {
                    t = "Grass",           -- templateName
                    px = 10.5,             -- position X (world coords)
                    py = 2.0,              -- position Y
                    pz = 15.5,             -- position Z
                    r = 0,                 -- rotation (0-3)
                    c = "Green",           -- color (optional)
                    m = "Grass",           -- material (optional)
                },
                -- ... more objects
            },
            timestamp = 1699999999,        -- Unix timestamp
            name = "My Build",             -- Slot name
        },
        [2] = { ... },
        [3] = { ... },  -- Premium slot
    },

    -- Active slot index
    activeSlot = 1,

    -- Player statistics
    stats = {
        blocksPlaced = 150,
        blocksRemoved = 30,
        totalPlayTime = 3600,              -- seconds
        likesReceived = 5,
        likesGiven = {},                   -- {[targetUserId] = true}
    },

    -- Premium slot purchase
    hasSlot3 = false,

    -- Plot permissions (NEW in v4)
    plotPermissions = {
        ["12345678"] = {                   -- Target userId (string key)
            hide = false,
            restrict = true,
            build = false,
        },
        ["87654321"] = {
            hide = true,
            restrict = false,
            build = true,
        },
    },
}
```

## Object Serialization

### Saved Format (Compact)

```lua
{
    t = "BlockName",      -- Template name (string)
    px = 10.5,            -- Position X (number, 2 decimal precision)
    py = 2.0,             -- Position Y
    pz = 15.5,            -- Position Z
    r = 0,                -- Rotation steps 0-3 (number)
    c = "Red",            -- Color name (string, optional)
    m = "Brick",          -- Material name (string, optional)
}
```

### Runtime Format (Expanded)

```lua
{
    templateName = "BlockName",
    position = Vector3.new(10.5, 2.0, 15.5),
    rotation = 0,
    color = "Red",
    material = "Brick",
}
```

## Object Attributes (In-Game)

Placed objects have these attributes set:

| Attribute | Type | Description |
|-----------|------|-------------|
| `ObjectId` | string | Unique identifier (UUID-like) |
| `OwnerId` | number | UserId of player who placed it |
| `TemplateName` | string | Block type name |

## Plot Attributes

Plot Models have these attributes:

| Attribute | Type | Description |
|-----------|------|-------------|
| `OwnerId` | number | UserId of current owner (nil if unclaimed) |
| `OwnerName` | string | Display name of owner |
| `GridSize` | number | Cell size (4) |
| `CellsX/Y/Z` | number | Grid dimensions |
| `GridOriginX/Y/Z` | number | Grid origin position |

## Block Template Attributes

Block templates in `ReplicatedStorage/Blocks/` have:

| Attribute | Type | Description |
|-----------|------|-------------|
| `GridFootprint` | string | JSON array of cells `[{x,y,z},...]` |
| `GridOriginX/Y/Z` | number | Footprint offset |
| `StartFromBottom` | boolean | Slab alignment |
| `DisplayName` | string | UI display name |
| `Category` | string | Category ID |
| `Price` | number | Block cost |
| `SupportMultipleColors` | boolean | Enable color picker |
| `SupportMultipleMaterials` | boolean | Enable material picker |

## Version Migration

### v3 → v4 Migration

When v3 data is loaded:
1. Check `version < 4`
2. Add `plotPermissions = {}`
3. Set `version = 4`
4. Save on next write

```lua
-- Migration code in PlotSaveManager
if data.version < 4 then
    data.plotPermissions = data.plotPermissions or {}
    data.version = 4
end
```

### v2 → v3 Migration

- Added `stats` table
- Added `hasSlot3` flag
- Converted cell coords to world coords

### v1 → v2 Migration

- Changed from single build to slot system
- Added `slots` array
- Added `activeSlot`

## Constants

| Constant | Value | Description |
|----------|-------|-------------|
| `MAX_SLOTS` | 3 | Total save slots |
| `FREE_SLOTS` | 2 | Free slots (1-2) |
| `MAX_OBJECTS_PER_PLOT` | 500 | Object limit per slot |
| `GRID_SIZE` | 4 | Studs per grid cell |
| `CACHE_DURATION` | 30 | Seconds to cache data |
| `RETRY_ATTEMPTS` | 3 | DataStore retry count |
| `RETRY_DELAY` | 2 | Seconds between retries |
| `DEBOUNCE_INTERVAL` | 10 | Seconds between save marks |
| `AUTO_SAVE_INTERVAL` | 300 | Seconds between auto-saves |

## Performance Optimizations

### Save Debouncing

The `markUnsaved()` function uses a 10-second debounce to prevent excessive DataStore writes:

```lua
-- In DataManager/Main.lua
local lastMarkedTime = {}
local DEBOUNCE_INTERVAL = 10

function DataManager.markUnsaved(player)
    local now = os.time()
    if lastMarkedTime[userId] and (now - lastMarkedTime[userId]) < DEBOUNCE_INTERVAL then
        return  -- Skip if marked recently
    end
    lastMarkedTime[userId] = now
    unsavedChanges[userId] = true
end
```

### Slot 3 Access Caching

Premium slot access is cached per-player to avoid repeated DataStore lookups:

```lua
-- In PlotSaveManager.lua
local slot3AccessCache = {}

function PlotSaveManager.canAccessSlot(player, slotIndex)
    if slot3AccessCache[userId] ~= nil then
        return slot3AccessCache[userId]  -- Return cached result
    end
    -- Load from DataStore and cache
end
```
