--[[
	Top HUD - Main Orchestrator

	Manages all UI components at the top of the screen:
	- DailyRewardsHUD (daily login bonus button and popup)
	- PlaytimeRewardsHUD (playtime rewards button and popup)

	This module is initialized by the main UI (GridBuilderUI/MenuUI) after the ScreenGui is created.
	UIState is passed during initialization to avoid hardcoding folder names.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UIFramework = require(ReplicatedStorage.UIFramework.UIFramework)

-- Import top HUD components (script.Parent = TopHUD folder)
local DailyRewardsHUD = require(script.Parent.DailyRewardsHUD)
local PlaytimeRewardsHUD = require(script.Parent.PlaytimeRewardsHUD)

local TopHUD = {}

-- Shared state (set during initialize)
TopHUD.UIState = nil
TopHUD._initialized = false

-- ============================================================================
-- INITIALIZATION
-- ============================================================================
function TopHUD.initialize(UIState)
	-- Prevent multiple initializations
	if TopHUD._initialized then
		warn("[TopHUD] Already initialized, skipping")
		return
	end
	TopHUD._initialized = true

	-- Store UIState reference for components
	TopHUD.UIState = UIState

	-- Create HUD components (pass UIState to each)
	DailyRewardsHUD.create(UIState)
	PlaytimeRewardsHUD.create(UIState)

	print("[TopHUD] Initialized!")
end

-- ============================================================================
-- CLEANUP
-- ============================================================================
function TopHUD.cleanup()
	-- Clean up playtime timer
	if PlaytimeRewardsHUD.cleanup then
		PlaytimeRewardsHUD.cleanup()
	end
end

-- ============================================================================
-- EXPOSE COMPONENTS
-- ============================================================================
TopHUD.DailyRewardsHUD = DailyRewardsHUD
TopHUD.PlaytimeRewardsHUD = PlaytimeRewardsHUD

return TopHUD
