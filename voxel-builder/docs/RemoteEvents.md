# Remote Events & Functions Reference

All remotes are created by `ServerScriptService/NetworkSetup.lua` and stored in `ReplicatedStorage/Remotes/`.

## Placement Events

| Name | Type | Direction | Parameters | Description |
|------|------|-----------|------------|-------------|
| `PlaceObject` | Event | Client → Server | `templateName, position, rotation, color, material` | Request to place an object |
| `RemoveObject` | Event | Client → Server | `objectId` | Request to remove an object |
| `DestroyBlock` | Event | Client → Server | `blockInstance` | Request to destroy a layer block |
| `ConfigureBlock` | Event | Client → Server | `objectId, color, material` | Configure block appearance |
| `ObjectPlaced` | Event | Server → All | `objectData` | Broadcast new object to all clients |
| `ObjectRemoved` | Event | Server → All | `objectId, plotId` | Broadcast removal to all clients |
| `BlockDestroyed` | Event | Server → All | `blockData` | Broadcast block destruction |
| `BlockConfigured` | Event | Server → All | `objectId, color, material` | Broadcast configuration change |

## Plot Events

| Name | Type | Direction | Parameters | Description |
|------|------|-----------|------------|-------------|
| `ClaimPlot` | Event | Client → Server | `plotId` | Request to claim a plot |
| `LeavePlot` | Event | Client → Server | (none) | Release current plot |
| `PlotOwnershipChanged` | Event | Server → All | `plotId, ownerId, ownerName` | Broadcast ownership change |
| `InitializePlotData` | Event | Server → Client | `plotData` | Send plot data to new owner |
| `GetAvailablePlots` | Function | Client → Server | (none) | Returns `{plotId: plotData}` |
| `GetPlotObjects` | Function | Client → Server | `plotId` | Returns objects on a plot |
| `ValidatePlacement` | Function | Client → Server | `position, footprint` | Check if placement is valid |

## Save System Events

| Name | Type | Direction | Parameters | Description |
|------|------|-----------|------------|-------------|
| `GetSaveSlots` | Function | Client → Server | (none) | Get all save slot info |
| `SaveToSlot` | Function | Client → Server | `slotIndex` | Save current build to slot |
| `LoadFromSlot` | Function | Client → Server | `slotIndex` | Load slot to current build |
| `DeleteSlot` | Function | Client → Server | `slotIndex` | Delete a save slot |
| `RenameSlot` | Function | Client → Server | `slotIndex, newName` | Rename a save slot |
| `SetActiveSlot` | Function | Client → Server | `slotIndex` | Set active save slot |
| `ClearPlot` | Function | Client → Server | (none) | Clear all objects from plot |
| `CanAccessPremiumSlots` | Function | Client → Server | (none) | Check if player has slot 3 |
| `PurchaseSlot3` | Function | Client → Server | (none) | Purchase premium slot |
| `SlotDataChanged` | Event | Server → Client | `slotData` | Notify slot data changed |

## Player Stats Events

| Name | Type | Direction | Parameters | Description |
|------|------|-----------|------------|-------------|
| `GetPlayerStats` | Function | Client → Server | (none) | Get player's stats |
| `StatsUpdated` | Event | Server → Client | `stats` | Stats were updated |
| `LikePlot` | Event | Client → Server | `plotOwnerId` | Like another player's plot |

## Permission/Manage Events

| Name | Type | Direction | Parameters | Description |
|------|------|-----------|------------|-------------|
| `GetPlotPermissions` | Function | Client → Server | (none) | Get all permissions for player's plot |
| `SetPlotPermission` | Function | Client → Server | `targetUserId, permType, value` | Set a single permission |
| `GetOnlinePlayers` | Function | Client → Server | (none) | Get list of online players |
| `PermissionChanged` | Event | Server → All | `plotOwnerId, targetUserId, permissions` | Permission changed notification |
| `GetBuildPermittedPlots` | Function | Client → Server | (none) | Get plots where player can build |

## Debug Events (Admin Only)

| Name | Type | Direction | Parameters | Description |
|------|------|-----------|------------|-------------|
| `DebugGetDataStoreStats` | Function | Client → Server | (none) | Get current DataStore statistics |
| `DebugDataStoreEvent` | Event | Server → Client | `eventData` | Broadcast DataStore event to listeners |
| `DebugToggleListener` | Event | Client → Server | `enabled` | Toggle debug event subscription |

## Usage Examples

### Placing an Object (Client)

```lua
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local PlaceObjectEvent = Remotes:WaitForChild("PlaceObject")

PlaceObjectEvent:FireServer(
    "Grass",                          -- templateName
    Vector3.new(10, 0, 10),          -- position
    0,                                -- rotation (0-3)
    "Green",                          -- color (optional)
    "Grass"                           -- material (optional)
)
```

### Handling ObjectPlaced (Client)

```lua
local ObjectPlacedEvent = Remotes:WaitForChild("ObjectPlaced")

ObjectPlacedEvent.OnClientEvent:Connect(function(objectData)
    -- objectData contains:
    -- .objectId, .templateName, .position, .rotation
    -- .color, .material, .ownerId, .plotId
end)
```

### Setting Permission (Client)

```lua
local SetPlotPermission = Remotes:WaitForChild("SetPlotPermission")

local success, error = SetPlotPermission:InvokeServer(
    12345678,    -- targetUserId
    "build",     -- permType: "hide", "restrict", or "build"
    true         -- value
)
```

### Saving to Slot (Client)

```lua
local SaveToSlot = Remotes:WaitForChild("SaveToSlot")

local success, message = SaveToSlot:InvokeServer(1) -- slot 1
if success then
    print("Saved!")
else
    warn("Save failed:", message)
end
```

### Getting Debug Stats (Client)

```lua
local DebugGetStats = Remotes:WaitForChild("DebugGetDataStoreStats")

local stats = DebugGetStats:InvokeServer()
-- stats contains:
-- .saveCount, .loadCount, .cacheHits, .cacheMisses
-- .throttleWarnings, .totalBytesSaved
print("Total saves:", stats.saveCount)
```

### Listening for Debug Events (Client)

```lua
local DebugToggle = Remotes:WaitForChild("DebugToggleListener")
local DebugEvent = Remotes:WaitForChild("DebugDataStoreEvent")

-- Enable listening
DebugToggle:FireServer(true)

-- Handle events
DebugEvent.OnClientEvent:Connect(function(eventData)
    -- eventData contains:
    -- .timestamp, .eventType, .playerName, .details
    print(string.format("[%s] %s: %s",
        eventData.eventType,
        eventData.playerName,
        eventData.details
    ))
end)
```
