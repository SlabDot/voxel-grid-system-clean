--[[
	Toast - Global toast notification system

	Features:
	- Multiple toast types (info, success, warning, error, loading, cooldown, achievement, currency)
	- Toast queue (multiple toasts show in sequence)
	- Sound integration
	- Action button support

	Usage:
		local Toast = require(ReplicatedStorage.UIFramework.Managers.Toast)
		Toast.show("Hello world!", "success")
		Toast.show("Please wait...", "loading", 3)
		Toast.show("Error occurred", "error")
		Toast.success("Done!")
		Toast.currency("+5 coins")
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Toast = {}

-- Will be set by UIFramework to avoid circular deps
Toast._soundManager = nil

-- Toast types with icons and colors
local TOAST_TYPES = {
	info = { icon = "ℹ", color = Color3.fromRGB(100, 180, 255) },
	success = { icon = "✓", color = Color3.fromRGB(80, 200, 120) },
	warning = { icon = "⚠", color = Color3.fromRGB(251, 191, 36) },
	error = { icon = "✕", color = Color3.fromRGB(220, 80, 80) },
	loading = { icon = "⏳", color = Color3.fromRGB(100, 180, 255) },
	cooldown = { icon = "⏳", color = Color3.fromRGB(251, 191, 36) },
	achievement = { icon = "🏆", color = Color3.fromRGB(255, 215, 0) },
	currency = { icon = "💰", color = Color3.fromRGB(251, 191, 36) },
}

-- Configuration
local CONFIG = {
	WIDTH = 280,
	HEIGHT = 44,
	PADDING = 16,
	CORNER_RADIUS = 10,
	DEFAULT_DURATION = 2.5,
	ANIMATION_TIME = 0.25,
	POSITION_FROM_BOTTOM = 120,  -- Distance from bottom of screen
	QUEUE_DELAY = 0.3,  -- Delay between queued toasts
}

-- State
local toastFrame = nil
local toastIcon = nil
local toastText = nil
local toastAction = nil
local hideTask = nil
local isInitialized = false
local isShowingToast = false

-- Toast queue
local toastQueue = {}

--[[
	Creates the toast UI (called automatically on first show)
]]
local function createToastUI()
	local player = Players.LocalPlayer
	if not player then return false end

	local playerGui = player:WaitForChild("PlayerGui", 5)
	if not playerGui then return false end

	-- Create or find ScreenGui for toasts
	local screenGui = playerGui:FindFirstChild("ToastGui")
	if not screenGui then
		screenGui = Instance.new("ScreenGui")
		screenGui.Name = "ToastGui"
		screenGui.ResetOnSpawn = false
		screenGui.DisplayOrder = 100  -- Above most UI
		screenGui.IgnoreGuiInset = true
		screenGui.Parent = playerGui
	end

	-- Main toast frame
	toastFrame = Instance.new("Frame")
	toastFrame.Name = "Toast"
	toastFrame.Size = UDim2.new(0, CONFIG.WIDTH, 0, CONFIG.HEIGHT)
	toastFrame.Position = UDim2.new(0.5, 0, 1, -CONFIG.POSITION_FROM_BOTTOM)
	toastFrame.AnchorPoint = Vector2.new(0.5, 1)
	toastFrame.BackgroundColor3 = Color3.fromRGB(60, 60, 70)
	toastFrame.BackgroundTransparency = 0.05
	toastFrame.Visible = false
	toastFrame.Parent = screenGui

	-- Corner
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, CONFIG.CORNER_RADIUS)
	corner.Parent = toastFrame

	-- Stroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(80, 80, 90)
	stroke.Thickness = 1
	stroke.Transparency = 0.5
	stroke.Parent = toastFrame

	-- Icon
	toastIcon = Instance.new("TextLabel")
	toastIcon.Name = "Icon"
	toastIcon.Size = UDim2.new(0, 32, 0, 32)
	toastIcon.Position = UDim2.new(0, 8, 0.5, 0)
	toastIcon.AnchorPoint = Vector2.new(0, 0.5)
	toastIcon.BackgroundTransparency = 1
	toastIcon.Text = "ℹ"
	toastIcon.TextSize = 20
	toastIcon.Font = Enum.Font.Gotham
	toastIcon.TextColor3 = Color3.fromRGB(255, 255, 255)
	toastIcon.Parent = toastFrame

	-- Text
	toastText = Instance.new("TextLabel")
	toastText.Name = "Text"
	toastText.Size = UDim2.new(1, -52, 1, 0)
	toastText.Position = UDim2.new(0, 44, 0, 0)
	toastText.BackgroundTransparency = 1
	toastText.Text = ""
	toastText.TextSize = 14
	toastText.Font = Enum.Font.GothamMedium
	toastText.TextColor3 = Color3.fromRGB(255, 255, 255)
	toastText.TextXAlignment = Enum.TextXAlignment.Left
	toastText.TextTruncate = Enum.TextTruncate.AtEnd
	toastText.Parent = toastFrame

	-- Action button (optional, hidden by default)
	toastAction = Instance.new("TextButton")
	toastAction.Name = "Action"
	toastAction.Size = UDim2.new(0, 60, 0, 28)
	toastAction.Position = UDim2.new(1, -8, 0.5, 0)
	toastAction.AnchorPoint = Vector2.new(1, 0.5)
	toastAction.BackgroundColor3 = Color3.fromRGB(80, 80, 90)
	toastAction.BackgroundTransparency = 0.5
	toastAction.Text = "Undo"
	toastAction.TextSize = 12
	toastAction.Font = Enum.Font.GothamBold
	toastAction.TextColor3 = Color3.fromRGB(255, 255, 255)
	toastAction.AutoButtonColor = false
	toastAction.Visible = false
	toastAction.Parent = toastFrame

	local actionCorner = Instance.new("UICorner")
	actionCorner.CornerRadius = UDim.new(0, 6)
	actionCorner.Parent = toastAction

	isInitialized = true
	return true
end

-- Process the toast queue
local function processQueue()
	if isShowingToast or #toastQueue == 0 then
		return
	end

	local config = table.remove(toastQueue, 1)
	Toast._showInternal(config)
end

-- Internal show function (handles the actual display)
function Toast._showInternal(config)
	-- Initialize if needed
	if not isInitialized then
		if not createToastUI() then
			warn("[Toast] Failed to initialize toast UI")
			return
		end
	end

	if not toastFrame then return end

	isShowingToast = true

	local typeInfo = TOAST_TYPES[config.type] or TOAST_TYPES.info
	local duration = config.duration or CONFIG.DEFAULT_DURATION

	-- Cancel any pending hide
	if hideTask then
		task.cancel(hideTask)
		hideTask = nil
	end

	-- Play sound
	if Toast._soundManager then
		Toast._soundManager.playToast(config.type)
	end

	-- Update content
	toastText.Text = config.message
	toastIcon.Text = typeInfo.icon

	-- Update stroke color to match type
	local stroke = toastFrame:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = typeInfo.color
		stroke.Transparency = 0.3
	end

	-- Handle action button
	if config.action then
		toastAction.Text = config.action.text or "Action"
		toastAction.Visible = true
		toastText.Size = UDim2.new(1, -120, 1, 0)  -- Make room for button

		-- Clear previous connections and add new one
		for _, conn in ipairs(toastAction:GetConnections()) do
			conn:Disconnect()
		end

		toastAction.MouseButton1Click:Connect(function()
			if config.action.callback then
				config.action.callback()
			end
			Toast.hide()
		end)
	else
		toastAction.Visible = false
		toastText.Size = UDim2.new(1, -52, 1, 0)
	end

	-- Show with slide-up animation
	toastFrame.Visible = true
	toastFrame.Position = UDim2.new(0.5, 0, 1, -CONFIG.POSITION_FROM_BOTTOM + 20)
	toastFrame.BackgroundTransparency = 1

	local showTween = TweenService:Create(toastFrame, TweenInfo.new(CONFIG.ANIMATION_TIME, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.5, 0, 1, -CONFIG.POSITION_FROM_BOTTOM),
		BackgroundTransparency = 0.05
	})
	showTween:Play()

	-- Schedule hide (unless persistent)
	if not config.persistent then
		hideTask = task.delay(duration, function()
			Toast.hide()
			hideTask = nil
		end)
	end
