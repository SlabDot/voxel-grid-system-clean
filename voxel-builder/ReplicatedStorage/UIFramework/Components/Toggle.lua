--[[
	Toggle - ON/OFF switch component

	Creates a toggle switch with:
	- Pill-shaped background
	- Sliding knob
	- ON/OFF text label

	Usage:
		local toggle = Toggle.create({
			default = true,
			onColor = Color3.fromRGB(0, 200, 100),
			offColor = Color3.fromRGB(200, 80, 120),
			showLabel = true,
			onChange = function(isOn) print(isOn) end,
			parent = someFrame,
		})

		toggle.setValue(false)
		local isOn = toggle.getValue()
]]

local TweenService = game:GetService("TweenService")

local Toggle = {}

-- Will be set by UIFramework
Toggle._framework = nil

-- ============================================================================
-- CREATE TOGGLE
-- ============================================================================
function Toggle.create(config)
	local fw = Toggle._framework

	-- Config defaults
	local default = config.default or false
	local width = config.width or 70
	local height = config.height or 28
	local onColor = config.onColor or Color3.fromRGB(0, 200, 100)
	local offColor = config.offColor or Color3.fromRGB(200, 80, 120)
	local showLabel = config.showLabel ~= false
	local onChange = config.onChange

	-- State
	local isOn = default
	local enabled = true

	-- Main container
	local container = Instance.new("Frame")
	container.Name = config.name or "Toggle"
	container.Size = UDim2.new(0, width, 0, height)
	container.Position = config.position or UDim2.new(0, 0, 0, 0)
	container.BackgroundTransparency = 1
	container.Parent = config.parent

	if config.anchorPoint then
		container.AnchorPoint = config.anchorPoint
	end

	-- Track (pill-shaped background)
	local track = Instance.new("Frame")
	track.Name = "Track"
	track.Size = UDim2.new(1, 0, 1, 0)
	track.BackgroundColor3 = isOn and onColor or offColor
	track.BorderSizePixel = 0
	track.Parent = container

	local trackCorner = Instance.new("UICorner")
	trackCorner.CornerRadius = UDim.new(0, height / 2)
	trackCorner.Parent = track

	-- Knob (sliding circle)
	local knobPadding = 3
	local knobSize = height - (knobPadding * 2)
	local knob = Instance.new("Frame")
	knob.Name = "Knob"
	knob.Size = UDim2.new(0, knobSize, 0, knobSize)
	knob.Position = isOn and UDim2.new(1, -knobPadding, 0.5, 0) or UDim2.new(0, knobPadding, 0.5, 0)
	knob.AnchorPoint = isOn and Vector2.new(1, 0.5) or Vector2.new(0, 0.5)
	knob.BackgroundColor3 = Color3.new(1, 1, 1)
	knob.BorderSizePixel = 0
	knob.ZIndex = 2
	knob.Parent = container

	local knobCorner = Instance.new("UICorner")
	knobCorner.CornerRadius = UDim.new(1, 0)  -- Full circle
	knobCorner.Parent = knob

	-- Label (ON/OFF text)
	local label = nil
	if showLabel then
		label = Instance.new("TextLabel")
		label.Name = "Label"
		label.Size = UDim2.new(0.55, 0, 1, 0)
		label.Position = isOn and UDim2.new(0, 6, 0, 0) or UDim2.new(0.35, 0, 0, 0)
		label.BackgroundTransparency = 1
		label.Text = isOn and "ON" or "OFF"
		label.TextColor3 = Color3.new(1, 1, 1)
		label.TextScaled = true
		label.Font = Enum.Font.GothamBold
		label.ZIndex = 2
		label.Parent = container

		local labelConstraint = Instance.new("UITextSizeConstraint")
		labelConstraint.MinTextSize = 8
		labelConstraint.MaxTextSize = 12
		labelConstraint.Parent = label
	end

	-- Clickable area
	local clickArea = Instance.new("TextButton")
	clickArea.Name = "ClickArea"
	clickArea.Size = UDim2.new(1, 0, 1, 0)
	clickArea.BackgroundTransparency = 1
	clickArea.Text = ""
	clickArea.ZIndex = 3
	clickArea.Parent = container

	-- ========================================================================
	-- HELPER FUNCTIONS
	-- ========================================================================

	local function updateVisual(newState, animate)
		local targetColor = newState and onColor or offColor
		local knobPos = newState and UDim2.new(1, -knobPadding, 0.5, 0) or UDim2.new(0, knobPadding, 0.5, 0)
		local knobAnchor = newState and Vector2.new(1, 0.5) or Vector2.new(0, 0.5)

		if animate then
			local tweenInfo = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

			-- Animate track color
			TweenService:Create(track, tweenInfo, {BackgroundColor3 = targetColor}):Play()

			-- Animate knob position
			knob.AnchorPoint = knobAnchor
			TweenService:Create(knob, tweenInfo, {Position = knobPos}):Play()
		else
			track.BackgroundColor3 = targetColor
			knob.AnchorPoint = knobAnchor
			knob.Position = knobPos
		end

		-- Update label
		if label then
			label.Text = newState and "ON" or "OFF"
			label.Position = newState and UDim2.new(0, 6, 0, 0) or UDim2.new(0.35, 0, 0, 0)
		end
	end

	local function toggle()
		if not enabled then return end

		isOn = not isOn
		updateVisual(isOn, true)

		if onChange then
			onChange(isOn)
		end
	end

	-- ========================================================================
	-- INPUT HANDLING
	-- ========================================================================

	clickArea.MouseButton1Click:Connect(toggle)

	-- ========================================================================
	-- API
	-- ========================================================================

	local api = {
		frame = container,
		track = track,
		knob = knob,
	}

	function api.setValue(value, animate)
		isOn = value == true
		updateVisual(isOn, animate ~= false)
	end

	function api.getValue()
		return isOn
	end

	function api.setEnabled(isEnabled)
		enabled = isEnabled
		-- Dim when disabled
		local transparency = isEnabled and 0 or 0.5
		track.BackgroundTransparency = transparency
		knob.BackgroundTransparency = transparency
		if label then
			label.TextTransparency = transparency
		end
	end

	function api.setColors(newOnColor, newOffColor)
		if newOnColor then
			onColor = newOnColor
		end
		if newOffColor then
			offColor = newOffColor
		end
		updateVisual(isOn, false)
	end

	function api.destroy()
		container:Destroy()
	end

	return api
end

return Toggle
