--[[
	ObjectHighlight - Shared highlight system for Build/Remove/Copy modes

	Creates consistent outline highlights around objects.
	Only one highlight can be active at a time.

	Performance: Uses throttling to avoid expensive Adornee changes every frame
]]

local ObjectHighlight = {}

-- The single active highlight instance
local activeHighlight = nil
local currentAdornee = nil

-- Throttling for Adornee changes (expensive operation ~4ms)
local HIGHLIGHT_THROTTLE = 0.05  -- 50ms between highlight changes
local lastHighlightTime = 0
local pendingTarget = nil  -- Target waiting to be highlighted

-- Preset colors for different modes
ObjectHighlight.Colors = {
	Build = {
		valid = {
			outline = Color3.fromRGB(255, 255, 255),  -- White
			fill = Color3.fromRGB(255, 255, 255),
		},
		invalid = {
			outline = Color3.fromRGB(255, 85, 85),    -- Red
			fill = Color3.fromRGB(255, 100, 100),
		},
	},
	Remove = {
		outline = Color3.fromRGB(255, 85, 85),        -- Red
		fill = Color3.fromRGB(255, 100, 100),
	},
	Copy = {
		outline = Color3.fromRGB(85, 170, 255),       -- Blue
		fill = Color3.fromRGB(100, 180, 255),
	},
}

--[[
	Creates or updates the highlight on an object
	@param target: The object to highlight (Model or BasePart)
	@param outlineColor: Color3 for the outline
	@param fillColor: Color3 for the fill (optional, defaults to outlineColor)
	@param fillTransparency: number 0-1 (optional, defaults to 0.5)
]]
function ObjectHighlight.show(target, outlineColor, fillColor, fillTransparency)
	if not target then
		ObjectHighlight.hide()
		return
	end

	fillColor = fillColor or outlineColor
	fillTransparency = fillTransparency or 0.5

	-- If same target, skip (colors are always the same in each mode)
	if activeHighlight and currentAdornee == target then
		return
	end

	-- Throttle Adornee changes (expensive ~4ms operation)
	local now = tick()
	if (now - lastHighlightTime) < HIGHLIGHT_THROTTLE then
		pendingTarget = target
		return  -- Skip this update, will catch up on next frame
	end
	lastHighlightTime = now
	pendingTarget = nil

	-- Reuse existing highlight if available, just change Adornee
	if activeHighlight then
		activeHighlight.Adornee = target
		currentAdornee = target
		return
	end

	-- Create new highlight only if none exists
	local highlight = Instance.new("Highlight")
	highlight.Name = "ObjectHighlight"
	highlight.Adornee = target
	highlight.FillTransparency = fillTransparency
	highlight.OutlineTransparency = 0
	highlight.OutlineColor = outlineColor
	highlight.FillColor = fillColor
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.Parent = workspace

	activeHighlight = highlight
	currentAdornee = target
end

--[[
	Updates the highlight color without changing the target
	@param outlineColor: Color3 for the outline
	@param fillColor: Color3 for the fill (optional)
	@param fillTransparency: number 0-1 (optional)
]]
function ObjectHighlight.setColor(outlineColor, fillColor, fillTransparency)
	if not activeHighlight then return end

	activeHighlight.OutlineColor = outlineColor
	if fillColor then
		activeHighlight.FillColor = fillColor
	end
	if fillTransparency then
		activeHighlight.FillTransparency = fillTransparency
	end
end

--[[
	Sets highlight for Build mode (valid or invalid)
	@param target: The object to highlight
	@param isValid: boolean - true for valid placement, false for invalid
]]
function ObjectHighlight.showBuild(target, isValid)
	local colors = isValid and ObjectHighlight.Colors.Build.valid or ObjectHighlight.Colors.Build.invalid
	ObjectHighlight.show(target, colors.outline, colors.fill, 0.5)
end

--[[
	Sets highlight for Remove mode
	@param target: The object to highlight
]]
function ObjectHighlight.showRemove(target)
	local colors = ObjectHighlight.Colors.Remove
	ObjectHighlight.show(target, colors.outline, colors.fill, 0.5)
end

--[[
	Sets highlight for Copy mode
	@param target: The object to highlight
]]
function ObjectHighlight.showCopy(target)
	local colors = ObjectHighlight.Colors.Copy
	ObjectHighlight.show(target, colors.outline, colors.fill, 0.5)
end

--[[
	Hides the active highlight (keeps instance for reuse)
]]
function ObjectHighlight.hide()
	if activeHighlight then
		activeHighlight.Adornee = nil
		currentAdornee = nil
		pendingTarget = nil
	end
end

--[[
	Destroys the highlight instance completely (call on mode exit)
]]
function ObjectHighlight.destroy()
	if activeHighlight then
		activeHighlight:Destroy()
		activeHighlight = nil
		currentAdornee = nil
		pendingTarget = nil
	end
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
	return activeHighlight ~= nil
end

return ObjectHighlight
