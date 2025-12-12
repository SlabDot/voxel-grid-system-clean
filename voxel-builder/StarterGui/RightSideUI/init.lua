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

-- Import right-side components (organized by category)
local RightMenuBar = require(script.Parent.RightMenuBar)

-- Core components
local CurrencyDisplay = require(script.Parent.Core.CurrencyDisplay)

-- Player menus
local AssetsMenu = require(script.Parent.Player.AssetsMenu)
local ManageMenu = require(script.Parent.Player.ManageMenu)
local SaveMenu = require(script.Parent.Player.SaveMenu)

-- Shop menus
local SabotageMenu = require(script.Parent.Shop.SabotageMenu)
local SpinsMenu = require(script.Parent.Shop.SpinsMenu)
local StoreMenu = require(script.Parent.Shop.StoreMenu)

-- System menus
local LoyaltyMenu = require(script.Parent.System.LoyaltyMenu)
local PlotBoardClient = require(script.Parent.System.PlotBoardClient)
local SettingsMenu = require(script.Parent.System.SettingsMenu)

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
	LoyaltyMenu.create(UIState)
	StoreMenu.create(UIState)
	SpinsMenu.create(UIState)
	SettingsMenu.create(UIState)
	SabotageMenu.create(UIState)
	AssetsMenu.create(UIState)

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

	RightMenuBar.onLoyaltyClick = function()
		if LoyaltyMenu.toggle then
			LoyaltyMenu.toggle()
		end
	end

	RightMenuBar.onStoreClick = function()
		if StoreMenu.toggle then
			StoreMenu.toggle()
		end
	end

	RightMenuBar.onSpinsClick = function()
		if SpinsMenu.toggle then
			SpinsMenu.toggle()
		end
	end

	RightMenuBar.onSettingsClick = function()
		if SettingsMenu.toggle then
			SettingsMenu.toggle()
		end
	end

	RightMenuBar.onSabotageClick = function()
		if SabotageMenu.toggle then
			SabotageMenu.toggle()
		end
	end

	RightMenuBar.onAssetsClick = function()
		if AssetsMenu.toggle then
			AssetsMenu.toggle()
		end
	end

	-- Wire up CurrencyDisplay (+) buttons to open store
	CurrencyDisplay.onCoinsAddClick = function()
		if StoreMenu.open then
			StoreMenu.open()
		elseif StoreMenu.toggle then
			StoreMenu.toggle()
		end
	end

	CurrencyDisplay.onDiamondsAddClick = function()
		if StoreMenu.open then
			StoreMenu.open()
		elseif StoreMenu.toggle then
			StoreMenu.toggle()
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
RightSideUI.LoyaltyMenu = LoyaltyMenu
RightSideUI.StoreMenu = StoreMenu
RightSideUI.SpinsMenu = SpinsMenu
RightSideUI.SettingsMenu = SettingsMenu
RightSideUI.SabotageMenu = SabotageMenu
RightSideUI.AssetsMenu = AssetsMenu

return RightSideUI
