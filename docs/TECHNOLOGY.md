# Technology

What this system uses, which problem each part solved, and where to look. The code excerpts are copied from this repo. Paths start in `voxel-builder`. More detail is in [voxel-builder/docs](../voxel-builder/docs/Architecture.md).

## The voxel grid

**Problem.** Blocks can have any shape: stairs, an L, a door that is three cells high. They have to snap, turn and collide in the same way for the preview, the server and the save.

**Approach.** A block is a list of cells, its footprint. All modules work with whole cell numbers and turn them into positions at the very end. `ReplicatedStorage/GridSystem/GridCore.lua` is the only place that knows how big a cell is. Rotation is done on the numbers and not with angles, so nothing is ever rounded (`GridFootprint.rotate`):

```lua
		if rotationSteps == 1 then
			-- 90° clockwise: x' = -z, z' = x
			newX = -z
			newZ = x
		elseif rotationSteps == 2 then
			-- 180°: x' = -x, z' = -z
			newX = -x
			newZ = -z
		elseif rotationSteps == 3 then
			-- 270° clockwise (90° counter-clockwise): x' = z, z' = -x
			newX = z
			newZ = -x
		end
```

After that the cells are moved so that the smallest one is 0, 0, 0. A turned block then starts at the cell under the cursor, whatever its shape.

**Collisions.** A plot has a table with one entry per filled cell, and the key is the text `x,y,z`. To check a placement means to look up a few keys. It does not get slower with the number of blocks (`ServerStorage/GridSystem/PlotGrid.lua`).

## Server checks every block

A client sends the name of a block, its cells and a rotation. `ServerScriptService/PlacementHandler.lua` first checks that the message has the right form, because a changed client can send anything:

```lua
			if type(cell.x) ~= "number" or type(cell.y) ~= "number" or type(cell.z) ~= "number" then
				warn("[PlacementHandler] Invalid cell coordinates at index", i, "from", player.Name)
				return
			end
			-- Bounds check for reasonable grid coordinates
			if math.abs(cell.x) > 1000 or math.abs(cell.y) > 1000 or math.abs(cell.z) > 1000 then
				warn("[PlacementHandler] Cell coordinates out of bounds at index", i, "from", player.Name)
				return
			end
```

Then come the coins, the permission for this plot, the free cells and the borders of the plot. The position is worked out from the cells on the server.

**Limits.** The server uses the cells that the client sends and does not compare them with the footprint of the block. A changed client could fill fewer cells than the block has. The server should work out the cells itself from position and rotation.

## Fewer rays, fewer parts

**Problem.** Four build modes each cast a ray from the cursor in every frame, and connections were left behind when a mode changed.

**Approach.** `StarterPlayer/StarterPlayerScripts/BuildingSystem/Core/RaycastManager.lua` casts for all of them, at most about 30 times a second, and keeps the result. "Nothing hit" is a result too, so a flag says whether the stored value counts:

```lua
	-- Return cached result if within throttle window (works for nil results too)
	if not forceRefresh and cacheValid and (now - lastRaycastTime) < CONFIG.RAYCAST_THROTTLE then
		return cachedResult
	end
```

For removing and copying, the ray only sees the collision group of placed blocks. `BuildState.setActiveMode` in the same folder keeps one frame connection and disconnects the last one when the mode changes. The grid lines were drawn at every crossing at first. Now `GridVisualizer.lua` draws the floor, four corner posts and a few edges.

## Saves that fit any plot

A player gets a different plot at every visit, so world positions are useless in a save. `ServerScriptService/DataManager/PlotSaveManager.lua` stores cells relative to the plot, with short keys to save space:

```lua
		local data = {
			t = obj.templateName,
			gx = gridX,  -- Grid cell X (integer)
			gy = gridY,  -- Grid cell Y (integer)
			gz = gridZ,  -- Grid cell Z (integer)
			r = obj.rotation or 0,
		}
```

Loading checks every entry and skips broken ones, and it still reads the older format with world positions. `DataStoreCore.lua` adds three attempts and a cache in front of [DataStoreService](https://create.roblox.com/docs/reference/engine/classes/DataStoreService).

**Debug panel.** `ServerStorage/Debug/DataStoreMonitor.lua` counts reads, writes, cache hits and bytes, and `StarterGui/DebugPanel` shows them in the game.

**Limits.** There is no lock against two servers holding the same player.

## Studio plugins

A plugin is a script that runs in Studio and can add windows to it.

- `SimpleFootprintPlugin.lua` is a small editor for footprints. It shows the block in a [ViewportFrame](https://create.roblox.com/docs/reference/engine/classes/ViewportFrame), the cells are painted layer by layer, and the result is saved as attributes on the block. New blocks need no code.
- `Plugins/PlotSetupPlugin.lua` creates plots with the folders and the grid origin that the server expects.
- The `...Builder.lua` files build menus as real objects from tables, with helpers from `Plugins/PluginHelpers.lua`. The result can be changed by hand in Studio.

## Interface without a framework

The menus use plain Roblox objects. `ReplicatedStorage/UIFramework` gives them the shared parts: theme, buttons, sliders, toasts, a manager that keeps one menu open, detection of phones, and turning 3D previews. A preview takes a table for its connections, so that a menu can stop all of them when it closes (`Layout/Preview3D.lua`):

```lua
	-- Store connection for cleanup if table provided
	if connectionsTable then
		table.insert(connectionsTable, connection)
	end
```

**Limits.** Every menu has to destroy its own objects and connections. A library like React does this part itself.

## Permissions

The owner of a plot can hide, keep out or invite each other player (`ServerStorage/PlotSystem/PlotPermissionManager.lua`). Building and keeping out are checked by the server, hiding only happens on the owner's screen. The check who stands in which plot used to compare all players with all players. It now goes through the players once, with a stored list of plots that is rebuilt when somebody joins or leaves (`ServerScriptService/PermissionHandler.lua`).
