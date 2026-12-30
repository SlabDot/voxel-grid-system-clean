# Right Side Menu System - Complete Documentation

## Overview

This document covers the complete right sidebar menu system with 8 menu items, including architecture, implementation details, and identified code patterns for potential refactoring.

---

## System Architecture

### File Structure
```
StarterGui/RightSideUI/
├── init.lua                    # Orchestrator - wires all components
├── RightMenuBar.lua            # 2x4 button grid
├── SaveMenu.lua                # Save slot management (FULL)
├── ManageMenu.lua              # Player permissions (FULL)
├── CurrencyDisplay.lua         # Coins/diamonds display
├── PlotBoardClient.lua         # Plot board like button
├── SettingsMenu.lua            # Audio/graphics settings (FULL)
├── StoreMenu.lua               # Shop (PLACEHOLDER)
├── SpinsMenu.lua               # Spin wheel (PLACEHOLDER)
├── SabotageMenu.lua            # Sabotage options (PLACEHOLDER)
├── LoyaltyMenu.lua             # Loyalty rewards (PLACEHOLDER)
└── AssetsMenu.lua              # Inventory (PLACEHOLDER)

ReplicatedStorage/UIFramework/
├── Core/
│   ├── Styling.lua             # createImage, createBackgroundImage, createImageButton
│   ├── Theme.lua               # Colors, Typography, Spacing, Radius
│   └── Animations.lua          # smoothTween, playPopupOpen/Close
├── Components/
│   ├── Slider.lua              # Draggable slider control
│   ├── Toggle.lua              # ON/OFF toggle switch
│   ├── UIComponents.lua        # createLabel, createButton, createPanel
│   ├── BaseMenu.lua            # Base menu class (UNDERUTILIZED)
│   └── BasePopup.lua           # Base popup class (UNDERUTILIZED)
└── Managers/
    ├── MenuManager.lua         # Menu coordination, layers, animations
    └── PopupManager.lua        # Modal management

ServerScriptService/DataManager/
└── PlayerSettingsManager.lua   # Settings persistence
```

### Button Layout (RightMenuBar)
```
┌─────┬─────┐
│  M  │  S  │  Row 1: Manage | Save
├─────┼─────┤
│  $  │  O  │  Row 2: Store | Spins
├─────┼─────┤
│  !  │  A  │  Row 3: Sabotage | Assets
├─────┼─────┤
│  L  │  *  │  Row 4: Loyalty | Settings
└─────┴─────┘
```

---

## Components Created

### 1. UIFramework Extensions

**Styling.lua** - New image helpers:
- `createImage(config)` - ImageLabel with aspect ratio, corners
- `createBackgroundImage(parent, imageId, transparency)` - Full-size background
- `createImageButton(config)` - ImageButton with hover effects

**Slider.lua** - Draggable slider component:
- Track, fill, and draggable knob
- Click-to-set and drag support
- Touch support for mobile
- API: `setValue()`, `getValue()`, `setEnabled()`, `setColors()`

**Toggle.lua** - ON/OFF switch:
- Pill-shaped animated toggle
- ON/OFF label support
- API: `setValue()`, `getValue()`, `setEnabled()`, `setColors()`

### 2. Menu Implementations

| Menu | Status | Server | Features |
|------|--------|--------|----------|
| **SettingsMenu** | FULL | Yes | Music/SFX sliders, VFX/Quality toggles, DataStore persistence |
| **SaveMenu** | FULL | Yes | 3 slots, save/load/delete/rename, cooldowns |
| **ManageMenu** | FULL | Yes | Hide/Restrict/Build permissions |
| **StoreMenu** | PLACEHOLDER | No | Item grid, buy buttons (non-functional) |
| **SpinsMenu** | PLACEHOLDER | No | Wheel graphic, purchase buttons (non-functional) |
| **SabotageMenu** | PLACEHOLDER | No | Item list, use buttons (non-functional) |
| **LoyaltyMenu** | PLACEHOLDER | No | Reward preview, social buttons (non-functional) |
| **AssetsMenu** | PLACEHOLDER | No | Item grid + preview panel (non-functional) |

### 3. Server Components

**PlayerSettingsManager.lua**:
- Schema: `{ musicVolume, sfxVolume, vfxEnabled, lowQualityMode }`
- Remotes: `GetPlayerSettings`, `UpdatePlayerSetting`, `SettingsChanged`

**NetworkSetup.lua** additions:
- Settings remotes for client-server communication

---

## Repeating Code Patterns (Refactoring Opportunity)

