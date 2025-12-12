--[[
	PlaytimeRewardsHUD - Playtime-based rewards button and menu

	Shows a compact button in the Roblox topbar row (next to Daily Rewards)
	that opens a grid of playtime rewards when clicked.

	Uses SceneUI pattern - clones pre-built UI from DoneScreens.
	TOPBAR: Uses separate ScreenGui with ScreenInsets.None to place button
	in the topbar area alongside Roblox's own icons.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local UIFramework = require(ReplicatedStorage.UIFramework.UIFramework)
local MenuManager = UIFramework.MenuManager
local Toast = UIFramework.Toast

-- Load rewards config
local RewardsConfig = require(ReplicatedStorage:WaitForChild("BuildingConfig"):WaitForChild("RewardsConfig"))

-- Remotes (set during create)
local Remotes = nil
local GetRewardData = nil
local ClaimPlaytimeReward = nil
local RewardDataChanged = nil

local PlaytimeRewardsHUD = {}

-- UIState passed during create()
local UIState = nil

-- Prevent duplicate creation
local _created = false

-- State
local state = {
	topbarGui = nil,
	hudButton = nil,
	menuFrame = nil,
	focusMode = nil,
	rewardSlots = {},
	playtime = 0,
	claimedRewards = {},
	timerConnection = nil,
}

-- ============================================================================
-- CONFIGURATION
-- ============================================================================
local CONFIG = {
	-- Topbar button position (next to Daily Rewards button)
	TOPBAR_OFFSET_X = 250, -- 200 + 44 + 6 (Daily pos + width + gap)
	TOPBAR_OFFSET_Y = 6,
	-- Button size (compact, matches Roblox topbar)
	TOPBAR_BTN_WIDTH = 52,
	TOPBAR_BTN_HEIGHT = 32,

	-- Colors
	TOPBAR_BG = Color3.fromRGB(25, 25, 25),
	TOPBAR_HOVER = Color3.fromRGB(45, 45, 45),
	SLOT_BG = Color3.fromRGB(45, 50, 60),
	SLOT_BG_UNLOCKED = Color3.fromRGB(50, 80, 100),
	SLOT_BG_CLAIMED = Color3.fromRGB(40, 45, 50),
	CLAIM_BTN = Color3.fromRGB(80, 180, 80),
}

-- ============================================================================
-- HELPERS
-- ============================================================================
local function formatTime(seconds)
	local hours = math.floor(seconds / 3600)
	local mins = math.floor((seconds % 3600) / 60)
	local secs = seconds % 60

	if hours > 0 then
		return string.format("%d:%02d:%02d", hours, mins, secs)
	else
		return string.format("%d:%02d", mins, secs)
	end
end

local function formatTimeShort(seconds)
	local hours = math.floor(seconds / 3600)
	local mins = math.floor((seconds % 3600) / 60)

	if hours > 0 then
		return string.format("%dh %dm", hours, mins)
	else
		return string.format("%dm", mins)
	end
end

-- ============================================================================
-- SCENE UI SETUP
-- ============================================================================
local function setupSceneUI(mainScreenGui)
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	-- Clean up any existing instances (prevent duplicates)
	local existingGui = playerGui:FindFirstChild("TopbarHUD_PlaytimeRewards")
	if existingGui then
		existingGui:Destroy()
	end
	local existingMenu = mainScreenGui:FindFirstChild("PlaytimeRewardsMenu")
	if existingMenu then
		existingMenu:Destroy()
	end

	local doneScreens = playerGui:FindFirstChild("DoneScreens")
	if not doneScreens then
		doneScreens = playerGui:WaitForChild("DoneScreens", 5)
	end

	if not doneScreens then
		warn("[PlaytimeRewardsHUD] DoneScreens folder not found - run PlaytimeRewardsHUDBuilder plugin first")
		return nil, nil
	end

	local hudTemplate = doneScreens:FindFirstChild("PlaytimeRewardsHUD")
	if not hudTemplate then
		warn("[PlaytimeRewardsHUD] PlaytimeRewardsHUD template not found - run PlaytimeRewardsHUDBuilder plugin first")
		return nil, nil
	end

	-- Clone components
	local hudButton = hudTemplate:FindFirstChild("PlaytimeRewardsButton")
	local menuFrame = hudTemplate:FindFirstChild("PlaytimeRewardsMenu")

	if not hudButton or not menuFrame then
		warn("[PlaytimeRewardsHUD] Template missing button or menu")
		return nil, nil
	end

	-- Create SEPARATE ScreenGui for topbar button (no safe area insets)
	local topbarGui = Instance.new("ScreenGui")
	topbarGui.Name = "TopbarHUD_PlaytimeRewards"
	topbarGui.ResetOnSpawn = false
	topbarGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	topbarGui.ScreenInsets = Enum.ScreenInsets.None -- KEY: No insets
	topbarGui.DisplayOrder = 10
	topbarGui.Parent = playerGui

	-- Clone button to topbar GUI (uses template size)
	local clonedButton = hudButton:Clone()
	clonedButton.Position = UDim2.new(0, CONFIG.TOPBAR_OFFSET_X, 0, CONFIG.TOPBAR_OFFSET_Y)
	clonedButton.Parent = topbarGui

	-- Clone menu to main screenGui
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
				PlaytimeRewardsHUD.close()
			end)
		end
	end

	-- Wire up reward slots
	local content = state.menuFrame:FindFirstChild("Content")
	if content then
		for i = 1, 12 do
			local slot = content:FindFirstChild("Reward" .. i)
			if slot then
				local claimBtn = slot:FindFirstChild("ClaimButton")
				local checkmark = slot:FindFirstChild("Checkmark")
				local previewArea = slot:FindFirstChild("PreviewArea")
				local timerLabel = slot:FindFirstChild("TimerLabel")
				local lockedOverlay = slot:FindFirstChild("LockedOverlay")
				local rewardName = slot:FindFirstChild("RewardName")

				-- Get reward data from config
				local rewardConfig = RewardsConfig.getPlaytimeReward(i)
				local requiredSeconds = rewardConfig and (rewardConfig.minutes * 60) or (i * 5 * 60)

				state.rewardSlots[i] = {
					frame = slot,
					claimBtn = claimBtn,
					checkmark = checkmark,
					previewArea = previewArea,
					timerLabel = timerLabel,
					lockedOverlay = lockedOverlay,
					rewardName = rewardName,
					requiredTime = requiredSeconds,
					rewardConfig = rewardConfig,
				}

				-- Claim button click
				if claimBtn then
					claimBtn.MouseButton1Click:Connect(function()
						PlaytimeRewardsHUD.claimReward(i)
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

-- ============================================================================
-- CLAIM REWARD
-- ============================================================================
function PlaytimeRewardsHUD.claimReward(index)
	local slot = state.rewardSlots[index]
	if not slot then return end

	if state.claimedRewards[tostring(index)] then
		Toast.info("Already claimed!")
		return
	end

	if state.playtime < slot.requiredTime then
		local remaining = slot.requiredTime - state.playtime
		Toast.info("Need " .. formatTimeShort(remaining) .. " more playtime!")
		return
	end

	if not ClaimPlaytimeReward then
		Toast.error("Server not ready")
		return
	end

	-- Call server to claim reward
	local success, message, rewards, rewardData = ClaimPlaytimeReward:InvokeServer(index)

	if success then
		-- Update local state
		state.claimedRewards[tostring(index)] = true
		if rewards and rewards.totalPlaytime then
			state.playtime = rewards.totalPlaytime
		end

		PlaytimeRewardsHUD.updateSlots()

		-- Show reward info
		local coinText = rewardData.coins > 0 and (rewardData.coins .. " coins") or ""
		local diamondText = rewardData.diamonds > 0 and (rewardData.diamonds .. " diamonds") or ""
		local rewardText = coinText
		if diamondText ~= "" then
			rewardText = rewardText ~= "" and (rewardText .. " + " .. diamondText) or diamondText
		end
		Toast.success("Claimed: " .. rewardText)
	else
		Toast.info(message or "Claim failed")
	end
end

-- ============================================================================
-- UPDATE SLOTS
-- ============================================================================
function PlaytimeRewardsHUD.updateSlots()
	local hasUnclaimedReward = false

	for i, slot in ipairs(state.rewardSlots) do
		if not slot.frame then continue end

		local isClaimed = state.claimedRewards[tostring(i)]
		local isUnlocked = state.playtime >= slot.requiredTime

		-- Show/hide elements
		if slot.checkmark then
			slot.checkmark.Visible = isClaimed
		end
		if slot.claimBtn then
			slot.claimBtn.Visible = not isClaimed and isUnlocked
		end
		if slot.lockedOverlay then
			slot.lockedOverlay.Visible = not isUnlocked and not isClaimed
		end

		-- Update colors
		if isClaimed then
			slot.frame.BackgroundColor3 = CONFIG.SLOT_BG_CLAIMED
		elseif isUnlocked then
			slot.frame.BackgroundColor3 = CONFIG.SLOT_BG_UNLOCKED
		else
			slot.frame.BackgroundColor3 = CONFIG.SLOT_BG
		end

		if isUnlocked and not isClaimed then
			hasUnclaimedReward = true
		end

		-- Update reward label from config
		if slot.rewardName and slot.rewardConfig then
			local text = slot.rewardConfig.coins .. " coins"
			if slot.rewardConfig.diamonds and slot.rewardConfig.diamonds > 0 then
				text = text .. "\n" .. slot.rewardConfig.diamonds .. " gems"
			end
			slot.rewardName.Text = text
		end
	end

	-- Update notification dot
	local notifDot = state.hudButton:FindFirstChild("NotifDot")
	if notifDot then
		notifDot.Visible = hasUnclaimedReward
	end
end

-- ============================================================================
-- UPDATE TIMER
-- ============================================================================
function PlaytimeRewardsHUD.updateTimer()
	-- Update HUD button timer
	local timerLabel = state.hudButton:FindFirstChild("TimerLabel")
	if timerLabel then
		local mins = math.floor(state.playtime / 60)
		local secs = math.floor(state.playtime % 60)
		timerLabel.Text = string.format("%d:%02d", mins, secs)
	end

	-- Update menu playtime display
	local header = state.menuFrame:FindFirstChild("Header")
	if header then
		local playtimeLabel = header:FindFirstChild("PlaytimeLabel")
		if playtimeLabel then
			playtimeLabel.Text = formatTime(math.floor(state.playtime))
		end
	end

	PlaytimeRewardsHUD.updateSlots()
end

-- ============================================================================
-- LOAD REWARD DATA FROM SERVER
-- ============================================================================
local function loadRewardData()
	if not GetRewardData then return end

	local rewards = GetRewardData:InvokeServer()
	if rewards then
		state.playtime = rewards.totalPlaytime or 0
		state.claimedRewards = rewards.claimedPlaytimeRewards or {}

		PlaytimeRewardsHUD.updateTimer()
		PlaytimeRewardsHUD.updateSlots()
	end
end

-- ============================================================================
-- CREATE
-- ============================================================================
function PlaytimeRewardsHUD.create(uiState)
	-- Prevent duplicate creation
	if _created then
		warn("[PlaytimeRewardsHUD] Already created, skipping")
		return state.hudButton
	end
	_created = true

	UIState = uiState
	local ui = UIState.ui

	-- Setup remotes
	Remotes = ReplicatedStorage:WaitForChild("Remotes", 5)
	if Remotes then
		GetRewardData = Remotes:FindFirstChild("GetRewardData")
		ClaimPlaytimeReward = Remotes:FindFirstChild("ClaimPlaytimeReward")
		RewardDataChanged = Remotes:FindFirstChild("RewardDataChanged")
	end

	-- Setup from SceneUI
	state.hudButton, state.menuFrame = setupSceneUI(ui.screenGui)

	if not state.hudButton or not state.menuFrame then
		warn("[PlaytimeRewardsHUD] Failed to setup SceneUI")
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
		PlaytimeRewardsHUD.toggle()
	end)

	-- Register with MenuManager
	MenuManager.registerMenu({
		id = "playtimeRewards",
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
	local api = MenuManager.createAPI("playtimeRewards")
	PlaytimeRewardsHUD.open = api.open
	PlaytimeRewardsHUD.close = api.close
	PlaytimeRewardsHUD.toggle = api.toggle
	PlaytimeRewardsHUD.isOpen = api.isOpen

	-- Listen for server updates
	if RewardDataChanged then
		RewardDataChanged.OnClientEvent:Connect(function(rewards)
			if rewards then
				state.playtime = rewards.totalPlaytime or state.playtime
				state.claimedRewards = rewards.claimedPlaytimeRewards or state.claimedRewards
				PlaytimeRewardsHUD.updateTimer()
				PlaytimeRewardsHUD.updateSlots()
			end
		end)
	end

	-- Initialize
	state.playtime = 0
	state.claimedRewards = {}

	-- Client-side timer for visual updates (server tracks actual time)
	state.timerConnection = RunService.Heartbeat:Connect(function(dt)
		state.playtime = state.playtime + dt
		if math.floor(state.playtime) ~= math.floor(state.playtime - dt) then
			PlaytimeRewardsHUD.updateTimer()
		end
	end)

	-- Load initial data from server
	task.spawn(loadRewardData)

	PlaytimeRewardsHUD.updateTimer()

	print("[PlaytimeRewardsHUD] Created (topbar mode)!")

	return state.hudButton
end

-- ============================================================================
-- CLEANUP
-- ============================================================================
function PlaytimeRewardsHUD.cleanup()
	if state.timerConnection then
		state.timerConnection:Disconnect()
		state.timerConnection = nil
	end
end

return PlaytimeRewardsHUD
