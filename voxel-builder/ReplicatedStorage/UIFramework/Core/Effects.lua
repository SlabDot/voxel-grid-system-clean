--[[
	Effects - Centralized UI effects beyond basic tweens

	Contains special visual effects for UI feedback:
	- Shimmer (loading state)
	- Pulse (attention)
	- Shake (error feedback)
	- Glow (highlight)
	- Confetti (celebration)

	Usage:
		local Effects = require(ReplicatedStorage.UIFramework.Core.Effects)
		Effects.playShimmer(element)
		Effects.playPulse(element, Color3.new(1, 0, 0))
		Effects.playShake(element)
]]

local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent.Theme)

local Effects = {}

-- ============================================================================
-- SHIMMER EFFECT (Loading state)
-- ============================================================================
-- Creates a moving highlight across an element
-- @param element: The GuiObject to apply shimmer to
-- @param duration: Duration of one shimmer cycle (default 1 second)
-- @return shimmer: The shimmer frame (call :Destroy() to stop)
function Effects.playShimmer(element, duration)
	duration = duration or 1

	-- Create shimmer frame
	local shimmer = Instance.new("Frame")
	shimmer.Name = "ShimmerEffect"
	shimmer.Size = UDim2.new(0.3, 0, 1, 0)
	shimmer.Position = UDim2.new(-0.3, 0, 0, 0)
	shimmer.BackgroundColor3 = Color3.new(1, 1, 1)
	shimmer.BackgroundTransparency = 0.8
	shimmer.BorderSizePixel = 0
	shimmer.ZIndex = element.ZIndex + 1
	shimmer.ClipsDescendants = false
	shimmer.Parent = element

	-- Gradient for smooth shimmer look
	local gradient = Instance.new("UIGradient")
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	gradient.Parent = shimmer

	-- Animate shimmer across element (loop infinitely)
	local tween = TweenService:Create(shimmer,
		TweenInfo.new(duration, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1),
		{ Position = UDim2.new(1, 0, 0, 0) }
	)
	tween:Play()

	return shimmer
end

-- Stop shimmer effect
-- @param shimmer: The shimmer frame returned by playShimmer
function Effects.stopShimmer(shimmer)
	if shimmer then
		shimmer:Destroy()
	end
end

-- ============================================================================
-- PULSE EFFECT (Attention)
-- ============================================================================
-- Flashes an element's background color to draw attention
-- @param element: The GuiObject to pulse
-- @param color: Optional pulse color (default Primary)
-- @param pulseCount: Number of pulses (default 3)
-- @param duration: Duration per pulse (default 0.2)
function Effects.playPulse(element, color, pulseCount, duration)
	color = color or Theme.Colors.Primary
	pulseCount = pulseCount or 3
	duration = duration or 0.2

	local originalColor = element.BackgroundColor3

	local function doPulse(remaining)
		if remaining <= 0 then
			return
		end

		-- Pulse in
		local pulseIn = TweenService:Create(element,
			TweenInfo.new(duration / 2, Enum.EasingStyle.Sine, Enum.EasingDirection.Out),
			{ BackgroundColor3 = color }
		)

		pulseIn:Play()
		pulseIn.Completed:Once(function()
			-- Pulse out
			local pulseOut = TweenService:Create(element,
				TweenInfo.new(duration / 2, Enum.EasingStyle.Sine, Enum.EasingDirection.In),
				{ BackgroundColor3 = originalColor }
			)

			pulseOut:Play()
			pulseOut.Completed:Once(function()
				doPulse(remaining - 1)
			end)
		end)
	end

	doPulse(pulseCount)
end

-- ============================================================================
-- SHAKE EFFECT (Error feedback)
-- ============================================================================
-- Shakes an element horizontally to indicate an error
-- @param element: The GuiObject to shake
-- @param intensity: Shake intensity in pixels (default 5)
-- @param duration: Total shake duration (default 0.3)
function Effects.playShake(element, intensity, duration)
	intensity = intensity or 5
	duration = duration or 0.3

	local originalPosition = element.Position
	local shakeInterval = 0.03
	local elapsed = 0

	-- Use a task to handle the shake animation
	task.spawn(function()
		while elapsed < duration do
			local offsetX = math.random(-intensity, intensity)
			element.Position = UDim2.new(
				originalPosition.X.Scale, originalPosition.X.Offset + offsetX,
				originalPosition.Y.Scale, originalPosition.Y.Offset
			)
			task.wait(shakeInterval)
			elapsed = elapsed + shakeInterval
		end

		-- Reset to original position
		element.Position = originalPosition
	end)
