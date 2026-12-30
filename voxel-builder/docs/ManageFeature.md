# Manage Feature Documentation

## Overview

The **Manage** feature allows plot owners to control other players' interactions. It provides three permission toggles per player:

| Permission | Description | Enforcement |
|------------|-------------|-------------|
| **Hide** | Hides all blocks on the TARGET player's plot from YOUR view | Client-side (transparency) |
| **Restrict** | Prevents player from entering YOUR plot | Server-side (teleport enforcement) |
| **Build** | Allows player to place/remove blocks on YOUR plot | Server-side (permission check) |

**Important:** Restrict and Build are **mutually exclusive**. Enabling one automatically disables the other.

All settings persist to DataStore across game sessions.

---

## Architecture

```
┌─────────────────────────────────────────────────────────────────────┐
│                           CLIENT SIDE                                │
├─────────────────────────────────────────────────────────────────────┤
│                                                                      │
│  ┌──────────────────┐    ┌──────────────────┐                       │
│  │   ManageMenu.lua │    │PermissionClient  │                       │
│  │   (UI Panel)     │    │   (Hide Effect)  │                       │
│  └────────┬─────────┘    └────────┬─────────┘                       │
│           │                       │                                  │
│           │  RemoteFunctions      │  PermissionChanged Event        │
│           ▼                       ▼                                  │
├─────────────────────────────────────────────────────────────────────┤
│                           SERVER SIDE                                │
├─────────────────────────────────────────────────────────────────────┤
│                                                                      │
│  ┌──────────────────┐    ┌──────────────────┐                       │
│  │PermissionHandler │───▶│PlotPermission    │                       │
│  │  (Event Handlers)│    │   Manager        │                       │
│  └──────────────────┘    │ (Core Logic)     │                       │
│                          └────────┬─────────┘                       │
│                                   │                                  │
│  ┌──────────────────┐             │                                  │
│  │  PlotOwnership   │◀────────────┤  Build permission check         │
│  │  (canBuildAt)    │             │                                  │
│  └──────────────────┘             │                                  │
│                                   ▼                                  │
│                          ┌──────────────────┐                       │
│                          │ PlotSaveManager  │                       │
│                          │   (DataStore)    │                       │
│                          └──────────────────┘                       │
│                                                                      │
└─────────────────────────────────────────────────────────────────────┘
```

---

## File Structure

### Core Files

| Path | Purpose |
|------|---------|
| `ServerStorage/PlotSystem/PlotPermissionManager.lua` | Core permission logic, caching, and helper functions |
| `ServerScriptService/PermissionHandler.lua` | Network event handlers and restriction enforcement |
| `ServerScriptService/PlacementHandler.lua` | Server-side validation for place/remove/configure |
| `StarterGui/RightSideUI/ManageMenu.lua` | UI panel with player list and toggles |
| `StarterPlayer/StarterPlayerScripts/BuildingSystem/PermissionClient.lua` | Client-side hide effect and build permission tracking |
| `StarterPlayer/StarterPlayerScripts/BuildingSystem/BuildRegion.lua` | Multi-plot region detection |
| `StarterPlayer/StarterPlayerScripts/BuildingSystem/PlaceMode.lua` | Multi-plot placement support |
| `StarterPlayer/StarterPlayerScripts/BuildingSystem/RemoveMode.lua` | Permission-aware removal |
| `StarterPlayer/StarterPlayerScripts/BuildingSystem/ConfigMode.lua` | Permission-aware configuration |

### Modified Files

| Path | Changes |
|------|---------|
| `ServerScriptService/NetworkSetup.lua` | Added remote events/functions for permissions |
| `ServerScriptService/DataManager/PlotSaveManager.lua` | v4 migration, permission data methods |
| `ServerStorage/PlotSystem/PlotOwnership.lua` | Build permission check in `canBuildAt()` |
| `StarterGui/RightSideUI/RightMenuBar.lua` | Added "M" Manage button |
| `StarterGui/RightSideUI/init.lua` | Wired up ManageMenu component |
| `StarterPlayer/StarterPlayerScripts/BuildingSystem/PlotClient.lua` | Exposed grid visibility functions |
| `StarterPlayer/StarterPlayerScripts/BuildingSystem/init.lua` | P key toggles permitted plot grids |

---

## Data Structure

### DataStore Format (v4)

```lua
{
    version = 4,
    slots = { ... },           -- Save slots (unchanged)
    activeSlot = 1,            -- Active slot (unchanged)
    stats = { ... },           -- Player stats (unchanged)
    hasSlot3 = false,          -- Premium slot (unchanged)

    -- NEW: Plot permissions
    plotPermissions = {
        ["12345678"] = {       -- Target player UserId (string key)
            hide = false,
            restrict = true,
            build = false,
        },
        ["87654321"] = {
            hide = true,
            restrict = false,
            build = true,
        },
    }
}
```

