# Voxel Builder - Architecture Overview

## Project Structure

```
voxel-builder/
├── ReplicatedStorage/           # Shared modules (client + server)
│   ├── GridSystem/              # Grid math and visualization
│   │   ├── GridCore.lua         # Constants (GRID_SIZE=4), helpers
│   │   ├── GridFootprint.lua    # 3D footprint definitions
│   │   ├── GridSnapper.lua      # Snapping and collision detection
│   │   └── GridVisualizer.lua   # Grid line rendering
│   ├── BuildingConfig/          # Block configuration
│   │   ├── BuildingConfig.lua   # Main config API
│   │   ├── Categories.lua       # Category definitions
│   │   ├── Blocks.lua           # Block definitions (fallback)
│   │   ├── Colors.lua           # Color palette
│   │   └── Materials.lua        # Material options
│   ├── UIFramework/             # Shared UI framework
│   │   ├── UIFramework.lua      # Main hub module
│   │   ├── Theme.lua            # Colors and theming
│   │   ├── Styling.lua          # addCorner, addStroke, etc.
│   │   ├── Animations.lua       # smoothTween, ripple, etc.
│   │   ├── Components.lua       # Component registry
│   │   ├── UIComponents.lua     # createLabel, createButton, etc.
│   │   ├── MenuManager.lua      # Menu state management
│   │   ├── Preview3D.lua        # 3D preview in ViewportFrames
│   │   ├── Toast.lua            # Toast notifications
│   │   ├── DeviceDetection.lua  # Mobile/Desktop detection
│   │   ├── ResponsiveScaling.lua# Viewport scaling
│   │   ├── Grid.lua             # UI grid positioning
│   │   ├── LayoutDefaults.lua   # Device-specific defaults
│   │   └── DefaultTools.lua     # Tool definitions
│   ├── Blocks/                  # Block templates by category
│   │   ├── Basic/
│   │   ├── Defense/
│   │   └── ...
│   ├── ObjectHighlight.lua      # Shared highlight system
│   └── WireframeUtility.lua     # Wireframe drawing
│
├── ServerScriptService/         # Server scripts
│   ├── NetworkSetup.lua         # Create RemoteEvents/Functions
│   ├── PlacementHandler.lua     # Validate & replicate placements
│   ├── PermissionHandler.lua    # Permission event handlers
│   ├── PlotBoardManager.lua     # Plot billboard management
│   ├── PlotIconManager.lua      # Plot icon management
│   ├── LeaderboardManager.lua   # Leaderboard system
│   ├── SaveSlotHandler.lua      # Save slot RPC handlers
│   ├── PlotSystem/
│   │   └── PlotAutoAssign.lua   # Auto-assign plots on join
│   └── DataManager/             # Data management system
│       ├── Main.lua             # DataManager orchestrator
│       ├── DataStoreCore.lua    # Core DataStore operations
│       ├── PlotSaveManager.lua  # Save slots & permissions
│       └── PlayerStatsManager.lua # Player statistics
│
├── ServerStorage/               # Server-only modules
│   ├── PlotSystem/
│   │   ├── PlotManager.lua      # Plot registration & ownership
│   │   ├── PlotOwnership.lua    # Owner tracking & canBuildAt
│   │   ├── PlotPermissionManager.lua # Permission logic & caching
│   │   └── PlotVisuals.lua      # Server-side plot visualization
│   ├── GridSystem/
│   │   └── PlotGrid.lua         # Per-plot grid tracking
│   └── Debug/
│       └── DataStoreMonitor.lua # DataStore event tracking & stats
│
├── StarterPlayer/
│   └── StarterPlayerScripts/
│       └── BuildingSystem/      # Client building logic
│           ├── init.lua         # Main controller, input handling
│           ├── BuildState.lua   # Centralized state & connection management
│           ├── PlaceMode.lua    # Placement preview & confirmation
│           ├── RemoveMode.lua   # Object removal
│           ├── CopyMode.lua     # Copy existing blocks
│           ├── ConfigMode.lua   # Block configuration (color/material)
│           ├── BuildRegion.lua  # Build boundary detection
│           ├── PlotClient.lua   # Multiplayer plot client
│           ├── BlockWireframes.lua # Block wireframe rendering
│           ├── PermissionClient.lua # Client-side hide effect
│           └── RaycastManager.lua # Shared cached raycasting
│
├── StarterGui/
│   ├── GridBuilderUI/           # Main building UI
│   │   ├── init.lua             # UI orchestrator
│   │   ├── UIState.lua          # Centralized state & colors
│   │   ├── UIHelpers.lua        # Utility functions
│   │   ├── MainToolbar.lua      # Build/Delete/Config buttons
│   │   ├── BuildMenu.lua        # Categories + block grid
│   │   ├── ActionButtons.lua    # R/Q/C action buttons
│   │   └── ConfigPopup.lua      # Color/material config popup
│   ├── RightSideUI/             # Right side menu system
│   │   ├── init.lua             # RightSideUI orchestrator
│   │   ├── RightMenuBar.lua     # 3x6 icon button grid
│   │   ├── SaveMenu.lua         # Save slot management
│   │   ├── ManageMenu.lua       # Player permissions UI
│   │   ├── CurrencyDisplay.lua  # Currency display
│   │   └── PlotBoardClient.lua  # Plot board client
│   ├── PlotSystem/
│   │   └── PlotSelection.lua    # Plot selection UI
│   └── DebugPanel/              # Debug monitoring UI (F9 toggle)
│       ├── init.lua             # Panel initialization
│       └── DebugPanel.lua       # DataStore event viewer
│
└── Plugins/
    ├── PlotSetupPlugin.lua       # Plot creation tool
    ├── PluginHelpers.lua         # Shared helpers of the menu builders
    └── *Builder.lua              # Build the menus as objects in Studio
SimpleFootprintPlugin.lua         # 3D footprint editor (next to this folder)
```

