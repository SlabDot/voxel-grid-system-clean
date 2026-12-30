# Plot System Documentation

## Overview

The plot system manages multiplayer building areas. Each player is assigned a plot where they can place and remove blocks. Objects are stored per-plot, and data is saved/loaded relative to the plot (not absolute world positions).

## Key Components

### Server-Side
- `ServerStorage/PlotSystem/PlotManager.lua` - Core plot management (claim, leave, get player plot)
- `ServerScriptService/PlotSystem/PlotAutoAssign.lua` - Auto-assigns players to available plots on join
- `ServerScriptService/PlacementHandler.lua` - Handles placement/removal requests from clients
- `ServerScriptService/DataManager/Main.lua` - Handles save/load and object restoration

### Client-Side
- `StarterPlayerScripts/BuildingSystem/PlotClient.lua` - Handles plot events, object sync, grid visibility

## Plot Object Structure

When you call `PlotManager.getPlayerPlot(player)`, you get a plot table with:

```lua
{
    id = "Plot 1",           -- String identifier
    part = <Instance>,       -- Direct reference to workspace Model/Part
    gridOriginX = 0,         -- Grid origin X coordinate
    gridOriginY = 10,        -- Grid origin Y coordinate (floor height)
    gridOriginZ = 0,         -- Grid origin Z coordinate
    cellsX = 25,             -- Grid width in cells
    cellsY = 10,             -- Grid height in cells
    cellsZ = 25,             -- Grid depth in cells
    bounds = {...},          -- Boundary coordinates
    -- ... other properties
}
```

## Critical Rule: Using plot.part

**ALWAYS use `plot.part` to access the plot's workspace instance.** Never search for the plot by name.

### Correct Pattern

```lua
local plot = PlotManager.getPlayerPlot(player)
local plotPart = plot.part

-- Get or create PlacedObjects folder
local placedFolder = plotPart:FindFirstChild("PlacedObjects")
if not placedFolder then
    placedFolder = Instance.new("Folder")
    placedFolder.Name = "PlacedObjects"
    placedFolder.Parent = plotPart
end

-- Parent objects to the plot folder
newObject.Parent = placedFolder
```

### Wrong Pattern (DO NOT USE)

```lua
-- WRONG: Searching globally
local placedFolder = workspace:FindFirstChild("PlacedObjects")
newObject.Parent = placedFolder or workspace

-- WRONG: Searching by plot ID string
local plotsFolder = workspace:FindFirstChild("PlayerPlots")
local plotPart = plotsFolder:FindFirstChild(plotId)  -- Use plot.part instead!
```

## Folder Hierarchy

```
workspace/
  PlayerPlots/
    Plot 1/                    <- plot.part points here
      PlacedObjects/           <- Objects go here
        Grass_abc123
        Stone_def456
      GridVisualization/       <- Optional pre-made grid
      Limit (Part)             <- Build boundary
      Spawn (Part)             <- Player spawn point
    Plot 2/
      PlacedObjects/
      ...
```

## Save/Load System

### Saving
- Objects are serialized with **cell coordinates** (cx, cy, cz), not world positions
- This allows builds to load on ANY plot, regardless of its world position
- Color and material customizations are saved

### Loading/Restore
- When restoring, use `plot.part` to get the PlacedObjects folder
- Cell coordinates are converted back to world positions using the plot's grid origin
- Objects are parented to the plot-specific folder, NOT workspace

### Data Format (v3)

```lua
{
    version = 3,
    activeSlot = 1,
    slots = {
        [1] = {
            objects = {
                { t = "Grass", cx = 5, cy = 0, cz = 3, r = 0, color = "Green", material = "Grass" },
                -- ...
            },
            timestamp = 1234567890,
            name = "My Build"
        }
    }
}
```

## Common Issues

### Objects appearing in workspace root
**Cause:** Code using `workspace:FindFirstChild("PlacedObjects")` instead of `plot.part`
**Fix:** Always use `plot.part:FindFirstChild("PlacedObjects")`

### Objects loading on wrong plot
**Cause:** Saving absolute world positions instead of relative cell coordinates
**Fix:** Save cx/cy/cz (cell coords), not px/py/pz (world positions)

### Grid showing for all plots
**Cause:** Not hiding other plots' grids when player claims a plot
**Fix:** Hide all plot grids first, then show only the player's plot grid