### Runtime Cache (PlotPermissionManager)

```lua
permissionCache = {
    [ownerUserId] = {
        [targetUserId] = {
            hide = boolean,
            restrict = boolean,
            build = boolean,
        }
    }
}
```

---

## Remote Events & Functions

### RemoteFunctions

| Name | Direction | Parameters | Returns | Description |
|------|-----------|------------|---------|-------------|
| `GetPlotPermissions` | Client → Server | (none) | `{[userId]: {hide, restrict, build}}` | Get all permissions for current player's plot |
| `SetPlotPermission` | Client → Server | `targetUserId, permType, value` | `success, errorMsg` | Set a single permission |
| `GetOnlinePlayers` | Client → Server | (none) | `{{userId, displayName, username}, ...}` | Get list of online players (excluding self) |

### RemoteEvents

| Name | Direction | Parameters | Description |
|------|-----------|------------|-------------|
| `PermissionChanged` | Server → All Clients | `plotOwnerId, targetUserId, permissions` | Notify clients of permission changes |

---

## Module APIs

### PlotPermissionManager (Server)

```lua
-- Initialization
PlotPermissionManager.initialize()

-- Permission Getters
PlotPermissionManager.getPermission(ownerUserId, targetUserId, permType) → boolean
PlotPermissionManager.getAllPermissions(ownerUserId) → table
PlotPermissionManager.getPermissionsForTarget(ownerUserId, targetUserId) → {hide, restrict, build}

-- Permission Setters
PlotPermissionManager.setPermission(owner, targetUserId, permType, value) → success, error

-- Permission Checks (for other modules)
PlotPermissionManager.canPlayerBuildOnPlot(builderId, plotOwnerId) → boolean
PlotPermissionManager.isPlayerRestricted(playerId, plotOwnerId) → boolean
PlotPermissionManager.shouldHideObjectsFrom(viewerUserId, objectOwnerUserId) → boolean

-- Batch Getters
PlotPermissionManager.getHiddenPlayerIds(viewerUserId) → {userId, ...}
PlotPermissionManager.getRestrictedPlayerIds(plotOwnerId) → {userId, ...}
PlotPermissionManager.getBuildersForPlot(plotOwnerId) → {userId, ...}
```

### ManageMenu (Client)

```lua
ManageMenu.create(UIState)      -- Initialize UI
ManageMenu.open()               -- Show the menu
ManageMenu.close()              -- Hide the menu
ManageMenu.toggle()             -- Toggle visibility
ManageMenu.isOpen() → boolean   -- Check if open
ManageMenu.refreshPlayerList()  -- Refresh the player list
```

### PermissionClient (Client)

```lua
PermissionClient.initialize()                           -- Start listening for events
PermissionClient.isPlayerHidden(targetUserId) → bool    -- Check hide status
PermissionClient.getPermissions(targetUserId) → table   -- Get all permissions

-- Build Permission Functions
PermissionClient.isPlotPermitted(plotOwnerId) → bool    -- Check if has build permission
PermissionClient.showBuildPermittedGrid(plotOwnerId)    -- Show grid on permitted plot
PermissionClient.hideBuildPermittedGrid(plotOwnerId)    -- Hide grid on permitted plot
PermissionClient.toggleBuildPermittedGrids(enabled)     -- Toggle all permitted grids
PermissionClient.isPositionInPermittedPlot(position) → bool, plotPart, ownerUserId
PermissionClient.getPermittedPlotGridOrigin(ownerUserId) → Vector3
```

### BuildRegion (Client)

```lua
-- Callback registration (avoids circular dependency with PermissionClient)
BuildRegion.registerPermissionChecker(checker, gridOriginGetter)

-- Region checks (works with own plot AND permitted plots)
BuildRegion.isInRegion(position) → inRegion, plotType, ownerUserId
BuildRegion.getRegionInfo(position) → {inRegion, plotType, ownerUserId, gridOrigin, boundsPart}
```

---

## How Each Permission Works

### Hide

1. User toggles "Hide" for a player in ManageMenu
2. `SetPlotPermission` is called → server updates cache and DataStore
3. Server fires `PermissionChanged` to all clients
4. `PermissionClient` receives event on the plot owner's client
5. All `BasePart` objects with matching `OwnerId` attribute are made transparent
6. Original transparency values are stored for restoration

**Key Points:**
- Client-side only (other players still see the objects)
- Objects are made invisible, not deleted
- Collisions are disabled for hidden objects
- New objects from hidden players are automatically hidden

### Restrict

1. User toggles "Restrict" for a player in ManageMenu
2. Server updates permission and fires `PermissionChanged`
3. If player is currently on the plot, they are immediately teleported out
4. `PermissionHandler` runs a check every 2 seconds
5. Any restricted player found on a plot is teleported to their own plot (or spawn)