end

-- ============================================================================
-- GLOW EFFECT (Highlight)
-- ============================================================================
-- Adds a glow effect around an element
-- @param element: The GuiObject to glow
-- @param color: Glow color (default Primary)
-- @param intensity: Glow intensity/transparency (default 0.5)
-- @param size: Glow size expansion in pixels (default 10)
-- @return glow: The glow frame (call :Destroy() to remove)
function Effects.applyGlow(element, color, intensity, size)
	color = color or Theme.Colors.Primary
	intensity = intensity or 0.5
	size = size or 10

	-- Create glow frame behind element
	local glow = Instance.new("Frame")
	glow.Name = "GlowEffect"
	glow.Size = UDim2.new(1, size * 2, 1, size * 2)
	glow.Position = UDim2.new(0.5, 0, 0.5, 0)
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.BackgroundColor3 = color
	glow.BackgroundTransparency = 1 - intensity
	glow.BorderSizePixel = 0
	glow.ZIndex = element.ZIndex - 1
	glow.Parent = element

	-- Add corner to match element (assume similar corner radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, Theme.Radius.LG + size / 2)
	corner.Parent = glow

	return glow
end

-- Remove glow effect
-- @param glow: The glow frame returned by applyGlow
function Effects.removeGlow(glow)
	if glow then
		glow:Destroy()
	end
end

-- ============================================================================
-- BOUNCE EFFECT (Selection feedback)
-- ============================================================================
-- Bounces an element up and down
-- @param element: The GuiObject to bounce
-- @param height: Bounce height in pixels (default 10)
-- @param duration: Bounce duration (default 0.3)
function Effects.playBounce(element, height, duration)
	height = height or 10
	duration = duration or 0.3

	local originalPosition = element.Position

	-- Bounce up
	local bounceUp = TweenService:Create(element,
		TweenInfo.new(duration / 2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Position = UDim2.new(
			originalPosition.X.Scale, originalPosition.X.Offset,
			originalPosition.Y.Scale, originalPosition.Y.Offset - height
		)}
	)

	bounceUp:Play()
	bounceUp.Completed:Once(function()
		-- Bounce down
		local bounceDown = TweenService:Create(element,
			TweenInfo.new(duration / 2, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out),
			{ Position = originalPosition }
		)
		bounceDown:Play()
	end)
end

-- ============================================================================
-- SCALE POP EFFECT (Appear/disappear)
-- ============================================================================
-- Scales an element in/out with a pop effect
-- @param element: The GuiObject to pop
-- @param scaleIn: If true, scales from 0 to 1; if false, scales from 1 to 0
-- @param duration: Animation duration (default 0.2)
-- @param callback: Optional function to call when complete
function Effects.playScalePop(element, scaleIn, duration, callback)
	duration = duration or 0.2

	-- Get or create UIScale
	local uiScale = element:FindFirstChild("PopScale")
	if not uiScale then
		uiScale = Instance.new("UIScale")
		uiScale.Name = "PopScale"
		uiScale.Parent = element
	end

	if scaleIn then
		uiScale.Scale = 0
		element.Visible = true

		local tween = TweenService:Create(uiScale,
			TweenInfo.new(duration, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Scale = 1 }
		)
		tween:Play()
		if callback then
			tween.Completed:Once(callback)
		end
	else
		local tween = TweenService:Create(uiScale,
			TweenInfo.new(duration, Enum.EasingStyle.Back, Enum.EasingDirection.In),
			{ Scale = 0 }
		)
		tween:Play()
		tween.Completed:Once(function()
			element.Visible = false
			uiScale.Scale = 1  -- Reset for next time
			if callback then callback() end
		end)
	end
end

-- ============================================================================
-- TYPEWRITER EFFECT (Text reveal)
-- ============================================================================
-- Reveals text character by character
-- @param textLabel: The TextLabel to animate
-- @param text: The text to reveal
-- @param charDelay: Delay between characters (default 0.03)
-- @param callback: Optional function to call when complete
function Effects.playTypewriter(textLabel, text, charDelay, callback)
	charDelay = charDelay or 0.03

	textLabel.Text = ""

	task.spawn(function()
		for i = 1, #text do
			textLabel.Text = string.sub(text, 1, i)
			task.wait(charDelay)
		end

		if callback then
			callback()
		end
	end)
end

return Effects
