--[[
	Animations - Reusable UI animation helpers

	Contains all shared animation functions:
	- Smooth tweening
	- Bubble select/deselect (button selection)
	- Popup open/close (menu animations)
	- Ripple effect (click feedback)
]]

local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent.Theme)

local Animations = {}

-- ============================================================================
-- SMOOTH TWEEN
-- ============================================================================
-- Create a smooth tween with Quint easing
-- @param obj: The object to tween
-- @param props: Table of properties to tween
-- @param duration: Duration in seconds (default 0.15)
-- @return Tween: The created tween (call :Play() to start)
function Animations.smoothTween(obj, props, duration)
	return TweenService:Create(
		obj,
		TweenInfo.new(duration or Theme.Animation.Normal, Theme.Animation.EasingStyle, Theme.Animation.EasingDirection),
		props
	)
end

-- ============================================================================
-- BUBBLE/SELECT ANIMATIONS
-- ============================================================================

-- Animation constants
Animations.BUBBLE_NORMAL_SCALE = 1
Animations.BUBBLE_SELECTED_SCALE = 1.12
Animations.BUBBLE_SELECT_DURATION = 0.12
Animations.BUBBLE_DESELECT_DURATION = 0.1

-- Play bubble select animation: scale up with bounce + white ring outline
-- @param btn: The button to animate
-- @param stroke: The UIStroke to animate
-- @param uiScale: The UIScale object for scaling
-- @param callback: Function to call when animation completes
function Animations.playBubbleSelect(btn, stroke, uiScale, callback)
	local Colors = Theme.Colors

	-- Fast bounce animation
	local bounceInfo = TweenInfo.new(
		Animations.BUBBLE_SELECT_DURATION,
		Enum.EasingStyle.Back,
		Enum.EasingDirection.Out
	)

	-- Scale up with bounce
	local scaleTween = TweenService:Create(uiScale, bounceInfo, {
		Scale = Animations.BUBBLE_SELECTED_SCALE
	})

	-- Background lighter
	local bgTween = TweenService:Create(btn, bounceInfo, {
		BackgroundColor3 = Colors.SlotSelected
	})

	-- Animated white ring
	local strokeInfo = TweenInfo.new(0.1, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	local strokeColorTween = TweenService:Create(stroke, strokeInfo, {
		Color = Color3.new(1, 1, 1),
		Thickness = 3
	})

	-- Play animations
	scaleTween:Play()
	bgTween:Play()
	strokeColorTween:Play()

	-- Callback when done
	if callback then
		scaleTween.Completed:Once(function()
			callback()
		end)
	end
end

-- Play bubble deselect animation: shrink back + remove white ring
-- @param btn: The button to animate
-- @param stroke: The UIStroke to animate
-- @param uiScale: The UIScale object for scaling
-- @param originalStrokeColor: Original stroke color to restore
-- @param callback: Function to call when animation completes
function Animations.playBubbleDeselect(btn, stroke, uiScale, originalStrokeColor, callback)
	local Colors = Theme.Colors

	-- Fast shrink
	local shrinkInfo = TweenInfo.new(
		Animations.BUBBLE_DESELECT_DURATION,
		Enum.EasingStyle.Quint,
		Enum.EasingDirection.Out
	)

	local scaleTween = TweenService:Create(uiScale, shrinkInfo, {
		Scale = Animations.BUBBLE_NORMAL_SCALE
	})

	local bgTween = TweenService:Create(btn, shrinkInfo, {
		BackgroundColor3 = Colors.Panel
	})

	-- Animated stroke back to normal
	local strokeTween = TweenService:Create(stroke, shrinkInfo, {
		Color = originalStrokeColor or Colors.SlotBorder,
		Thickness = 2
	})

	-- Play animations
	scaleTween:Play()
	bgTween:Play()
	strokeTween:Play()

	if callback then
		scaleTween.Completed:Once(function()
			callback()
		end)
	end
end

-- ============================================================================
-- POPUP ANIMATIONS
-- ============================================================================

-- Popup animation constants
Animations.POPUP_OPEN_DURATION = 0.25
Animations.POPUP_CLOSE_DURATION = 0.18
Animations.POPUP_START_SCALE = 0.85
Animations.POPUP_END_SCALE = 1

-- Storage for original transparencies (keyed by frame)
local popupTransparencyCache = {}

-- Prepare a frame for popup animations (adds UIScale and caches transparencies)
-- Call this once when creating the UI element
-- @param frame: The frame to prepare
-- @return uiScale: The UIScale object for animation
function Animations.preparePopup(frame)
	-- Check if UIScale already exists
	local uiScale = frame:FindFirstChild("PopupScale")
	if not uiScale then
		uiScale = Instance.new("UIScale")
		uiScale.Name = "PopupScale"
		uiScale.Scale = 1
		uiScale.Parent = frame
	end

	-- Cache original transparencies for all children
	local cache = {
		frameBg = frame.BackgroundTransparency,
		children = {},
		strokes = {},
		scrollFrames = {}
	}

	for _, child in ipairs(frame:GetDescendants()) do
		local data = {}
		local hasData = false

		if child:IsA("GuiObject") and not child:IsA("UIListLayout") and not child:IsA("UIGridLayout") and not child:IsA("UIScale") and not child:IsA("UICorner") and not child:IsA("UIStroke") and not child:IsA("UIPadding") then
			data.bg = child.BackgroundTransparency
			hasData = true
		end
		if child:IsA("TextLabel") or child:IsA("TextButton") or child:IsA("TextBox") then
			data.text = child.TextTransparency
			hasData = true
		end
		if child:IsA("ImageLabel") or child:IsA("ImageButton") or child:IsA("ViewportFrame") then
			data.image = child.ImageTransparency
			hasData = true
		end
		if child:IsA("ScrollingFrame") then
			cache.scrollFrames[child] = {
				transparency = child.ScrollBarImageTransparency,
				thickness = child.ScrollBarThickness
			}
		end
		if child:IsA("UIStroke") then
			cache.strokes[child] = child.Transparency
		end

		if hasData then
			cache.children[child] = data
		end
	end

	popupTransparencyCache[frame] = cache

	return uiScale
end

-- Play popup open animation: scale up with bounce + fade in
-- @param frame: The frame to animate
-- @param callback: Optional function to call when animation completes
function Animations.playPopupOpen(frame, callback)
	local uiScale = frame:FindFirstChild("PopupScale")
	if not uiScale then
		uiScale = Animations.preparePopup(frame)
	end

	local cache = popupTransparencyCache[frame]
	if not cache then
		Animations.preparePopup(frame)
		cache = popupTransparencyCache[frame]
	end

	-- Set initial state (hidden)
	frame.Visible = true
	uiScale.Scale = Animations.POPUP_START_SCALE
	frame.BackgroundTransparency = 1

	-- Hide all children initially
	for child, data in pairs(cache.children) do
		if child and child.Parent then
			if data.bg then child.BackgroundTransparency = 1 end
			if data.text then child.TextTransparency = 1 end
			if data.image then child.ImageTransparency = 1 end
		end
	end

	-- Hide all strokes initially
	for stroke, _ in pairs(cache.strokes) do
		if stroke and stroke.Parent then
			stroke.Transparency = 1
		end
	end

	-- Hide scroll bars initially
	for scrollFrame, _ in pairs(cache.scrollFrames) do
		if scrollFrame and scrollFrame.Parent then
			scrollFrame.ScrollBarThickness = 0
		end
	end

	-- Bounce scale animation
	local bounceInfo = TweenInfo.new(
		Animations.POPUP_OPEN_DURATION,
		Enum.EasingStyle.Back,
		Enum.EasingDirection.Out
	)

	local scaleTween = TweenService:Create(uiScale, bounceInfo, {
		Scale = Animations.POPUP_END_SCALE
	})

	-- Fade in background
	local fadeInfo = TweenInfo.new(Animations.POPUP_OPEN_DURATION * 0.6, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	local bgTween = TweenService:Create(frame, fadeInfo, {
		BackgroundTransparency = cache.frameBg
	})

	-- Start main animations
	scaleTween:Play()
	bgTween:Play()

	-- Fade in children with slight delay
	task.delay(0.03, function()
		local childFadeInfo = TweenInfo.new(Animations.POPUP_OPEN_DURATION * 0.7, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
		for child, data in pairs(cache.children) do
			if child and child.Parent then
				if data.bg then
					TweenService:Create(child, childFadeInfo, {BackgroundTransparency = data.bg}):Play()
				end
				if data.text then
					TweenService:Create(child, childFadeInfo, {TextTransparency = data.text}):Play()
				end
				if data.image then
					TweenService:Create(child, childFadeInfo, {ImageTransparency = data.image}):Play()
				end
			end
		end
		-- Fade in strokes
		for stroke, originalTransparency in pairs(cache.strokes) do
			if stroke and stroke.Parent then
				TweenService:Create(stroke, childFadeInfo, {Transparency = originalTransparency}):Play()
			end
		end
		-- Restore scroll bars
		for scrollFrame, data in pairs(cache.scrollFrames) do
			if scrollFrame and scrollFrame.Parent then
				scrollFrame.ScrollBarThickness = data.thickness
				scrollFrame.ScrollBarImageTransparency = data.transparency
			end
		end
	end)

	-- Callback when done
	if callback then
		scaleTween.Completed:Once(function()
			callback()
		end)
	end

	return scaleTween
end

-- Play popup close animation: scale down + fade out
-- @param frame: The frame to animate
-- @param callback: Optional function to call when animation completes
function Animations.playPopupClose(frame, callback)
	local uiScale = frame:FindFirstChild("PopupScale")
	if not uiScale then
		if callback then callback() end
		frame.Visible = false
		return nil
	end

	local cache = popupTransparencyCache[frame]

	-- Shrink + fade out
	local closeInfo = TweenInfo.new(
		Animations.POPUP_CLOSE_DURATION,
		Enum.EasingStyle.Back,
		Enum.EasingDirection.In
	)

	local scaleTween = TweenService:Create(uiScale, closeInfo, {
		Scale = Animations.POPUP_START_SCALE
	})

	local fadeInfo = TweenInfo.new(Animations.POPUP_CLOSE_DURATION, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	local bgTween = TweenService:Create(frame, fadeInfo, {
		BackgroundTransparency = 1
	})

	-- Fade out ALL current descendants (handles both cached and dynamically created content)
	for _, child in ipairs(frame:GetDescendants()) do
		if child:IsA("GuiObject") and not child:IsA("UIListLayout") and not child:IsA("UIGridLayout") and not child:IsA("UIScale") and not child:IsA("UICorner") and not child:IsA("UIStroke") and not child:IsA("UIPadding") then
			TweenService:Create(child, fadeInfo, {BackgroundTransparency = 1}):Play()
		end
		if child:IsA("TextLabel") or child:IsA("TextButton") or child:IsA("TextBox") then
			TweenService:Create(child, fadeInfo, {TextTransparency = 1}):Play()
		end
		if child:IsA("ImageLabel") or child:IsA("ImageButton") or child:IsA("ViewportFrame") then
			TweenService:Create(child, fadeInfo, {ImageTransparency = 1}):Play()
		end
		if child:IsA("UIStroke") then
			TweenService:Create(child, fadeInfo, {Transparency = 1}):Play()
		end
		if child:IsA("ScrollingFrame") then
			child.ScrollBarThickness = 0
			TweenService:Create(child, fadeInfo, {ScrollBarImageTransparency = 1}):Play()
		end
	end

	scaleTween:Play()
	bgTween:Play()

	-- Hide and reset when done
	scaleTween.Completed:Once(function()
		frame.Visible = false
		uiScale.Scale = 1
		if callback then
			callback()
		end
	end)

	return scaleTween
end

-- ============================================================================
-- RIPPLE EFFECT
-- ============================================================================

-- Play a ripple flash effect on click - expanding circle that fades out
-- @param button: The button/frame to play the effect on
-- @param color: Optional color for the ripple (defaults to white)
-- @param duration: Optional duration (defaults to 0.4)
function Animations.playRippleEffect(button, color, duration)
	color = color or Color3.new(1, 1, 1)
	duration = duration or 0.4

	-- Create ripple circle
	local ripple = Instance.new("Frame")
	ripple.Name = "RippleEffect"
	ripple.BackgroundColor3 = color
	ripple.BackgroundTransparency = 0.5
	ripple.BorderSizePixel = 0
	ripple.AnchorPoint = Vector2.new(0.5, 0.5)
	ripple.Position = UDim2.new(0.5, 0, 0.5, 0)
	ripple.Size = UDim2.new(0, 0, 0, 0)
	ripple.ZIndex = button.ZIndex + 10
	ripple.Parent = button

	-- Make it circular
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = ripple

	-- Keep aspect ratio
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 1
	aspect.Parent = ripple

	-- Calculate target size (larger than button)
	local buttonSize = math.max(button.AbsoluteSize.X, button.AbsoluteSize.Y)
	local targetSize = buttonSize * 2.5

	-- Animate expansion and fade
	local expandInfo = TweenInfo.new(duration, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

	local expandTween = TweenService:Create(ripple, expandInfo, {
		Size = UDim2.new(0, targetSize, 0, targetSize),
		BackgroundTransparency = 1
	})

	expandTween:Play()

	-- Clean up when done
	expandTween.Completed:Once(function()
		ripple:Destroy()
	end)

	return expandTween
end

return Animations
