--[[
	DailyRewardsHUD - Daily login bonus button and menu

	Shows a compact button in the Roblox topbar row (next to menu/chat icons)
	that opens a 7-day daily rewards popup when clicked.

	Uses SceneUI pattern - clones pre-built UI from DoneScreens.
	TOPBAR: Uses separate ScreenGui with ScreenInsets.None to place button
	in the topbar area alongside Roblox's own icons.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local UIFramework = require(ReplicatedStorage.UIFramework.UIFramework)
local MenuManager = UIFramework.MenuManager
local Toast = UIFramework.Toast

-- Load rewards config
local RewardsConfig = require(ReplicatedStorage:WaitForChild("BuildingConfig"):WaitForChild("RewardsConfig"))

-- Remotes (set during create)
local Remotes = nil
local GetRewardData = nil
local ClaimDailyReward = nil
local RewardDataChanged = nil

local DailyRewardsHUD = {}

-- UIState passed during create()
local UIState = nil

-- Prevent duplicate creation
local _created = false

-- State
local state = {
	topbarGui = nil,   -- Separate ScreenGui for topbar button
	hudButton = nil,
	menuFrame = nil,
	focusMode = nil,
	daySlots = {},
	currentDay = 1,       -- Current streak day (1-7)
	canClaimToday = true, -- Whether today's reward is available
}

-- ============================================================================
-- CONFIGURATION
-- ============================================================================
local CONFIG = {
	-- Topbar button position (in topbar row, right of Roblox icons)
	TOPBAR_OFFSET_X = 200,
	TOPBAR_OFFSET_Y = 6,
	-- Button size (compact, matches Roblox topbar)
	TOPBAR_BTN_WIDTH = 44,
	TOPBAR_BTN_HEIGHT = 32,

	-- Colors for runtime effects
	TOPBAR_BG = Color3.fromRGB(25, 25, 25),
	TOPBAR_HOVER = Color3.fromRGB(45, 45, 45),
	HEADER_COLOR1 = Color3.fromRGB(140, 80, 200),
	DAY_BG = Color3.fromRGB(45, 95, 160),
	DAY_BG_CLAIMED = Color3.fromRGB(60, 60, 70),
	DAY7_BG = Color3.fromRGB(220, 160, 40),
	CLAIM_BTN = Color3.fromRGB(80, 180, 80),
	CURRENT_DAY_GLOW = Color3.fromRGB(255, 220, 100),
}

-- ============================================================================
-- SCENE UI SETUP
-- ============================================================================
local function setupSceneUI(mainScreenGui)
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	-- Clean up any existing instances (prevent duplicates)
	local existingGui = playerGui:FindFirstChild("TopbarHUD_DailyRewards")
	if existingGui then
		existingGui:Destroy()
	end
	local existingMenu = mainScreenGui:FindFirstChild("DailyRewardsMenu")
	if existingMenu then
		existingMenu:Destroy()
	end

	local doneScreens = playerGui:FindFirstChild("DoneScreens")
	if not doneScreens then
		doneScreens = playerGui:WaitForChild("DoneScreens", 5)
	end

	if not doneScreens then
		warn("[DailyRewardsHUD] DoneScreens folder not found - run DailyRewardsHUDBuilder plugin first")
		return nil, nil
	end

	local hudTemplate = doneScreens:FindFirstChild("DailyRewardsHUD")
	if not hudTemplate then
		warn("[DailyRewardsHUD] DailyRewardsHUD template not found - run DailyRewardsHUDBuilder plugin first")
		return nil, nil
	end

	-- Clone components
	local hudButton = hudTemplate:FindFirstChild("DailyRewardsButton")
	local menuFrame = hudTemplate:FindFirstChild("DailyRewardsMenu")

	if not hudButton or not menuFrame then
		warn("[DailyRewardsHUD] Template missing button or menu")
		return nil, nil
	end

	-- Create SEPARATE ScreenGui for topbar button (no safe area insets)
	local topbarGui = Instance.new("ScreenGui")
	topbarGui.Name = "TopbarHUD_DailyRewards"
	topbarGui.ResetOnSpawn = false
	topbarGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	topbarGui.ScreenInsets = Enum.ScreenInsets.None -- KEY: No insets, allows topbar placement
	topbarGui.DisplayOrder = 10 -- Above main UI
	topbarGui.Parent = playerGui

	-- Clone button to topbar GUI (uses template size)
	local clonedButton = hudButton:Clone()
	clonedButton.Position = UDim2.new(0, CONFIG.TOPBAR_OFFSET_X, 0, CONFIG.TOPBAR_OFFSET_Y)
	clonedButton.Parent = topbarGui

	-- Clone menu to main screenGui (respects safe area for popups)
	local clonedMenu = menuFrame:Clone()
	clonedMenu.Parent = mainScreenGui

	state.topbarGui = topbarGui

	return clonedButton, clonedMenu
end

-- ============================================================================
-- WIRE UP INTERACTIONS
-- ============================================================================
local function wireUpInteractions()
	-- HUD button hover effect
	state.hudButton.MouseEnter:Connect(function()
		UIFramework.smoothTween(state.hudButton, { BackgroundColor3 = CONFIG.TOPBAR_HOVER }, 0.15):Play()
	end)
	state.hudButton.MouseLeave:Connect(function()
		UIFramework.smoothTween(state.hudButton, { BackgroundColor3 = CONFIG.TOPBAR_BG }, 0.15):Play()
	end)

	-- Close button
	local header = state.menuFrame:FindFirstChild("Header")
	if header then
		local closeBtn = header:FindFirstChild("CloseButton")
		if closeBtn then
			closeBtn.MouseButton1Click:Connect(function()
				DailyRewardsHUD.close()
			end)
		end
	end

	-- Wire up day slots
	local content = state.menuFrame:FindFirstChild("Content")
	if content then
		local daysContainer = content:FindFirstChild("DaysContainer")
		if daysContainer then
			for i = 1, 7 do
				local slot = daysContainer:FindFirstChild("Day" .. i)
				if slot then
					local claimBtn = slot:FindFirstChild("ClaimButton")
					local checkmark = slot:FindFirstChild("Checkmark")
					local previewArea = slot:FindFirstChild("PreviewArea")
					local selectionGlow = slot:FindFirstChild("SelectionGlow")

					state.daySlots[i] = {
						frame = slot,
						claimBtn = claimBtn,
						checkmark = checkmark,
						previewArea = previewArea,
						selectionGlow = selectionGlow,
					}

					-- Claim button click
					if claimBtn then
						claimBtn.MouseButton1Click:Connect(function()
							DailyRewardsHUD.claimDay(i)
						end)

						-- Hover effect
						claimBtn.MouseEnter:Connect(function()
							UIFramework.smoothTween(claimBtn, { BackgroundColor3 = Color3.fromRGB(100, 200, 100) }, 0.1):Play()
						end)
						claimBtn.MouseLeave:Connect(function()
							UIFramework.smoothTween(claimBtn, { BackgroundColor3 = CONFIG.CLAIM_BTN }, 0.1):Play()
						end)
					end
				end
			end
		end
	end
end

-- ============================================================================
-- CLAIM DAY
-- ============================================================================
function DailyRewardsHUD.claimDay(dayNum)
	if not state.canClaimToday then
		Toast.info("Already claimed today!")
		return
	end

	if dayNum ~= state.currentDay then
		Toast.info("Claim Day " .. state.currentDay .. " first!")
		return
	end

	if not ClaimDailyReward then
		Toast.error("Server not ready")
		return
	end

	-- Call server to claim reward
	local success, message, rewards, rewardData = ClaimDailyReward:InvokeServer()

	if success then
		-- Update local state from server response
		state.currentDay = rewards.dailyStreak or 1
		state.canClaimToday = false

		DailyRewardsHUD.updateSlots()

		-- Show reward info
		local coinText = rewardData.coins > 0 and (rewardData.coins .. " coins") or ""
		local diamondText = rewardData.diamonds > 0 and (rewardData.diamonds .. " diamonds") or ""
		local rewardText = coinText
		if diamondText ~= "" then
			rewardText = rewardText ~= "" and (rewardText .. " + " .. diamondText) or diamondText
		end
		Toast.success("Day " .. state.currentDay .. ": " .. rewardText)

		-- Update notification dot
		local notifDot = state.hudButton:FindFirstChild("NotifDot")
		if notifDot then
			notifDot.Visible = false
		end

		-- Update day badge on button
		local dayBadge = state.hudButton:FindFirstChild("DayBadge")
		if dayBadge then
			local dayText = dayBadge:FindFirstChild("DayText")
			if dayText then
				dayText.Text = tostring(state.currentDay)
			end
		end
	else
		Toast.info(message or "Claim failed")
	end
end

-- ============================================================================
-- UPDATE SLOTS
-- ============================================================================
function DailyRewardsHUD.updateSlots()
	for i, slot in ipairs(state.daySlots) do
		if not slot.frame then continue end

		-- Days before currentDay are claimed, currentDay may or may not be claimable
		local isClaimed = (i < state.currentDay) or (i == state.currentDay and not state.canClaimToday)
		local isCurrentDay = (i == state.currentDay)
		local canClaim = isCurrentDay and state.canClaimToday

		-- Show/hide checkmark and claim button
		if slot.checkmark then
			slot.checkmark.Visible = isClaimed
		end
		if slot.claimBtn then
			slot.claimBtn.Visible = canClaim
		end

		-- Update colors
		if isClaimed then
			slot.frame.BackgroundColor3 = CONFIG.DAY_BG_CLAIMED
		elseif i == 7 then
			slot.frame.BackgroundColor3 = CONFIG.DAY7_BG
		else
			slot.frame.BackgroundColor3 = CONFIG.DAY_BG
		end

		-- Highlight current day with glow
		if slot.selectionGlow then
			slot.selectionGlow.Transparency = canClaim and 0 or 1
		end

		-- Highlight current day claim button
		if slot.claimBtn then
			if canClaim then
				slot.claimBtn.BackgroundColor3 = Color3.fromRGB(255, 200, 50)
			else
				slot.claimBtn.BackgroundColor3 = CONFIG.CLAIM_BTN
			end
		end

		-- Update reward labels from config
		local rewardLabel = slot.frame:FindFirstChild("RewardLabel")
		if rewardLabel then
			local rewardData = RewardsConfig.getDailyReward(i)
			if rewardData then
				local text = rewardData.coins .. " coins"
				if rewardData.diamonds and rewardData.diamonds > 0 then
					text = text .. "\n" .. rewardData.diamonds .. " gems"
				end
				rewardLabel.Text = text
			end
		end
	end
end

-- ============================================================================
-- LOAD REWARD DATA FROM SERVER
-- ============================================================================
local function loadRewardData()
	if not GetRewardData then return end

	local rewards = GetRewardData:InvokeServer()
	if rewards then
		-- Determine current streak and if today is claimed
		local lastClaim = rewards.lastDailyClaim or 0
		local now = os.time()

		-- Check if claimed today (same UTC day)
		local function isSameUTCDay(t1, t2)
			local d1 = os.date("!*t", t1)
			local d2 = os.date("!*t", t2)
			return d1.year == d2.year and d1.yday == d2.yday
		end

		-- Next claimable day after current streak
		state.currentDay = math.min((rewards.dailyStreak or 0) + 1, 7)
		state.canClaimToday = lastClaim == 0 or not isSameUTCDay(lastClaim, now)

		-- If already claimed today, show current streak instead of next
		if not state.canClaimToday and rewards.dailyStreak > 0 then
			state.currentDay = rewards.dailyStreak
		end

		-- Update notification dot
		local notifDot = state.hudButton and state.hudButton:FindFirstChild("NotifDot")
		if notifDot then
			notifDot.Visible = state.canClaimToday
		end

		-- Update day badge
		local dayBadge = state.hudButton and state.hudButton:FindFirstChild("DayBadge")
		if dayBadge then
			local dayText = dayBadge:FindFirstChild("DayText")
			if dayText then
				dayText.Text = tostring(state.currentDay)
			end
		end

		DailyRewardsHUD.updateSlots()
	end
end

-- ============================================================================
-- CREATE
-- ============================================================================
function DailyRewardsHUD.create(uiState)
	-- Prevent duplicate creation
	if _created then
		warn("[DailyRewardsHUD] Already created, skipping")
		return state.hudButton
	end
	_created = true

	UIState = uiState
	local ui = UIState.ui

	-- Setup remotes
	Remotes = ReplicatedStorage:WaitForChild("Remotes", 5)
	if Remotes then
		GetRewardData = Remotes:FindFirstChild("GetRewardData")
		ClaimDailyReward = Remotes:FindFirstChild("ClaimDailyReward")
		RewardDataChanged = Remotes:FindFirstChild("RewardDataChanged")
	end

	-- Setup from SceneUI (clone from DoneScreens)
	state.hudButton, state.menuFrame = setupSceneUI(ui.screenGui)

	if not state.hudButton or not state.menuFrame then
		warn("[DailyRewardsHUD] Failed to setup SceneUI")
		return nil
	end

	-- Create focus mode
	state.focusMode = UIFramework.createFocusMode(state.menuFrame, ui.screenGui)

	-- Prepare popup animations
	UIFramework.preparePopup(state.menuFrame)

	-- Wire up interactions
	wireUpInteractions()

	-- HUD button click opens menu
	state.hudButton.MouseButton1Click:Connect(function()
		DailyRewardsHUD.toggle()
	end)

	-- Register with MenuManager
	MenuManager.registerMenu({
		id = "dailyRewards",
		frame = state.menuFrame,
		layer = MenuManager.Layer.MODAL_POPUP,
		onOpen = function()
			if state.focusMode then
				state.focusMode.show()
			end
			loadRewardData() -- Refresh data when opening
		end,
		onClose = function()
			if state.focusMode then
				state.focusMode.hide()
			end
		end,
	})

	-- Create API
	local api = MenuManager.createAPI("dailyRewards")
	DailyRewardsHUD.open = api.open
	DailyRewardsHUD.close = api.close
	DailyRewardsHUD.toggle = api.toggle
	DailyRewardsHUD.isOpen = api.isOpen

	-- Listen for server updates
	if RewardDataChanged then
		RewardDataChanged.OnClientEvent:Connect(function(rewards)
			if rewards then
				state.currentDay = math.min((rewards.dailyStreak or 0) + 1, 7)
				state.canClaimToday = false -- Just claimed
				if rewards.dailyStreak > 0 then
					state.currentDay = rewards.dailyStreak
				end
				DailyRewardsHUD.updateSlots()
			end
		end)
	end

	-- Initialize from server
	state.currentDay = 1
	state.canClaimToday = true
	task.spawn(loadRewardData)

	print("[DailyRewardsHUD] Created (topbar mode)!")

	return state.hudButton
end

return DailyRewardsHUD
