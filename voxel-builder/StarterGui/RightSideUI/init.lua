--[[
	Right Side UI - Main Orchestrator

	Manages all UI components on the right side of the screen:
	- RightMenuBar (3x6 icon button grid)
	- SaveMenu (save slot management popup)

	This module is initialized by the main UI (GridBuilderUI/MenuUI) after the ScreenGui is created.
	UIState is passed during initialization to avoid hardcoding folder names.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UIFramework = require(ReplicatedStorage.UIFramework.UIFramework)
local MenuManager = UIFramework.MenuManager

-- Import right-side components (script.Parent = RightSideUI folder)
local RightMenuBar = require(script.Parent.RightMenuBar)
local SaveMenu = require(script.Parent.SaveMenu)
local ManageMenu = require(script.Parent.ManageMenu)
local CurrencyDisplay = require(script.Parent.CurrencyDisplay)
local PlotBoardClient = require(script.Parent.PlotBoardClient)

local RightSideUI = {}

-- Shared state (set during initialize)
RightSideUI.UIState = nil

-- ============================================================================
-- INITIALIZATION
-- ============================================================================
function RightSideUI.initialize(UIState)
	-- Store UIState reference for components
	RightSideUI.UIState = UIState

	-- Create components (pass UIState to each)
	CurrencyDisplay.create(UIState)
	RightMenuBar.create(UIState)
	SaveMenu.create(UIState)
	ManageMenu.create(UIState)
	PlotBoardClient.create(UIState)

	-- Wire up callbacks
	RightMenuBar.onSaveClick = function()
		if SaveMenu.toggle then
			SaveMenu.toggle()
		end
	end

	RightMenuBar.onManageClick = function()
		if ManageMenu.toggle then
			ManageMenu.toggle()
		end
	end

	print("[RightSideUI] Initialized!")
end

-- ============================================================================
-- EXPOSE COMPONENTS
-- ============================================================================
RightSideUI.RightMenuBar = RightMenuBar
RightSideUI.SaveMenu = SaveMenu
RightSideUI.ManageMenu = ManageMenu
RightSideUI.CurrencyDisplay = CurrencyDisplay

return RightSideUI
