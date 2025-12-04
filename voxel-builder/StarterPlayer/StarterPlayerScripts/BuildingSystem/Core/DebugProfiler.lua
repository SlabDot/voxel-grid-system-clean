--[[
	DebugProfiler - Performance monitoring for building system

	Tracks execution time of different operations to identify lag sources.
	Toggle with F4 key to see real-time performance stats.

	Usage:
		DebugProfiler.start("RaycastManager")
		-- do work
		DebugProfiler.stop("RaycastManager")
]]

local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

local DebugProfiler = {}

-- Configuration
local CONFIG = {
	ENABLED = false,
	UPDATE_INTERVAL = 0.5, -- Update display every 0.5 seconds
	MAX_SAMPLES = 60,      -- Keep last 60 samples for averaging
}

-- Timing data
local timings = {}  -- { [name] = { samples = {}, current = 0, startTime = 0 } }
local frameTimeSamples = {}
local lastFrameTime = 0

-- UI elements
local screenGui = nil
local mainFrame = nil
local updateConnection = nil

--[[
	Initializes timing data for a named operation
]]
local function ensureTimingData(name)
	if not timings[name] then
		timings[name] = {
			samples = {},
			current = 0,
			startTime = 0,
			callCount = 0,
		}
	end
end

--[[
	Starts timing an operation
	@param name - Name of the operation (e.g., "RaycastManager", "findPlacedObject")
]]
function DebugProfiler.start(name)
	if not CONFIG.ENABLED then return end

	ensureTimingData(name)
	timings[name].startTime = tick()
end

--[[
	Stops timing an operation and records the sample
	@param name - Name of the operation
]]
function DebugProfiler.stop(name)
	if not CONFIG.ENABLED then return end

	local data = timings[name]
	if not data or data.startTime == 0 then return end

	local elapsed = (tick() - data.startTime) * 1000 -- Convert to ms
	data.current = elapsed
	data.callCount = data.callCount + 1

	-- Add to samples (rolling window)
	table.insert(data.samples, elapsed)
	if #data.samples > CONFIG.MAX_SAMPLES then
		table.remove(data.samples, 1)
	end

	data.startTime = 0
end

--[[
	Records a single timing value directly
	@param name - Name of the operation
	@param timeMs - Time in milliseconds
]]
function DebugProfiler.record(name, timeMs)
	if not CONFIG.ENABLED then return end

	ensureTimingData(name)
	local data = timings[name]

	data.current = timeMs
	data.callCount = data.callCount + 1

	table.insert(data.samples, timeMs)
	if #data.samples > CONFIG.MAX_SAMPLES then
		table.remove(data.samples, 1)
	end
end

--[[
	Gets average time for an operation
	@param name - Name of the operation
	@return number - Average time in ms, or 0 if no data
]]
function DebugProfiler.getAverage(name)
	local data = timings[name]
	if not data or #data.samples == 0 then return 0 end

	local sum = 0
	for _, sample in ipairs(data.samples) do
		sum = sum + sample
	end
	return sum / #data.samples
end

--[[
	Gets current (last) time for an operation
	@param name - Name of the operation
	@return number - Last recorded time in ms
]]
function DebugProfiler.getCurrent(name)
	local data = timings[name]
	return data and data.current or 0
end

--[[
	Gets call count for an operation
	@param name - Name of the operation
	@return number - Number of times operation was called
]]
function DebugProfiler.getCallCount(name)
	local data = timings[name]
	return data and data.callCount or 0
end

--[[
	Resets all timing data
]]
function DebugProfiler.reset()
	timings = {}
	frameTimeSamples = {}
end

--[[
	Creates the debug UI
]]
local function createUI()
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")

	screenGui = Instance.new("ScreenGui")
	screenGui.Name = "DebugProfiler"
	screenGui.ResetOnSpawn = false
	screenGui.DisplayOrder = 1000
	screenGui.Parent = playerGui

	mainFrame = Instance.new("Frame")
	mainFrame.Name = "ProfilerFrame"
	mainFrame.Size = UDim2.new(0, 280, 0, 300)
	mainFrame.Position = UDim2.new(1, -290, 0, 50)
	mainFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 30)
	mainFrame.BackgroundTransparency = 0.1
	mainFrame.BorderSizePixel = 0
	mainFrame.Visible = false
	mainFrame.Parent = screenGui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = mainFrame

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Size = UDim2.new(1, 0, 0, 30)
	title.BackgroundColor3 = Color3.fromRGB(40, 40, 60)
	title.BorderSizePixel = 0
	title.Text = "Performance Profiler (F4)"
	title.TextColor3 = Color3.fromRGB(255, 255, 255)
	title.TextSize = 14
	title.Font = Enum.Font.GothamBold
	title.Parent = mainFrame

	local titleCorner = Instance.new("UICorner")
	titleCorner.CornerRadius = UDim.new(0, 8)
	titleCorner.Parent = title

	local contentFrame = Instance.new("ScrollingFrame")
	contentFrame.Name = "Content"
	contentFrame.Size = UDim2.new(1, -10, 1, -40)
	contentFrame.Position = UDim2.new(0, 5, 0, 35)
	contentFrame.BackgroundTransparency = 1
	contentFrame.BorderSizePixel = 0
	contentFrame.ScrollBarThickness = 4
	contentFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
	contentFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	contentFrame.Parent = mainFrame

	local listLayout = Instance.new("UIListLayout")
	listLayout.SortOrder = Enum.SortOrder.Name
	listLayout.Padding = UDim.new(0, 2)
	listLayout.Parent = contentFrame
