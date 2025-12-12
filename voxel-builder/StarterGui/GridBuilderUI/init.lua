--[[
	Grid Builder UI - Modular Design

	Main orchestrator that initializes and coordinates all UI components.

	Features:
	- 3 round tool buttons at bottom (Build/Delete/Config)
	- Full block inventory with categories and prices
	- Config popup for color/material
	- Favorites hotbar for quick access

	Module Structure:
	- UIState.lua      : Centralized state, colors, and UI references
	- UIHelpers.lua    : Shared utility functions
	- MainToolbar.lua  : Build/Delete/Config tool buttons
	- BuildMenu.lua    : Categories + Block grid menu
	- ConfigPopup.lua  : Color/Material configuration popup
	- ActionButtons.lua : R/Q/C action buttons
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- ============================================================================
-- REQUIRE MODULES
-- ============================================================================
local UIFramework = require(ReplicatedStorage.UIFramework.UIFramework)
local MenuManager = UIFramework.MenuManager
local UIState = require(script.Parent.UIState)
local UIHelpers = require(script.Parent.UIHelpers)
local MainToolbar = require(script.Parent.MainToolbar)
local BuildMenu = require(script.Parent.BuildMenu)
local ConfigPopup = require(script.Parent.ConfigPopup)
local ActionButtons = require(script.Parent.ActionButtons)

-- Right Side UI module (script.Parent = GridBuilderUI, script.Parent.Parent = StarterGui)
local RightSideUI = require(script.Parent.Parent.RightSideUI.Init)

-- Top HUD module (Daily Rewards, Playtime Rewards)
local TopHUD = require(script.Parent.Parent.TopHUD.Init)

-- ============================================================================
-- WAIT FOR DEPENDENCIES
-- ============================================================================
local PlacementSystem = nil
repeat
	task.wait()
	PlacementSystem = _G.PlacementSystem
until PlacementSystem

-- Load BuildingConfig
local BuildingConfig = require(ReplicatedStorage.BuildingConfig.BuildingConfig)

-- Store references in UIState for other modules to access
UIState.PlacementSystem = PlacementSystem
UIState.BuildingConfig = BuildingConfig

local isMultiplayer = PlacementSystem.isMultiplayer and PlacementSystem.isMultiplayer()
UIState.state.hasPlot = not isMultiplayer

-- ============================================================================
-- CROSS-MODULE COMMUNICATION
-- ============================================================================

-- Called when a tool is selected/deselected from MainToolbar
MainToolbar.onToolSelected = function(toolId)
	local state = UIState.state
	local previousTool = state.currentTool

	-- Save build menu state when leaving build mode
	if previousTool == "build" and toolId ~= "build" then
		state.buildMenuWasOpen = state.buildMenuOpen
	end

	-- Cancel any active modes first
	if PlacementSystem.isPlacing and PlacementSystem.isPlacing() then
		PlacementSystem.cancelPlacement()
	end
	if PlacementSystem.isRemoving and PlacementSystem.isRemoving() then
		PlacementSystem.cancelRemoveMode()
	end
	if PlacementSystem.isCopying and PlacementSystem.isCopying() then
		PlacementSystem.cancelCopyMode()
		ActionButtons.setCopyMode(false)
		state.copyModeActive = false
	end
	if PlacementSystem.isConfiguring and PlacementSystem.isConfiguring() then
		PlacementSystem.cancelConfigMode()
	end

	-- Close all menus when changing tools
	MenuManager.closeAll()

	-- Tool-specific actions
	if toolId == "build" then
		ActionButtons.show()  -- Show action buttons for build tool

		-- Restore menu state based on what user had before
		if state.buildMenuWasOpen then
			BuildMenu.open()
			ActionButtons.setOpen(true)
		else
			ActionButtons.setOpen(false)
		end

		-- Auto-start placement if there's a saved block
		if state.selectedBlock then
			PlacementSystem.startPlacement(state.selectedBlock)
		end
	elseif toolId == "delete" then
		PlacementSystem.startRemoveMode()
		ActionButtons.setOpen(false)  -- Sync Q button state
		ActionButtons.hide()  -- Hide action buttons
	elseif toolId == "config" then
		-- Start config mode - hover over blocks and click to configure
		PlacementSystem.startConfigMode()
		ActionButtons.setOpen(false)  -- Sync Q button state
		ActionButtons.hide()  -- Hide action buttons
	elseif toolId == nil then
		-- Tool deselected - already cancelled modes above
		ActionButtons.setOpen(false)  -- Sync Q button state
		ActionButtons.hide()  -- Hide action buttons
	end
end

-- Called when a block is selected from BuildMenu
BuildMenu.onBlockSelected = function(template)
	PlacementSystem.startPlacement(template)
	ActionButtons.setOpen(false)  -- Sync Q button when menu closes
	UIState.state.buildMenuWasOpen = false  -- Remember menu was closed after selection
end

-- Action button callbacks
ActionButtons.onRotate = function()
	if PlacementSystem and PlacementSystem.rotate then
		PlacementSystem.rotate()
	end
end

ActionButtons.onToggle = function(isOpen)
	if isOpen then
		-- Open build menu (select build tool if not already on it)
		if UIState.state.currentTool ~= "build" then
			MainToolbar.selectTool("build")
		else
			BuildMenu.open()
			UIState.state.buildMenuWasOpen = true  -- Remember user opened it
		end
	else
		-- Close build menu but STAY in build mode
		MenuManager.closeAll()
		UIState.state.buildMenuWasOpen = false  -- Remember user closed it
		-- Don't deselect tool - stay in build mode
	end
end

ActionButtons.onCopy = function()
	-- Only works in build mode
	if UIState.state.currentTool ~= "build" then
		return
	end

	-- Check if PlacementSystem has copy functions
	if not PlacementSystem.startCopyMode then
		warn("[CopyMode] PlacementSystem.startCopyMode not found! Make sure BuildingSystem is synced.")
		return
	end

	-- Toggle copy mode
	if PlacementSystem.isCopying and PlacementSystem.isCopying() then
		-- Cancel copy mode and resume placement
		PlacementSystem.cancelCopyMode()
		ActionButtons.setCopyMode(false)
		UIState.state.copyModeActive = false
		-- Resume placement with saved block
		if UIState.state.selectedBlock then
			PlacementSystem.startPlacement(UIState.state.selectedBlock)
		end
	else
		-- Cancel placement if active
		if PlacementSystem.isPlacing and PlacementSystem.isPlacing() then
			PlacementSystem.cancelPlacement()
		end
		-- Start copy mode
		PlacementSystem.startCopyMode()
		ActionButtons.setCopyMode(true)
		UIState.state.copyModeActive = true
	end
end

-- Callback when a block is copied (called from BuildingSystem)
_G.BuildingCopyCallback = function(template, metadata)
	ActionButtons.setCopyMode(false)
	UIState.state.copyModeActive = false

	if template then
		-- Select the copied block and start placement (with metadata)
		UIState.state.selectedBlock = template
		UIState.state.copiedMetadata = metadata  -- Store color/material metadata
		PlacementSystem.startPlacement(template, metadata)
		ActionButtons.setOpen(false)
		UIState.state.buildMenuWasOpen = false
	else
		-- Copy cancelled - resume placement with previously selected block
		if UIState.state.selectedBlock then
			PlacementSystem.startPlacement(UIState.state.selectedBlock)
		end
	end
end

-- Callback when a block is clicked in config mode
_G.BuildingConfigCallback = function(block)
	if block then
		ConfigPopup.open(block)
	end
end

-- ============================================================================
-- INPUT HANDLING
-- ============================================================================
local function handleInput(input, gameProcessed)
	if gameProcessed then return end

	-- Tool shortcuts 1-9 (dynamic based on toolbar slots)
	local keyToIndex = {
		[Enum.KeyCode.One] = 1,
		[Enum.KeyCode.Two] = 2,
		[Enum.KeyCode.Three] = 3,
		[Enum.KeyCode.Four] = 4,
		[Enum.KeyCode.Five] = 5,
		[Enum.KeyCode.Six] = 6,
		[Enum.KeyCode.Seven] = 7,
		[Enum.KeyCode.Eight] = 8,
		[Enum.KeyCode.Nine] = 9,
	}

	local slotIndex = keyToIndex[input.KeyCode]
	if slotIndex then
		MainToolbar.selectToolByIndex(slotIndex)
		return
	end

	-- Action button keys (R, C, Q) - all use ActionButtons callbacks for consistency
	if input.KeyCode == Enum.KeyCode.R then
		-- Rotate (like the R action button)
		if ActionButtons.onRotate then
			ActionButtons.onRotate()
		end
		-- Play ripple on button if visible
		local ui = UIState.ui
		if ui.rotateActionBtn then
			UIFramework.playRippleEffect(ui.rotateActionBtn, UIState.Colors.RotateBtn, 0.35)
		end
	elseif input.KeyCode == Enum.KeyCode.C then
		-- Copy (like the C action button)
		if ActionButtons.onCopy then
			ActionButtons.onCopy()
		end
		-- Play ripple on button if visible
		local ui = UIState.ui
		if ui.copyActionBtn then
			UIFramework.playRippleEffect(ui.copyActionBtn, UIState.Colors.CopyBtn, 0.35)
		end
	elseif input.KeyCode == Enum.KeyCode.Q then
		-- Toggle BuildMenu (like the Q action button)
		if UIState.state.selectedBlock then
			ActionButtons.toggle()  -- Changes button appearance and flips isOpen state
			-- Get the new state after toggling
			local isOpen = ActionButtons.isOpen()
			-- Actually open/close the menu
			if ActionButtons.onToggle then
				ActionButtons.onToggle(isOpen)
			end
			-- Play ripple on Q button if visible
			local ui = UIState.ui
			if ui.toggleActionBtn then
				-- Use current button color for ripple
				local rippleColor = ui.toggleActionBtn.BackgroundColor3
				UIFramework.playRippleEffect(ui.toggleActionBtn, rippleColor, 0.35)
			end
		end
	elseif input.KeyCode == Enum.KeyCode.Escape then
		MenuManager.closeAll()
		MainToolbar.deselectTool()
	end
end

-- ============================================================================
-- INITIALIZE
-- ============================================================================
local function initialize()
	-- Create main ScreenGui
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "GridBuilderUI"
	screenGui.ResetOnSpawn = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	-- Enable safe area insets for iPhone notches and other device cutouts
	screenGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	screenGui.Parent = playerGui
	UIState.ui.screenGui = screenGui

	-- Initialize framework managers
	UIFramework.SoundManager.initialize()
	UIFramework.PopupManager.initialize(screenGui)
	-- Toast auto-initializes on first show()

	-- Setup responsive scaling for different screen sizes
	UIFramework.setupResponsiveScaling(screenGui)

	-- Create all components
	MainToolbar.create()
	ActionButtons.create()
	BuildMenu.create()
	ConfigPopup.create()

	-- Initialize Right Side UI - pass UIState
	RightSideUI.initialize(UIState)

	-- Initialize Top HUD - pass UIState
	TopHUD.initialize(UIState)

	-- Connect input handler
	UserInputService.InputBegan:Connect(handleInput)

	-- Global callback for external events (e.g., from PlacementSystem)
	_G.BuildingUICallback = function(action)
		if action == "remove" then
			MainToolbar.selectTool("delete")
		elseif action == "deselect" then
			MainToolbar.deselectTool()
		end
	end
end

initialize()