end

--[[
	Shows a toast notification
	@param message - Text to display (or config table)
	@param toastType - "info", "success", "warning", "error", "loading", "cooldown", "achievement", "currency"
	@param duration - How long to show (seconds), default 2.5
]]
function Toast.show(message, toastType, duration)
	local config

	-- Support both (message, type, duration) and (config table) formats
	if type(message) == "table" then
		config = message
	else
		config = {
			message = message,
			type = toastType or "info",
			duration = duration,
		}
	end

	-- Add to queue
	table.insert(toastQueue, config)

	-- Process queue
	processQueue()
end

--[[
	Hides the toast with animation
]]
function Toast.hide()
	if not toastFrame or not toastFrame.Visible then
		isShowingToast = false
		-- Process next in queue
		task.delay(CONFIG.QUEUE_DELAY, processQueue)
		return
	end

	local hideTween = TweenService:Create(toastFrame, TweenInfo.new(CONFIG.ANIMATION_TIME, Enum.EasingStyle.Quart, Enum.EasingDirection.In), {
		Position = UDim2.new(0.5, 0, 1, -CONFIG.POSITION_FROM_BOTTOM + 20),
		BackgroundTransparency = 1
	})

	hideTween:Play()
	hideTween.Completed:Connect(function()
		if toastFrame then
			toastFrame.Visible = false
		end
		isShowingToast = false
		-- Process next in queue
		task.delay(CONFIG.QUEUE_DELAY, processQueue)
	end)