end

--[[
	Creates a row for displaying timing data
]]
local function createRow(parent, name)
	local row = Instance.new("Frame")
	row.Name = name
	row.Size = UDim2.new(1, -10, 0, 20)
	row.BackgroundTransparency = 1
	row.Parent = parent

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "Name"
	nameLabel.Size = UDim2.new(0.5, 0, 1, 0)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Text = name
	nameLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
	nameLabel.TextSize = 11
	nameLabel.Font = Enum.Font.RobotoMono
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	nameLabel.Parent = row

	local valueLabel = Instance.new("TextLabel")
	valueLabel.Name = "Value"
	valueLabel.Size = UDim2.new(0.5, 0, 1, 0)
	valueLabel.Position = UDim2.new(0.5, 0, 0, 0)
	valueLabel.BackgroundTransparency = 1
	valueLabel.Text = "0.00ms"
	valueLabel.TextColor3 = Color3.fromRGB(100, 255, 100)
	valueLabel.TextSize = 11
	valueLabel.Font = Enum.Font.RobotoMono
	valueLabel.TextXAlignment = Enum.TextXAlignment.Right
	valueLabel.Parent = row

	return row
end

--[[
	Updates the UI with current timing data
]]
local function updateUI()
	if not mainFrame or not mainFrame.Visible then return end

	local content = mainFrame:FindFirstChild("Content")
	if not content then return end

	-- Calculate frame time
	local now = tick()
	local frameTime = (now - lastFrameTime) * 1000
	lastFrameTime = now

	table.insert(frameTimeSamples, frameTime)
	if #frameTimeSamples > CONFIG.MAX_SAMPLES then
		table.remove(frameTimeSamples, 1)
	end

	-- Calculate average FPS
	local avgFrameTime = 0
	for _, sample in ipairs(frameTimeSamples) do
		avgFrameTime = avgFrameTime + sample
	end
	avgFrameTime = avgFrameTime / math.max(1, #frameTimeSamples)
	local fps = 1000 / math.max(0.001, avgFrameTime)

	-- Update or create FPS row
	local fpsRow = content:FindFirstChild("_FPS")
	if not fpsRow then
		fpsRow = createRow(content, "_FPS")
		fpsRow:FindFirstChild("Name").Text = "FPS"
	end
	local fpsValue = fpsRow:FindFirstChild("Value")
	fpsValue.Text = string.format("%.0f", fps)
	fpsValue.TextColor3 = fps >= 50 and Color3.fromRGB(100, 255, 100)
		or fps >= 30 and Color3.fromRGB(255, 200, 100)
		or Color3.fromRGB(255, 100, 100)

	-- Update or create frame time row
	local frameRow = content:FindFirstChild("_FrameTime")
	if not frameRow then
		frameRow = createRow(content, "_FrameTime")
		frameRow:FindFirstChild("Name").Text = "Frame Time"
	end
	local frameValue = frameRow:FindFirstChild("Value")
	frameValue.Text = string.format("%.2fms", avgFrameTime)
	frameValue.TextColor3 = avgFrameTime <= 16.67 and Color3.fromRGB(100, 255, 100)
		or avgFrameTime <= 33.33 and Color3.fromRGB(255, 200, 100)
		or Color3.fromRGB(255, 100, 100)

	-- Update timing rows
	for name, data in pairs(timings) do
		local row = content:FindFirstChild(name)
		if not row then
			row = createRow(content, name)
		end

		local avg = DebugProfiler.getAverage(name)
		local valueLabel = row:FindFirstChild("Value")
		valueLabel.Text = string.format("%.3fms", avg)

		-- Color code based on time
		if avg < 0.5 then
			valueLabel.TextColor3 = Color3.fromRGB(100, 255, 100) -- Green
		elseif avg < 2 then
			valueLabel.TextColor3 = Color3.fromRGB(255, 200, 100) -- Yellow
		else
			valueLabel.TextColor3 = Color3.fromRGB(255, 100, 100) -- Red
		end
	end
end

--[[
	Shows the profiler UI
]]
function DebugProfiler.show()
	if not screenGui then
		createUI()
	end
	mainFrame.Visible = true
	CONFIG.ENABLED = true
	lastFrameTime = tick()

	if not updateConnection then
		updateConnection = RunService.RenderStepped:Connect(updateUI)
	end
	print("[DebugProfiler] Enabled - tracking performance")
end

--[[
	Hides the profiler UI
]]
function DebugProfiler.hide()
	if mainFrame then
		mainFrame.Visible = false
	end
	CONFIG.ENABLED = false

	if updateConnection then
		updateConnection:Disconnect()
		updateConnection = nil
	end
	print("[DebugProfiler] Disabled")
end

--[[
	Toggles the profiler UI
]]
function DebugProfiler.toggle()
	if CONFIG.ENABLED then
		DebugProfiler.hide()
	else
		DebugProfiler.show()
	end
end

--[[
	Returns whether profiling is enabled
]]
function DebugProfiler.isEnabled()
	return CONFIG.ENABLED
end

--[[
	Wraps a function with timing
	@param name - Name for the timing
	@param func - Function to wrap
	@return function - Wrapped function that records timing
]]
function DebugProfiler.wrap(name, func)
	return function(...)
		DebugProfiler.start(name)
		local results = {func(...)}
		DebugProfiler.stop(name)
		return unpack(results)
	end
end

return DebugProfiler
