--[[
	ObjectHighlight - Simple SelectionBox outline with pulse effect

	Uses SelectionBox for clean wireframe outlines.
	Features subtle pulsing transparency like voxel builders.
]]

local RunService = game:GetService("RunService")

local ObjectHighlight = {}

-- State
local selectionBox = nil
local currentAdornee = nil
local pulseConnection = nil
local pulseTime = 0

-- Store original transparencies
local originalTransparencies = {}

-- Settings
local LINE_THICKNESS = 0.03           -- Thin lines
local TRANSPARENCY_MIN = 0.1          -- Most visible (pulse peak)
local TRANSPARENCY_MAX = 0.5          -- Least visible (pulse trough)
local SURFACE_TRANSPARENCY = 0.85     -- SelectionBox fill (mostly transparent)
local PULSE_SPEED = 0.8               -- Slow breathing
local TARGET_TRANSPARENCY = 0.5       -- Object semi-transparent

-- Preset colors for different modes
ObjectHighlight.Colors = {
	Build = {
		valid = Color3.fromRGB(255, 255, 255),   -- White
		invalid = Color3.fromRGB(255, 85, 85),   -- Red
	},
	Remove = Color3.fromRGB(255, 85, 85),        -- Red
	Copy = Color3.fromRGB(85, 170, 255),         -- Blue
	Config = Color3.fromRGB(251, 191, 36),       -- Yellow/Orange
}

--[[
	Makes target object transparent (stores original values)
]]
local function makeTargetTransparent(target)
	if not target then return end

	originalTransparencies = {}

	if target:IsA("Model") then
		for _, part in ipairs(target:GetDescendants()) do
			if part:IsA("BasePart") then
				originalTransparencies[part] = part.Transparency
				part.Transparency = TARGET_TRANSPARENCY
			end
		end
	elseif target:IsA("BasePart") then
		originalTransparencies[target] = target.Transparency
		target.Transparency = TARGET_TRANSPARENCY
	end
end

--[[
	Restores target object's original transparency
]]
local function restoreTargetTransparency()
	for part, originalTrans in pairs(originalTransparencies) do
		if part and part.Parent then
			part.Transparency = originalTrans
		end
	end
	originalTransparencies = {}
end

--[[
	Starts the pulse animation
]]
local function startPulse()
	if pulseConnection then return end

	pulseTime = 0
	pulseConnection = RunService.RenderStepped:Connect(function(dt)
		if not selectionBox then return end

		pulseTime = pulseTime + dt * PULSE_SPEED
		local alpha = (math.sin(pulseTime * math.pi * 2) + 1) / 2
		local transparency = TRANSPARENCY_MIN + (TRANSPARENCY_MAX - TRANSPARENCY_MIN) * alpha

		selectionBox.Transparency = transparency
	end)
end

--[[
	Stops the pulse animation
]]
local function stopPulse()
	if pulseConnection then
		pulseConnection:Disconnect()
		pulseConnection = nil
	end
	pulseTime = 0
end

--[[
	Creates or updates the highlight on an object
]]
function ObjectHighlight.show(target, color)
	if not target then
		ObjectHighlight.hide()
		return
	end

	-- If same target, just update color
	if currentAdornee == target then
		if selectionBox then
			selectionBox.Color3 = color
		end
		return
	end

	-- Restore previous target's transparency
	restoreTargetTransparency()

	-- Make new target transparent
	makeTargetTransparent(target)

	-- Create or update SelectionBox
	if not selectionBox then
		selectionBox = Instance.new("SelectionBox")
		selectionBox.Name = "ObjectHighlight"
		selectionBox.LineThickness = LINE_THICKNESS
		selectionBox.SurfaceTransparency = SURFACE_TRANSPARENCY
		selectionBox.Transparency = TRANSPARENCY_MIN
	end

	selectionBox.Adornee = target
	selectionBox.Color3 = color
	selectionBox.SurfaceColor3 = color
	selectionBox.Parent = target

	currentAdornee = target

	-- Start pulse animation
	startPulse()
end

--[[
	Updates the color without changing the target
]]
function ObjectHighlight.setColor(color)
	if selectionBox then
		selectionBox.Color3 = color
		selectionBox.SurfaceColor3 = color
	end
end

--[[
	Sets highlight for Build mode (valid or invalid)
]]
function ObjectHighlight.showBuild(target, isValid)
	local color = isValid and ObjectHighlight.Colors.Build.valid or ObjectHighlight.Colors.Build.invalid
	ObjectHighlight.show(target, color)
end

--[[
	Sets highlight for Remove mode
]]
function ObjectHighlight.showRemove(target)
	ObjectHighlight.show(target, ObjectHighlight.Colors.Remove)
end

--[[
	Sets highlight for Copy mode
]]
function ObjectHighlight.showCopy(target)
	ObjectHighlight.show(target, ObjectHighlight.Colors.Copy)
end

--[[
	Sets highlight for Config mode
]]
function ObjectHighlight.showConfig(target)
	ObjectHighlight.show(target, ObjectHighlight.Colors.Config)
end

--[[
	Hides the highlight
]]
function ObjectHighlight.hide()
	restoreTargetTransparency()
	stopPulse()

	if selectionBox then
		selectionBox.Adornee = nil
		selectionBox.Parent = nil
	end

	currentAdornee = nil
end

--[[
	Destroys the highlight (call on mode exit)
]]
function ObjectHighlight.destroy()
	restoreTargetTransparency()
	stopPulse()

	if selectionBox then
		selectionBox:Destroy()
		selectionBox = nil
	end

	currentAdornee = nil
end

--[[
	Returns the currently highlighted object
]]
function ObjectHighlight.getTarget()
	return currentAdornee
end

--[[
	Returns whether a highlight is currently active
]]
function ObjectHighlight.isActive()
	return selectionBox ~= nil and currentAdornee ~= nil
end

return ObjectHighlight