### Pattern 1: Main Frame Creation (~20-30 lines per menu)
```lua
local menu = Instance.new("Frame")
menu.Name = "MenuName"
menu.Size = UDim2.new(0, CONFIG.MENU_WIDTH, 0, CONFIG.MENU_HEIGHT)
menu.Position = UDim2.new(0.5, 0, 0.5, 0)
menu.AnchorPoint = Vector2.new(0.5, 0.5)
menu.BackgroundColor3 = Colors.Background
menu.BackgroundTransparency = 0.05
menu.Visible = false
menu.Parent = ui.screenGui

UIFramework.addCorner(menu, 12)
UIFramework.addStroke(menu, Colors.SlotBorder, 2)

if CONFIG.BACKGROUND_IMAGE ~= "" then
    UIFramework.createBackgroundImage(menu, CONFIG.BACKGROUND_IMAGE, 0.3)
end
```
**Repeated in:** All 8 menus

### Pattern 2: Header Creation (~40-60 lines per menu)
```lua
local header = Instance.new("Frame")
header.Name = "Header"
header.Size = UDim2.new(1, 0, 0, 50)
header.BackgroundColor3 = CONFIG.HEADER_COLOR
header.BorderSizePixel = 0
header.Parent = menu

local headerCorner = Instance.new("UICorner")
headerCorner.CornerRadius = UDim.new(0, 12)
headerCorner.Parent = header

-- Fix bottom corners
local headerFix = Instance.new("Frame")
headerFix.Size = UDim2.new(1, 0, 0, 15)
headerFix.Position = UDim2.new(0, 0, 1, -15)
headerFix.BackgroundColor3 = CONFIG.HEADER_COLOR
headerFix.BorderSizePixel = 0
headerFix.Parent = header

-- Icon + Title + Close button
```
**Repeated in:** 6 popup menus (Store, Spins, Sabotage, Loyalty, Assets, Settings)

### Pattern 3: Close Button (~15 lines per menu)
```lua
local closeBtn = UI.createButton({
    name = "CloseBtn",
    size = UDim2.new(0, 32, 0, 32),
    position = UDim2.new(1, -10, 0.5, 0),
    anchor = Vector2.new(1, 0.5),
    bgColor = Color3.fromRGB(200, 80, 80),
    text = "X",
    textColor = Color3.new(1, 1, 1),
    cornerRadius = 6, minSize = 14, maxSize = 18,
    parent = header,
})
closeBtn.MouseButton1Click:Connect(function()
    MenuName.close()
end)
```
**Repeated in:** All 8 menus

### Pattern 4: MenuManager Registration (~15-20 lines per menu)
```lua
UIFramework.preparePopup(menu)

MenuManager.registerMenu({
    id = "menuId",
    frame = menu,
    layer = MenuManager.Layer.FLOATING_POPUP,
    onOpen = function()
        UIState.state.menuNameOpen = true
    end,
    onClose = function()
        UIState.state.menuNameOpen = false
    end,
})

local api = MenuManager.createAPI("menuId")
MenuName.open = api.open
MenuName.close = api.close
MenuName.toggle = api.toggle
MenuName.isOpen = api.isOpen
```
**Repeated in:** All 8 menus

### Pattern 5: CONFIG Table Structure
```lua
local CONFIG = {
    MENU_WIDTH = 400,
    MENU_HEIGHT = 450,
    BACKGROUND_IMAGE = "",
    HEADER_COLOR = Color3.fromRGB(R, G, B),
    ACCENT_COLOR = Color3.fromRGB(R, G, B),
    ITEMS = { ... },
}
```
**Repeated in:** All 8 menus

### Pattern 6: Scrolling Content Area (~30-45 lines per menu)
```lua
local content = Instance.new("ScrollingFrame")
content.Name = "Content"
content.Size = UDim2.new(1, -24, 1, -70)
content.Position = UDim2.new(0, 12, 0, 58)
content.BackgroundTransparency = 1
content.ScrollBarThickness = 4
content.AutomaticCanvasSize = Enum.AutomaticSize.Y
content.Parent = menu

local listLayout = Instance.new("UIListLayout")
listLayout.Padding = UDim.new(0, 12)
listLayout.Parent = content
```
**Repeated in:** 6 menus

---

## Estimated Code Duplication

| Pattern | Lines/Menu | Menus | Total Lines |
|---------|------------|-------|-------------|
| Main frame | 25 | 8 | 200 |
| Header | 50 | 6 | 300 |
| Close button | 15 | 8 | 120 |
| MenuManager | 18 | 8 | 144 |
| CONFIG | 20 | 8 | 160 |
| Scroll area | 35 | 6 | 210 |
| **TOTAL** | | | **~1,134 lines** |

