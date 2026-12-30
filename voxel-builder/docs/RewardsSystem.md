# Rewards & Inventory System

Complete documentation for the rewards, inventory, and item systems.

## Overview

The rewards system provides multiple ways for players to earn currency and items:
- **Daily Rewards** - 7-day login streak with escalating rewards
- **Playtime Rewards** - 12 milestone rewards based on total playtime
- **Spin Wheel** - Random prizes with free spins and purchasable tickets
- **Store** - Robux and in-game currency purchases

## Architecture

```
ReplicatedStorage/
└── BuildingConfig/
    ├── RewardsConfig.lua      # Currency rewards configuration
    └── ItemsConfig.lua        # Item definitions

ServerScriptService/
└── DataManager/
    ├── RewardsHandler.lua     # Currency rewards logic
    ├── InventoryHandler.lua   # Item management
    └── PlotSaveManager.lua    # DataStore v6 with inventory

StarterGui/
├── TopHUD/
│   ├── DailyRewardsHUD.lua    # Daily reward UI
│   └── PlaytimeRewardsHUD.lua # Playtime reward UI
├── RightSideUI/
│   ├── SpinsMenu.lua          # Spin wheel
│   └── StoreMenu.lua          # Store purchases
└── GridBuilderUI/
    └── MainToolbar.lua        # Toolbar with item slots 4-9
```

## Currency System

### Currency Types

| Currency | Icon | Primary Sources |
|----------|------|-----------------|
| Coins | 💰 | Daily rewards, playtime, spins, store |
| Diamonds | 💎 | Daily (Day 5+), playtime, spins, store |

### Getting/Setting Currency

```lua
local DataManager = require(ServerScriptService.DataManager.Main)

-- Add currency
DataManager.PlayerStats.addCoins(player, 100)
DataManager.PlayerStats.addDiamonds(player, 10)

-- Get stats
local stats = DataManager.PlayerStats.getStats(player)
print(stats.coins, stats.diamonds)
```

---

## Daily Rewards

7-day login streak that resets at midnight UTC.

### Configuration (RewardsConfig.lua)

```lua
daily = {
    resetHourUTC = 0, -- Midnight UTC
    rewards = {
        { day = 1, coins = 50,  diamonds = 0,  icon = "💰" },
        { day = 2, coins = 75,  diamonds = 0,  icon = "💰" },
        { day = 3, coins = 100, diamonds = 0,  icon = "💰" },
        { day = 4, coins = 150, diamonds = 0,  icon = "⛏", item = "wooden_pickaxe" },
        { day = 5, coins = 200, diamonds = 5,  icon = "💎" },
        { day = 6, coins = 300, diamonds = 0,  icon = "💰" },
        { day = 7, coins = 500, diamonds = 25, icon = "🎁", item = "builder_helmet" },
    },
}
```

### Server API

```lua
-- Claim daily reward (validates server-side)
local success, message, rewards, rewardData = RewardsHandler.claimDailyReward(player)
```

### Remote Functions

| Name | Type | Parameters | Returns |
|------|------|------------|---------|
| `ClaimDailyReward` | Function | (none) | success, message, rewards, rewardData |

---

## Playtime Rewards

12 milestone rewards based on total accumulated playtime.

### Configuration

```lua
playtime = {
    rewards = {
        { minutes = 5,   coins = 25,  diamonds = 0 },
        { minutes = 30,  coins = 150, diamonds = 5, item = "wooden_sword" },
        { minutes = 60,  coins = 300, diamonds = 10, item = "stone_pickaxe" },
        { minutes = 120, coins = 500, diamonds = 15, item = "speed_boots" },
        -- ... up to 300 minutes
    },
}
```

### Server API

```lua
-- Get total playtime (includes current session)
local seconds = RewardsHandler.getTotalPlaytime(player)

-- Claim playtime reward by index (1-12)
local success, message, rewards, rewardData = RewardsHandler.claimPlaytimeReward(player, rewardIndex)
```

### Remote Functions

| Name | Type | Parameters | Returns |
|------|------|------------|---------|
| `ClaimPlaytimeReward` | Function | rewardIndex | success, message, rewards, rewardData |

---

## Spin Wheel

Random prize wheel with free spins (hourly cooldown) and purchasable tickets.

### Configuration

```lua
spins = {
    freeSpinCooldown = 3600, -- 1 hour
    startingSpins = 3,       -- Given to new players
    prizes = {
        { name = "Common",   chance = 35, coins = 25,  diamonds = 0 },
        { name = "Tool!",    chance = 10, coins = 50,  diamonds = 0, item = "stone_sword" },
        { name = "JACKPOT",  chance = 3,  coins = 5000, diamonds = 100, item = "diamond_sword" },
    },
}
```

### Server API

```lua
-- Spin the wheel
local success, message, rewards, prizeIndex, prize = RewardsHandler.spinWheel(player, useFree)

-- Add spin tickets
RewardsHandler.addSpins(player, 5)
```

### Remote Functions

| Name | Type | Parameters | Returns |
|------|------|------------|---------|
| `SpinWheel` | Function | useFree: boolean | success, message, rewards, prizeIndex, prize |

---

## Item System

Items are giftable rewards that can be equipped to toolbar or character.

### Item Categories

