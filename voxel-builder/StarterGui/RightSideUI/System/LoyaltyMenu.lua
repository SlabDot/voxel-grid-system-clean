--[[
	LoyaltyMenu - Loyalty rewards with scene-based UI

	Loads pre-built LoyaltyMenu UI from DoneScreens folder and wires up logic.
	Updates existing reward area and action buttons with functionality.

	Framework Integration:
	- Uses SceneUI to load pre-built UI from DoneScreens
	- Uses Grid system for positioning (centered popup)
	- Uses UIFramework animations and sound effects
	- Uses Focus Mode for immersive overlay + zoom

	Scene UI Structure (in StarterGui/DoneScreens/LoyaltyMenu):
	- LoyaltyMenu [Frame]
	  - Header [Frame]
	    - Title [TextLabel]
	    - CloseButton [ImageButton]
	  - Content [Frame]
	    - RewardArea [Frame]
	      - ClaimBtn [TextButton]
	    - ActionsArea [Frame]
	      - LikeAction, GroupAction, etc. [Frame] - Action rows (wired at runtime)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")

local UIFramework = require(ReplicatedStorage.UIFramework.UIFramework)
local SceneUI = UIFramework.SceneUI
local MenuManager = UIFramework.MenuManager
local Toast = UIFramework.Toast
local Grid = UIFramework.Grid

local LoyaltyMenu = {}

-- UIState is passed during create()
local UIState = nil

-- Internal state
local state = {
	frame = nil,         -- Cloned LoyaltyMenu frame
	focusMode = nil,     -- Focus mode (background + zoom) from UIFramework
	rewardArea = nil,    -- Featured reward area
	actionsArea = nil,   -- Social actions area
}

-- Connections for cleanup
local connections = {}

-- ============================================================================
-- CONFIGURATION
-- ============================================================================
local CONFIG = {
	-- Scene UI name (in DoneScreens folder)
	SCENE_NAME = "LoyaltyMenu",

	-- Grid positioning (24 columns x 48 rows)
	GRID = {
		colSpan = 9,        -- Width in grid columns
		rowSpan = 26,       -- Height in grid rows
		topOffset = 10,     -- Offset from top in rows
	},
}

-- ============================================================================
-- ACTION HANDLERS
-- ============================================================================
local function handleLikeAction()
	-- Prompt player to like the game
	local success, err = pcall(function()
		-- Note: This requires the game to be published and uses SocialService
		-- For now, just show a toast
		Toast.info("Thank you for liking the game!", 2)
	end)
	if not success then
		warn("[LoyaltyMenu] Like action error:", err)
	end
end

local function handleGroupAction(groupId)
	if groupId and groupId > 0 then
		-- Open group page in browser
		local success, err = pcall(function()
			SocialService:PromptGroupJoin(game.Players.LocalPlayer, groupId)
		end)
		if not success then
			Toast.info("Join our group for rewards!", 2)
			warn("[LoyaltyMenu] Group action error:", err)
		end
	else
		Toast.info("Group rewards coming soon!", 2)
	end
end

local function handleClaimReward()
	Toast.info("Loyalty rewards coming soon!", 2)
end

-- ============================================================================
-- WIRE UI ELEMENTS
-- ============================================================================
local function wireUIElements()
	if not state.frame then return end

	-- Wire close button
	local closeButton = SceneUI.findByPath(state.frame, "Header.CloseButton")
	if closeButton then
		connections.closeClick = closeButton.MouseButton1Click:Connect(function()
			if UIFramework.SoundManager then
				UIFramework.SoundManager.playButtonClick()
			end
			LoyaltyMenu.close()
		end)

		connections.closeEnter = closeButton.MouseEnter:Connect(function()
			UIFramework.smoothTween(closeButton, { ImageTransparency = 0.3 }, 0.15):Play()
		end)
		connections.closeLeave = closeButton.MouseLeave:Connect(function()
			UIFramework.smoothTween(closeButton, { ImageTransparency = 0 }, 0.15):Play()
		end)
	end

	-- Get area references
	local content = state.frame:FindFirstChild("Content", true)
	if content then
		state.rewardArea = content:FindFirstChild("RewardArea")
		state.actionsArea = content:FindFirstChild("ActionsArea")
	end

	-- Wire claim button
	if state.rewardArea then
		local claimBtn = state.rewardArea:FindFirstChild("ClaimBtn")
		if claimBtn and claimBtn:IsA("GuiButton") then
			if not claimBtn:GetAttribute("Wired") then
				claimBtn:SetAttribute("Wired", true)

				-- Hover effects
				claimBtn.MouseEnter:Connect(function()
					UIFramework.smoothTween(claimBtn, { BackgroundColor3 = Color3.fromRGB(0, 220, 120) }, 0.15):Play()
				end)
				claimBtn.MouseLeave:Connect(function()
					UIFramework.smoothTween(claimBtn, { BackgroundColor3 = Color3.fromRGB(0, 200, 100) }, 0.15):Play()
				end)

				claimBtn.MouseButton1Click:Connect(function()
					handleClaimReward()
				end)
			end
		end
	end

	-- Wire all action buttons
	if state.actionsArea then
		for _, actionRow in ipairs(state.actionsArea:GetChildren()) do
			if actionRow:IsA("Frame") then
				local actionBtn = actionRow:FindFirstChild("ActionBtn")
				if actionBtn and actionBtn:IsA("GuiButton") then
					-- Get action type and groupId from attributes (set by builder plugin)
					local actionType = actionBtn:GetAttribute("ActionType")
					local groupId = actionBtn:GetAttribute("GroupId")

					if not actionBtn:GetAttribute("Wired") then
						actionBtn:SetAttribute("Wired", true)

						-- Hover effects
						actionBtn.MouseEnter:Connect(function()
							UIFramework.smoothTween(actionBtn, { BackgroundColor3 = Color3.fromRGB(0, 220, 120) }, 0.15):Play()
						end)
						actionBtn.MouseLeave:Connect(function()
							UIFramework.smoothTween(actionBtn, { BackgroundColor3 = Color3.fromRGB(0, 200, 100) }, 0.15):Play()
						end)

						-- Action logic
						actionBtn.MouseButton1Click:Connect(function()
							if actionType == "like" then
								handleLikeAction()
							elseif actionType == "group" then
								handleGroupAction(groupId)
							else
								Toast.info("Loyalty rewards coming soon!", 2)
							end
						end)
					end
				end
			end
		end
	end
end

-- ============================================================================
-- APPLY FRAMEWORK STYLING
-- ============================================================================
local function applyFrameworkStyling()
	if not state.frame then return end

	-- Position and size using grid system
	local position, size = Grid.gridTopCentered(CONFIG.GRID.colSpan, CONFIG.GRID.rowSpan, CONFIG.GRID.topOffset)
	state.frame.Position = position
	state.frame.Size = size
	state.frame.AnchorPoint = Vector2.new(0.5, 0)
end

-- ============================================================================
-- UPDATE LAYOUT (Responsive)
-- ============================================================================
local function updateLayout()
	if not state.frame then return end

	local position, size = Grid.gridTopCentered(CONFIG.GRID.colSpan, CONFIG.GRID.rowSpan, CONFIG.GRID.topOffset)
	state.frame.Position = position
	state.frame.Size = size
end

-- ============================================================================
-- CREATE
-- ============================================================================
function LoyaltyMenu.create(uiState)
	UIState = uiState
	local ui = UIState.ui

	-- Check if scene UI exists
	if not SceneUI.exists(CONFIG.SCENE_NAME) then
		warn("[LoyaltyMenu] Scene UI '" .. CONFIG.SCENE_NAME .. "' not found in DoneScreens folder")
		warn("[LoyaltyMenu] Please run the LoyaltyMenuBuilder plugin to generate the UI")
		return
	end

	-- Clone the scene UI
	state.frame = SceneUI.cloneAndHideOriginal(CONFIG.SCENE_NAME, ui.screenGui)
	if not state.frame then
		warn("[LoyaltyMenu] Failed to clone LoyaltyMenu")
		return
	end

	-- Create focus mode
	state.focusMode = UIFramework.createFocusMode(state.frame, ui.screenGui)

	-- Store reference
	ui.loyaltyMenu = state.frame
	UIFramework.registerComponent("LoyaltyMenu", state.frame)

	-- Apply framework styling
	applyFrameworkStyling()

	-- Wire up all UI elements
	wireUIElements()

	-- Prepare popup animations
	UIFramework.preparePopup(state.frame)

	-- Listen for viewport changes
	UIFramework.onViewportChanged("LoyaltyMenu", function()
		updateLayout()
	end)

	-- Register with MenuManager
	MenuManager.registerMenu({
		id = "loyaltyMenu",
		frame = state.frame,
		layer = MenuManager.Layer.FLOATING_POPUP,
		onOpen = function()
			UIState.state.loyaltyMenuOpen = true

			if UIFramework.SoundManager then
				UIFramework.SoundManager.playPopupOpen()
			end

			if state.focusMode then
				state.focusMode.show()
			end
		end,
		onClose = function()
			UIState.state.loyaltyMenuOpen = false

			if UIFramework.SoundManager then
				UIFramework.SoundManager.playPopupClose()
			end

			if state.focusMode then
				state.focusMode.hide()
			end
		end,
	})

	-- Use MenuManager API
	local api = MenuManager.createAPI("loyaltyMenu")
	LoyaltyMenu.open = api.open
	LoyaltyMenu.close = api.close
	LoyaltyMenu.toggle = api.toggle
	LoyaltyMenu.isOpen = api.isOpen

	print("[LoyaltyMenu] Initialized with scene UI and framework integration")
end

-- ============================================================================
-- CLEANUP
-- ============================================================================
function LoyaltyMenu.cleanup()
	for name, conn in pairs(connections) do
		if conn and typeof(conn) == "RBXScriptConnection" then
			conn:Disconnect()
		end
	end
	connections = {}

	UIFramework.offViewportChanged("LoyaltyMenu")

	if state.focusMode then
		state.focusMode.destroy()
		state.focusMode = nil
	end
end

return LoyaltyMenu