end

--[[
	Immediately hides without animation
]]
function Toast.hideImmediate()
	if hideTask then
		task.cancel(hideTask)
		hideTask = nil
	end

	if toastFrame then
		toastFrame.Visible = false
	end

	isShowingToast = false

	-- Process next in queue
	task.delay(CONFIG.QUEUE_DELAY, processQueue)
end

--[[
	Clear all queued toasts
]]
function Toast.clearQueue()
	toastQueue = {}
end

-- ============================================================================
-- CONVENIENCE METHODS
-- ============================================================================

function Toast.info(message, duration)
	Toast.show(message, "info", duration)
end

function Toast.success(message, duration)
	Toast.show(message, "success", duration)
end

function Toast.warning(message, duration)
	Toast.show(message, "warning", duration)
end

function Toast.error(message, duration)
	Toast.show(message, "error", duration)
end

function Toast.loading(message, duration)
	Toast.show(message, "loading", duration)
end

function Toast.achievement(message, duration)
	Toast.show(message, "achievement", duration or 4)  -- Longer default for achievements
end

function Toast.currency(message, duration)
	Toast.show(message, "currency", duration or 2)  -- Shorter for currency feedback
end

-- ============================================================================
-- ADVANCED USAGE
-- ============================================================================

-- Show toast with action button
-- @param message: Text to display
-- @param toastType: Toast type
-- @param actionText: Button text
-- @param actionCallback: Function to call when button clicked
-- @param duration: Optional duration
function Toast.showWithAction(message, toastType, actionText, actionCallback, duration)
	Toast.show({
		message = message,
		type = toastType or "info",
		duration = duration,
		action = {
			text = actionText,
			callback = actionCallback,
		},
	})
end

-- Show persistent toast (doesn't auto-hide)
-- @param message: Text to display
-- @param toastType: Toast type
function Toast.showPersistent(message, toastType)
	Toast.show({
		message = message,
		type = toastType or "loading",
		persistent = true,
	})
end

return Toast
