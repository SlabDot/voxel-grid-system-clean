--[[
	UIState - Centralized state management for GridBuilderUI

	Contains:
	- Colors table (from UIFramework + tool colors)
	- State table (UI state like currentTool, selectedCategory, etc.)
	- UI references table (screenGui, buttons, menus, etc.)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Import shared UIFramework
local UIFramework = require(ReplicatedStorage.UIFramework.UIFramework)

local UIState = {}

-- ============================================================================
-- COLORS (From UIFramework + Tool Colors)
-- ============================================================================
-- Use UIFramework.createColors() to merge Theme.Colors with ToolColors
UIState.Colors = UIFramework.createColors()

-- ============================================================================
-- STATE (Runtime state - GridBuilderUI specific)
-- ============================================================================
UIState.state = {
	currentTool = nil,           -- "build", "delete", "config"
	buildMenuOpen = false,
	buildMenuWasOpen = true,     -- Remember if menu was open when leaving build mode (default: open)
	configPopupOpen = false,
	selectedCategory = "Basic",
	selectedBlock = nil,
	selectedBlockCard = nil,     -- Currently highlighted block card UI element
	selectedFavorite = nil,
	hasPlot = true,              -- Will be updated by init
	favorites = {},              -- Array of template references
	viewportConnections = {},    -- RenderStepped connections for 3D previews (BuildMenu)
	configPreviewConnections = {}, -- RenderStepped connections for 3D previews (ConfigPopup)
	configTarget = nil,          -- Block being configured
	searchQuery = nil,           -- Current search query
	-- Copy mode
	copyModeActive = false,      -- Whether copy mode is active
	copyHoveredBlock = nil,      -- Currently hovered block in copy mode
	-- Save system
	saveMenuOpen = false,        -- Whether save menu is open
	saveSlots = {},              -- Cached slot data
	selectedSlot = nil,          -- Currently selected slot
	activeSlot = 1,              -- Currently active slot for auto-save (default: 1)
	isSaving = false,            -- Whether a save is in progress
	isLoading = false,           -- Whether a load is in progress
	isLoadingSlot = false,       -- Whether we're loading a slot (ignore change events)
	hasUnsavedChanges = false,   -- Whether there are unsaved changes (dirty flag)
	-- Player stats
	playerStats = {
		coins = 0,
		diamonds = 0,
		likes = 0,
		wins = 0,
	},
}

-- ============================================================================
-- UI REFERENCES (Populated by components)
-- ============================================================================
UIState.ui = {}

-- ============================================================================
-- EXTERNAL REFERENCES (Set by init.lua)
-- ============================================================================
UIState.PlacementSystem = nil
UIState.BuildingConfig = nil

return UIState