**Key Points:**
- Server-side enforcement (cannot be bypassed)
- Teleports to player's own plot, or game spawn if no plot
- 2-second polling interval for continuous enforcement

### Build

1. User toggles "Build" for a player in ManageMenu
2. Server updates permission and fires `PermissionChanged`
3. Client receives permission change:
   - `PermissionClient` tracks the build-permitted plot
   - Grid and wireframe visualization shown on permitted plot
   - `BuildRegion` registers callback for multi-plot detection
4. When the target player tries to place/remove/configure blocks:
   - Client-side: `RemoveMode` and `ConfigMode` only highlight modifiable blocks
   - Server-side: `PlacementHandler.canPlayerModifyObject()` validates request
   - Checks `PlotPermissionManager.canPlayerBuildOnPlot()`
   - Returns `true` if build permission is granted

**Client-Side Features:**
- Grid visualization on permitted plots (toggle with P key)
- Wireframe indicators during block placement
- `PlaceMode` tracks target plot for correct grid origin
- `RemoveMode` and `ConfigMode` check permissions before highlighting

**Key Points:**
- Server-side validation for ALL operations (place, remove, configure)
- Client shows grid/wireframes when permission granted
- Players can modify ANY block on permitted plots (not just their own)
- Uses callback pattern to avoid circular dependencies

---

## UI Design

### ManageMenu Layout

```
┌──────────────────────────────────────┐
│  Manage Players              [X]     │
│  Control who can access your plot    │
├──────────────────────────────────────┤
│            Hide  Restrict  Build     │
├──────────────────────────────────────┤
│ ┌──────────────────────────────────┐ │
│ │ [Avatar] PlayerName    [○] [○] [○]│ │
│ │          @username               │ │
│ └──────────────────────────────────┘ │
│ ┌──────────────────────────────────┐ │
│ │ [Avatar] PlayerName    [○] [○] [○]│ │
│ │          @username               │ │
│ └──────────────────────────────────┘ │
│                                      │
│      (scrollable player list)        │
│                                      │
└──────────────────────────────────────┘
```

### Toggle Colors

| Permission | On Color | Off Color |
|------------|----------|-----------|
| Hide | Red `(239, 68, 68)` | Gray `(60, 60, 75)` |
| Restrict | Yellow `(251, 191, 36)` | Gray `(60, 60, 75)` |
| Build | Green `(34, 197, 94)` | Gray `(60, 60, 75)` |

---

## Usage Examples

### Granting Build Permission

```lua
-- From server script
local PlotPermissionManager = require(ServerStorage.PlotSystem.PlotPermissionManager)

-- Grant build permission
PlotPermissionManager.setPermission(plotOwner, targetUserId, "build", true)

-- Check if someone can build
local canBuild = PlotPermissionManager.canPlayerBuildOnPlot(builderId, plotOwnerId)
```

### Checking Restrictions

```lua
-- From server script
local isRestricted = PlotPermissionManager.isPlayerRestricted(playerId, plotOwnerId)

if isRestricted then
    -- Player should not be on this plot
end
```

### Getting All Builders

```lua
-- From server script
local builders = PlotPermissionManager.getBuildersForPlot(plotOwnerId)
-- Returns array of userIds who have build permission
```

---

## Edge Cases

| Scenario | Behavior |
|----------|----------|
| Player leaves game | Removed from UI, runtime cache cleared, DataStore settings retained |
| Plot owner leaves | Restrictions lift temporarily, settings persist for next session |
| Self-permissions | Cannot set permissions for yourself (filtered out) |
| Build + Restrict | Mutually exclusive - enabling one disables the other |
| New player joins | Automatically appears in all Manage menus |
| Objects placed while hidden | Automatically hidden on the owner's client |

---

## Migration

When a player with v3 data joins:
1. `PlotSaveManager.migrateData()` detects v3
2. Adds empty `plotPermissions = {}`
3. Updates version to 4
4. Saves on next DataStore write

No player action required - migration is automatic and non-destructive.

---

## Testing Checklist

- [ ] Toggle states persist after menu close/reopen
- [ ] Permissions persist across game sessions (DataStore)
- [ ] Build permission allows other player to place blocks on your plot
- [ ] Build permission allows other player to remove ANY block on your plot
- [ ] Build permission allows other player to configure ANY block on your plot
- [ ] Build permission shows grid and wireframes on permitted plot
- [ ] P key toggles grid visibility on all permitted plots
- [ ] Without build permission, cannot highlight/select blocks on other plots
- [ ] Server rejects unauthorized remove/configure requests
- [ ] Hide makes objects transparent (not deleted)
- [ ] Hide restores objects when toggled off
- [ ] Restrict teleports player out of plot immediately
- [ ] Restrict prevents re-entry (2-second check)
- [ ] Player list updates when players join/leave
- [ ] UI scrolls properly with many players
- [ ] Toast notifications show for permission changes
