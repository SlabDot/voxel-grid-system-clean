--[[
	Slider - Draggable slider component for volume controls, etc.

	Creates a slider with:
	- Track (dark background)
	- Fill (colored progress)
	- Draggable knob

	Usage:
		local slider = Slider.create({
			min = 0,
			max = 100,
			default = 50,
			step = 1,
			width = 180,
			height = 20,
			knobColor = Color3.fromRGB(0, 200, 100),
			fillColor = Color3.fromRGB(0, 180, 80),
			trackColor = Color3.fromRGB(50, 50, 60),
			onChange = function(value) print(value) end,
			parent = someFrame,
		})

		slider.setValue(75)
		local val = slider.getValue()
]]

local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local Slider = {}

-- Will be set by UIFramework
Slider._framework = nil

-- ============================================================================
-- CREATE SLIDER
-- ============================================================================
function Slider.create(config)
	local fw = Slider._framework

	-- Config defaults
	local min = config.min or 0
	local max = config.max or 100
	local default = config.default or min
	local step = config.step or 1
	local width = config.width or 180
	local height = config.height or 16
	local knobSize = config.knobSize or 22
	local knobColor = config.knobColor or Color3.fromRGB(0, 200, 100)
	local fillColor = config.fillColor or Color3.fromRGB(0, 180, 80)
	local trackColor = config.trackColor or Color3.fromRGB(50, 50, 60)
	local onChange = config.onChange

	-- State
	local currentValue = default
	local isDragging = false
	local enabled = true

	-- Main container
	local container = Instance.new("Frame")
	container.Name = config.name or "Slider"
	container.Size = UDim2.new(0, width, 0, knobSize)
	container.Position = config.position or UDim2.new(0, 0, 0, 0)
	container.BackgroundTransparency = 1
	container.Parent = config.parent

	if config.anchorPoint then
		container.AnchorPoint = config.anchorPoint
	end

	-- Track (background bar)
	local track = Instance.new("Frame")
	track.Name = "Track"
	track.Size = UDim2.new(1, 0, 0, height)
	track.Position = UDim2.new(0, 0, 0.5, 0)
	track.AnchorPoint = Vector2.new(0, 0.5)
	track.BackgroundColor3 = trackColor
	track.BorderSizePixel = 0
	track.Parent = container

	local trackCorner = Instance.new("UICorner")
	trackCorner.CornerRadius = UDim.new(0, height / 2)
	trackCorner.Parent = track

	-- Fill (progress bar)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.new(0, 0, 1, 0)
	fill.Position = UDim2.new(0, 0, 0, 0)
	fill.BackgroundColor3 = fillColor
	fill.BorderSizePixel = 0
	fill.Parent = track

	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0, height / 2)
	fillCorner.Parent = fill

	-- Knob (draggable circle)
	local knob = Instance.new("Frame")
	knob.Name = "Knob"
	knob.Size = UDim2.new(0, knobSize, 0, knobSize)
	knob.Position = UDim2.new(0, 0, 0.5, 0)
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.BackgroundColor3 = knobColor
	knob.BorderSizePixel = 0
	knob.ZIndex = 2
	knob.Parent = container

	local knobCorner = Instance.new("UICorner")
	knobCorner.CornerRadius = UDim.new(1, 0)  -- Full circle
	knobCorner.Parent = knob

	-- Optional knob shadow/glow
	local knobStroke = Instance.new("UIStroke")
	knobStroke.Color = Color3.fromRGB(0, 0, 0)
	knobStroke.Thickness = 2
	knobStroke.Transparency = 0.7
	knobStroke.Parent = knob

	-- Clickable area (covers track for click-to-set)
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

	local function valueToPosition(value)
		local percent = (value - min) / (max - min)
		return math.clamp(percent, 0, 1)
	end

	local function positionToValue(percent)
		local raw = min + (max - min) * percent
		-- Apply step
		if step > 0 then
			raw = math.floor(raw / step + 0.5) * step
		end
		return math.clamp(raw, min, max)
	end

	local function updateVisual(value, animate)
		local percent = valueToPosition(value)
		local trackWidth = track.AbsoluteSize.X

		-- Calculate positions
		local fillWidth = percent * trackWidth
		local knobX = percent * trackWidth

		if animate and fw then
			-- Animated update
			local tweenInfo = TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			TweenService:Create(fill, tweenInfo, {Size = UDim2.new(0, fillWidth, 1, 0)}):Play()
			TweenService:Create(knob, tweenInfo, {Position = UDim2.new(0, knobX, 0.5, 0)}):Play()
		else
			-- Instant update
			fill.Size = UDim2.new(0, fillWidth, 1, 0)
			knob.Position = UDim2.new(0, knobX, 0.5, 0)
		end
	end

	local function handleInput(inputPosition)
		if not enabled then return end

		local trackStart = track.AbsolutePosition.X
		local trackWidth = track.AbsoluteSize.X
		local relativeX = inputPosition.X - trackStart
		local percent = math.clamp(relativeX / trackWidth, 0, 1)

		local newValue = positionToValue(percent)

		if newValue ~= currentValue then
			currentValue = newValue
			updateVisual(currentValue, false)
			if onChange then
				onChange(currentValue)
			end
		end
	end

	-- ========================================================================
	-- INPUT HANDLING
	-- ========================================================================

	-- Click on track to set value
	clickArea.MouseButton1Down:Connect(function()
		if not enabled then return end
		isDragging = true

		-- Get mouse position
		local mouse = UserInputService:GetMouseLocation()
		handleInput(mouse)
	end)

	-- Mouse move while dragging
	local moveConnection = nil
	local releaseConnection = nil

	clickArea.MouseButton1Down:Connect(function()
		if moveConnection then moveConnection:Disconnect() end
		if releaseConnection then releaseConnection:Disconnect() end

		moveConnection = UserInputService.InputChanged:Connect(function(input)
			if isDragging and input.UserInputType == Enum.UserInputType.MouseMovement then
				handleInput(input.Position)
			end
		end)

		releaseConnection = UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				isDragging = false
				if moveConnection then
					moveConnection:Disconnect()
					moveConnection = nil
				end
				if releaseConnection then
					releaseConnection:Disconnect()
					releaseConnection = nil
				end
			end
		end)
	end)

	-- Touch support
	clickArea.TouchTap:Connect(function(touchPositions)
		if not enabled or #touchPositions == 0 then return end
		handleInput(touchPositions[1])
	end)

	clickArea.TouchPan:Connect(function(touchPositions, _, _, state)
		if not enabled or #touchPositions == 0 then return end
		if state == Enum.UserInputState.Change then
			handleInput(touchPositions[1])
		end
	end)

	-- ========================================================================
	-- API
	-- ========================================================================

	local api = {
		frame = container,
		track = track,
		fill = fill,
		knob = knob,
	}

	function api.setValue(value, animate)
		currentValue = math.clamp(value, min, max)
		-- Apply step
		if step > 0 then
			currentValue = math.floor(currentValue / step + 0.5) * step
		end
		updateVisual(currentValue, animate ~= false)
	end

	function api.getValue()
		return currentValue
	end

	function api.setEnabled(isEnabled)
		enabled = isEnabled
		container.Visible = true
		-- Dim when disabled
		local transparency = isEnabled and 0 or 0.5
		track.BackgroundTransparency = transparency
		fill.BackgroundTransparency = transparency
		knob.BackgroundTransparency = transparency
	end

	function api.setColors(newKnobColor, newFillColor)
		if newKnobColor then
			knob.BackgroundColor3 = newKnobColor
		end
		if newFillColor then
			fill.BackgroundColor3 = newFillColor
		end
	end

	function api.destroy()
		if moveConnection then moveConnection:Disconnect() end
		if releaseConnection then releaseConnection:Disconnect() end
		container:Destroy()
	end

	-- Initial visual update (deferred to allow parent sizing)
	task.defer(function()
		updateVisual(currentValue, false)
	end)

	return api
end

return Slider