---

## Refactoring Recommendation: BaseMenu Adoption

The UIFramework includes `BaseMenu.lua` and `BasePopup.lua` which are **NOT being used** by any of the current menus. Adopting these would:

1. **Reduce each menu to ~50-100 lines** (vs current 250-400 lines)
2. **Centralize header, close button, and registration**
3. **Enable global theme changes**
4. **Standardize animations and behavior**

### Proposed Menu Structure After Refactoring:
```lua
local MenuName = {}

local CONFIG = {
    MENU_WIDTH = 400,
    MENU_HEIGHT = 450,
    HEADER_COLOR = Color3.fromRGB(...),
    ITEMS = { ... },
}

function MenuName.create(uiState)
    local base = BaseMenu.create({
        id = "menuId",
        title = "Menu Title",
        icon = "⚙",
        width = CONFIG.MENU_WIDTH,
        height = CONFIG.MENU_HEIGHT,
        headerColor = CONFIG.HEADER_COLOR,
        uiState = uiState,
    })

    -- Only custom content here
    MenuName.createContent(base.content)

    return base
end

function MenuName.createContent(parent)
    -- Menu-specific UI only
end

return MenuName
```

---

## How to Customize Menus

### Adding Custom Background Images
Each menu has a CONFIG section:
```lua
local CONFIG = {
    BACKGROUND_IMAGE = "rbxassetid://123456789",  -- Your uploaded image
}
```

### Changing Colors
```lua
local CONFIG = {
    HEADER_COLOR = Color3.fromRGB(138, 43, 226),  -- Purple
    ACCENT_COLOR = Color3.fromRGB(0, 200, 100),   -- Green
}
```

### Adding Items (Store/Sabotage/etc)
```lua
local CONFIG = {
    ITEMS = {
        { name = "Item Name", price = 100, image = "rbxassetid://..." },
        { name = "Another Item", price = 250, image = "" },
    },
}
```

---

## Files Modified/Created

### New Files Created:
1. `ReplicatedStorage/UIFramework/Components/Slider.lua`
2. `ReplicatedStorage/UIFramework/Components/Toggle.lua`
3. `StarterGui/RightSideUI/SettingsMenu.lua`
4. `StarterGui/RightSideUI/StoreMenu.lua`
5. `StarterGui/RightSideUI/SabotageMenu.lua`
6. `StarterGui/RightSideUI/LoyaltyMenu.lua`
7. `StarterGui/RightSideUI/SpinsMenu.lua`
8. `StarterGui/RightSideUI/AssetsMenu.lua`
9. `ServerScriptService/DataManager/PlayerSettingsManager.lua`

### Files Modified:
1. `ReplicatedStorage/UIFramework/Core/Styling.lua` - Added image helpers
2. `ReplicatedStorage/UIFramework/UIFramework.lua` - Exported Slider, Toggle, image helpers
3. `StarterGui/RightSideUI/RightMenuBar.lua` - Changed to 2x4 grid, 8 buttons
4. `StarterGui/RightSideUI/init.lua` - Wired all 8 menus
5. `ServerScriptService/NetworkSetup.lua` - Added settings remotes
6. `ServerScriptService/DataManager/Main.lua` - Initialize PlayerSettingsManager

---

## Known Issues / Future Work

1. **Placeholder menus lack server communication** - Store, Spins, Sabotage, Loyalty need actual remotes
2. **BaseMenu/BasePopup not adopted** - ~1,100 lines of duplicated code could be eliminated
3. ~~**Inconsistent error handling**~~ - FIXED: All menus now use `Toast.error()` for user feedback + `warn()` for console logging
4. **CurrencyDisplay doesn't use MenuManager** - Architecturally correct (it's a persistent widget, not a popup)

## Recent Improvements

### Error Handling Standardization
- **SettingsMenu**: Added Toast import and error feedback for load/save failures
- **All placeholder menus**: Now show "coming soon" Toast messages instead of silent print() calls

### Toast Feedback for Placeholder Features
All placeholder menus now show user-friendly Toast notifications:
- StoreMenu: "Store coming soon!"
- SpinsMenu: "Spins coming soon!"
- SabotageMenu: "Sabotage coming soon!"
- LoyaltyMenu: "Loyalty rewards coming soon!"
- AssetsMenu: "Inventory coming soon!"
