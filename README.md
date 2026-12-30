# Voxel Grid System

A grid-based building system for Roblox where players claim plots and place blocks on a 3D voxel grid.

<!-- GIF: placing, rotating and removing blocks on a plot -->

Paths start in `voxel-builder`.

## Features

- **Blocks of any shape.** A block is a list of cells of 4 studs. It snaps, turns in steps of 90 degrees and collides by cells (`ReplicatedStorage/GridSystem`).
- **Four build modes.** Place, remove, copy and configure, with a live preview and highlights (`StarterPlayer/StarterPlayerScripts/BuildingSystem/Modes`).
- **Server checks every block.** Form of the message, coins, permission, free cells, plot borders (`ServerScriptService/PlacementHandler.lua`).
- **Plots and permissions.** Players claim a plot and decide for each other player: build, keep out, hide (`ServerStorage/PlotSystem`).
- **Save slots.** Two free and a third one to buy. Builds are saved relative to the plot and load on any plot (`ServerScriptService/DataManager/PlotSaveManager.lua`).
- **Footprint editor.** A Studio plugin to paint the cells of a block in 3D (`SimpleFootprintPlugin.lua`).
- **Economy around it.** Coins, shop, inventory, spin wheel, daily and playtime rewards (`ServerScriptService/DataManager`, `StarterGui`).
- **Debug panel.** Reads, writes, cache hits and memory of the running server (`StarterGui/DebugPanel`).

Not finished: Robux purchases are granted without paying, for tests (`ServerScriptService/PurchaseHandler.lua`), blocks that cost items instead of coins, and the effects of the sabotage menu.

## Built with

| Technology | What it does here | Where |
|---|---|---|
| [Luau](https://luau.org) | client, server, shared grid modules, plugins | `ReplicatedStorage/GridSystem/GridCore.lua` |
| [Studio plugins](https://create.roblox.com/docs/studio/plugins) | footprint editor, plot setup, menu builders | `SimpleFootprintPlugin.lua`, `Plugins` |
| [DataStoreService](https://create.roblox.com/docs/reference/engine/classes/DataStoreService) | builds, coins, permissions | `ServerScriptService/DataManager/DataStoreCore.lua` |
| [RemoteEvent](https://create.roblox.com/docs/reference/engine/classes/RemoteEvent) | placing, removing, plots | `ServerScriptService/NetworkSetup.lua` |
| [Raycasting](https://create.roblox.com/docs/workspace/raycasting) | cursor to cell, shared by all modes | `StarterPlayer/StarterPlayerScripts/BuildingSystem/Core/RaycastManager.lua` |
| [ViewportFrame](https://create.roblox.com/docs/reference/engine/classes/ViewportFrame) | blocks in menus and in the editor | `ReplicatedStorage/UIFramework/Layout/Preview3D.lua` |
| [Highlight](https://create.roblox.com/docs/reference/engine/classes/Highlight) | white, red or blue outline per mode | `ReplicatedStorage/ObjectHighlight.lua` |

[docs/TECHNOLOGY.md](docs/TECHNOLOGY.md) shows how each part is used, with code. [voxel-builder/docs](voxel-builder/docs/Architecture.md) has the architecture, the data format, the remote events and more.

## Work shown here

In git from December 4 to 17, 2025. 114 Lua files with about 42,900 lines in `voxel-builder` (counted on December 31, 2026).

| Work | In the history | Open first |
|---|---|---|
| Grid, plots, building, saves | December 4 | `ReplicatedStorage/GridSystem/GridSnapper.lua` |
| Build modes split, shared rays and highlights | December 4 to 5 | `StarterPlayer/StarterPlayerScripts/BuildingSystem/init.lua` |
| Right side menus, spin wheel, menu plugins | December 5 to 9 | `StarterGui/RightSideUI/init.lua` |
| Daily and playtime rewards, inventory | December 10 to 12 | `ServerScriptService/DataManager/RewardsHandler.lua` |
| Batched saves | December 12 | `ServerScriptService/DataManager/Main.lua` |
| Shop purchases, refund messages | December 12 to 17 | `ServerScriptService/PurchaseHandler.lua` |

## How it works

```mermaid
flowchart LR
    Cursor[Cursor ray] --> Snap[GridSnapper: cell] --> Preview
    Preview -- cells, rotation --> Server[PlacementHandler: checks]
    Server --> Plot[PlotGrid: filled cells]
    Server -- ObjectPlaced --> All[all players]
    Plot --> Save[PlotSaveManager: cells of the plot]
```

## Structure

- `voxel-builder/` the game, one folder per Roblox service, plus `Plugins/` and `docs/`
- `modern-ui-generator.lua`, `ui-generator-plugin.lua`, `ui-to-code-plugin.lua`, `watch-and-sync.js` general Studio tools for interfaces, not part of the building system

## Usage

Copy each folder in `voxel-builder/` into the matching service in Studio, add blocks as described in [voxel-builder/README.md](voxel-builder/README.md), then press Play.
The tools in the root folder sync with Argon (`default.project.json`) or can be saved as local plugins.

## Credits

The code uses no third-party libraries.

All rights reserved.
