# Voxel Builder

The game itself: one folder per Roblox service. For what it does and how it is built see the [main README](../README.md).

## Setup

1. Copy each folder into the service with the same name. `init.lua` files become the script or module of their folder. `NetworkSetup`, `PlacementHandler` and the other files directly in `ServerScriptService` are Scripts, the rest are ModuleScripts.
2. Create `ReplicatedStorage/Blocks` with one folder per category (`Basic`, `Defense`, ...) and put block models with a PrimaryPart into them.
3. Open `SimpleFootprintPlugin.lua` as a local plugin, select a block, mark the cells it fills, add name, category and price, and save.
4. Allow Studio access to API services in the game settings, otherwise nothing is saved.

## Controls

| Key | Action |
|---|---|
| 1 to 9 | tools of the toolbar |
| Tab | list of plots |
| Click | place, remove, copy or configure |
| R | rotate by 90 degrees |
| Q | build menu |
| C | copy mode |
| X | remove mode |
| P | show the grid |
| Esc | cancel |

## Attributes of a block

| Attribute | Type | Meaning |
|---|---|---|
| `GridFootprint` | string | cells the block fills, as `x,y,z;x,y,z` |
| `GridOriginX`, `GridOriginY`, `GridOriginZ` | number | offset of the model |
| `StartFromBottom` | boolean | for slabs: align to the bottom of the cell |
| `DisplayName`, `Category` | string | shown in the build menu |
| `PriceMode` | string | `None`, `Coins` or `Amount` (not finished) |
| `Price` | number | coins |
| `SupportMultipleColors`, `SupportMultipleMaterials` | boolean | what the config mode offers |

## Settings

- Cell size: `GRID_SIZE` in `ReplicatedStorage/GridSystem/GridCore.lua`. `PlotSaveManager.lua`, `PlotVisuals.lua` and the two setup plugins repeat the number.
- Save slots and objects per plot: `ServerScriptService/DataManager/PlotSaveManager.lua`.
- Auto-save, every 300 seconds: `ServerScriptService/DataManager/Main.lua`.

More in [docs](docs/Architecture.md).

## License

Free to use in your Roblox projects. Attribution appreciated but not required.