## Data Flow

### Placement Flow

```
Client                          Server
  │                               │
  │  PlaceMode.lua               │
  │  ├── User clicks             │
  │  ├── Preview validation      │
  │  └── Fire RemoteEvent        │
  │         ─────────────────────►
  │                               │  PlacementHandler.lua
  │                               │  ├── Validate position
  │                               │  ├── Check canBuildAt()
  │                               │  ├── Create object
  │                               │  └── Fire ObjectPlaced
  │         ◄─────────────────────
  │                               │
  │  All clients receive         │
  │  ObjectPlaced event          │
```

### Permission Flow

```
Client                          Server
  │                               │
  │  ManageMenu.lua              │
  │  └── Toggle permission       │
  │         ─────────────────────►
  │                               │  PermissionHandler.lua
  │                               │  ├── Validate request
  │                               │  ├── Update PlotPermissionManager
  │                               │  ├── Save to DataStore
  │                               │  └── Fire PermissionChanged
  │         ◄─────────────────────
  │                               │
  │  PermissionClient.lua        │
  │  └── Apply hide effect       │
```

### Save/Load Flow

```
Client                          Server
  │                               │
  │  SaveMenu.lua                │
  │  └── Click save slot         │
  │         ─────────────────────►
  │                               │  SaveSlotHandler.lua
  │                               │  ├── Get current objects
  │                               │  ├── Serialize to cell coords
  │                               │  └── Save via PlotSaveManager
  │         ◄─────────────────────
  │                               │
  │  Load slot                   │
  │         ─────────────────────►
  │                               │  ├── Load from DataStore
  │                               │  ├── Clear current objects
  │                               │  ├── Restore objects
  │                               │  └── Fire ObjectPlaced events
```

## Key Design Patterns

### 1. Modular UI Architecture

UI is split into independent modules that communicate via callbacks:
- `UIState.lua` - Shared state (colors, references, flags)
- Each module creates its own UI elements
- `init.lua` wires up callbacks between modules

### 2. Server Authority

All important game state is validated server-side:
- Placements validated by `PlacementHandler.lua`
- Permissions enforced by `PlotPermissionManager.lua`
- Data saved by `DataStoreCore.lua`

### 3. Plot-Based Organization

Everything is organized per-plot:
- Objects stored in `plot.part:FindFirstChild("PlacedObjects")`
- Permissions stored per-owner in DataStore
- Grid coordinates relative to plot origin

### 4. Event-Driven Updates

Changes propagate via RemoteEvents:
- `ObjectPlaced` / `ObjectRemoved` - Sync builds
- `PermissionChanged` - Sync permissions
- `PlotOwnershipChanged` - Sync plot ownership

### 5. Performance Optimizations

Key performance patterns implemented:
- **Centralized RenderStepped** - `BuildState.setActiveMode()` manages one active connection
- **Cached Raycasting** - `RaycastManager` casts at most about 30 rays per second, shared by all modes
- **Debounced Saves** - 10-second debounce prevents excessive DataStore writes
- **Online Player Caching** - 5-second cache with event-based invalidation
- **Slot 3 Access Caching** - Caches premium slot access to avoid repeated lookups

### 6. Debug Monitoring

The Debug system tracks all DataStore operations and memory usage:

**Server-side (`DataStoreMonitor.lua`):**
- Event recording (save, load, cache_hit, cache_miss, throttle, error, info)
- Statistics tracking with byte sizes
- Memory tracking via registered trackers (DataCache, LoadedPlayers, etc.)
- Player join/leave event logging

**Client-side (`DebugPanel.lua`):**
- In-game UI toggled with F9 (admin only)
- Real-time event log with color-coded entries
- Filter buttons by event type
- Server memory stats row
- Client memory stats row (PlotConns, PlacedObjs, HiddenObjs, BuildPerm)
- Auto-refresh every 1 second

## Constants

| Constant | Value | Location |
|----------|-------|----------|
| `GRID_SIZE` | 4 | `GridCore.lua` |
| `MAX_SLOTS` | 3 | `PlotSaveManager.lua` |
| `FREE_SLOTS` | 2 | `PlotSaveManager.lua` |
| `MAX_OBJECTS_PER_PLOT` | 500 | `PlotSaveManager.lua` |
| `DATA_STORE_NAME` | "VoxelBuilderData_v1" | `DataStoreCore.lua` |
| `DEBOUNCE_INTERVAL` | 10 | `DataManager/Main.lua` |
| `PLAYER_CACHE_DURATION` | 5 | `ManageMenu.lua` |
| `RAYCAST_THROTTLE` | 0.033 | `RaycastManager.lua` |

## Version History

| Version | Description |
|---------|-------------|
| v4.4 | Debug panel, save debouncing, GridVisualizer optimization, RaycastManager |
| v4.3 | CopyMode, shared ObjectHighlight, ActionButtons |
| v4.2 | Modular GridBuilderUI (7 modules) |
| v4.1 | Blocks folder migration, removed TestObjects |
| v4.0 | Plugin saves with metadata, modular config |
| v3.1 | Multiplayer, plots, DataStore |
| v3.0 | Ultra-simple redesign |