| Category | Icon | Equipment Type |
|----------|------|----------------|
| Weapons | ⚔ | Toolbar (slots 4-9) |
| Tools | ⛏ | Toolbar (slots 4-9) |
| Hats | 👒 | Character |
| Accessories | 💎 | Character |

### Rarity System

| Rarity | Color |
|--------|-------|
| Common | Gray (180, 180, 180) |
| Uncommon | Green (100, 200, 100) |
| Rare | Blue (50, 150, 255) |
| Epic | Purple (180, 50, 255) |
| Legendary | Gold (255, 200, 50) |

### Item Definition (ItemsConfig.lua)

```lua
wooden_sword = {
    id = "wooden_sword",
    name = "Wooden Sword",
    description = "A simple sword made of wood",
    category = "weapons",
    rarity = "Common",
    icon = "🗡",
    toolbarSlot = true,  -- Can equip in slots 4-9
    stats = { damage = 10 },
    price = { coins = 100 },  -- nil for reward-only items
},
```

### Server API

```lua
local InventoryHandler = DataManager.Inventory

-- Grant item to player
InventoryHandler.grantItem(player, "wooden_sword", 1)

-- Check ownership
local owns = InventoryHandler.ownsItem(player, "wooden_sword")
local count = InventoryHandler.getItemCount(player, "wooden_sword")

-- Equip to toolbar (slots 4-9)
InventoryHandler.equipToToolbar(player, "wooden_sword", 4)
InventoryHandler.unequipFromToolbar(player, 4)

-- Equip to character
InventoryHandler.equipToCharacter(player, "builder_helmet", "hat")
InventoryHandler.unequipFromCharacter(player, "hat")

-- Purchase with currency
InventoryHandler.purchaseItem(player, "iron_sword")
```

### Remote Functions

| Name | Type | Parameters | Returns |
|------|------|------------|---------|
| `GetInventory` | Function | (none) | inventory table |
| `EquipItem` | Function | itemId, slotType, slotIndex | success, message |
| `UnequipItem` | Function | slotType, slotIndex | success, message |
| `PurchaseItem` | Function | itemId | success, message |

### Remote Events

| Name | Direction | Data |
|------|-----------|------|
| `InventoryChanged` | Server → Client | inventory table |
| `UseItem` | Client → Server | slotIndex (4-9) |

---

## DataStore Format (v6)

```lua
{
    version = 6,
    slots = { ... },           -- Save slots
    activeSlot = 1,
    stats = {
        coins = 0,
        diamonds = 0,
        likes = 0,
        wins = 0,
    },
    plotPermissions = { ... },
    rewards = {
        dailyStreak = 0,         -- Current streak day (1-7)
        lastDailyClaim = 0,      -- Unix timestamp
        totalPlaytime = 0,       -- Seconds
        claimedPlaytimeRewards = {},  -- { ["1"] = true, ["2"] = true }
        spins = 3,               -- Available spin tickets
        lastFreeSpin = 0,        -- Unix timestamp
    },
    inventory = {
        owned = {                -- { [itemId] = count }
            ["wooden_sword"] = 1,
            ["iron_pickaxe"] = 2,
        },
        toolbar = {              -- { [slotIndex] = itemId }
            ["4"] = "wooden_sword",
            ["5"] = "iron_pickaxe",
        },
        character = {            -- { hat = itemId, accessory = itemId }
            hat = "builder_helmet",
            accessory = "speed_boots",
        },
    },
}
```

---

## Toolbar Integration

Slots 1-3 are reserved for Build/Delete/Config tools.
Slots 4-9 display equipped items from inventory.

### MainToolbar API

```lua
-- Refresh toolbar from inventory
MainToolbar.refreshInventory()

-- Called when item slot is clicked
MainToolbar.onItemUsed = function(slotIndex, itemData)
    print("Used item:", itemData.name, "from slot", slotIndex)
end
```

### Keyboard Shortcuts

| Key | Action |
|-----|--------|
| 1 | Build tool |
| 2 | Delete tool |
| 3 | Config tool |
| 4-9 | Use equipped item |

---

## Adding New Items

1. Add definition to `ItemsConfig.lua`:
```lua
items = {
    new_item = {
        id = "new_item",
        name = "New Item",
        category = "weapons",
        rarity = "Rare",
        icon = "🔥",
        toolbarSlot = true,
        stats = { damage = 30 },
        price = { diamonds = 50 },
    },
}
```

2. (Optional) Add as reward in `RewardsConfig.lua`:
```lua
{ day = 7, coins = 500, diamonds = 25, item = "new_item" },
```

---

## Common Remotes Reference

| Remote | Type | Purpose |
|--------|------|---------|
| `GetRewardData` | Function | Get all reward tracking data |
| `ClaimDailyReward` | Function | Claim daily login reward |
| `ClaimPlaytimeReward` | Function | Claim playtime milestone |
| `SpinWheel` | Function | Spin the prize wheel |
| `BuyCurrencyItem` | Function | Purchase with coins/diamonds |
| `GetInventory` | Function | Get player's inventory |
| `EquipItem` | Function | Equip item to slot |
| `UnequipItem` | Function | Remove item from slot |
| `PurchaseItem` | Function | Buy item with currency |
| `RewardDataChanged` | Event | Server → Client notification |
| `InventoryChanged` | Event | Server → Client notification |

---

## Migration Notes

When updating from v5 to v6:
- Automatic migration adds empty `inventory` field
- Existing rewards data preserved
- No action required from players
