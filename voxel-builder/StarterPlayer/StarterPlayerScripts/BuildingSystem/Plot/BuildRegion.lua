--[[
	BuildRegion Module
	Handles build region boundaries and validation
]]

local BuildState = require(script.Parent.Parent.Core.BuildState)

local BuildRegion = {}

-- External permission checker (set by PermissionClient after it loads)
-- This avoids circular dependency - PermissionClient will register itself
local permittedPlotChecker = nil
local permittedPlotGridOriginGetter = nil

function BuildRegion.registerPermissionChecker(checker, gridOriginGetter)
	permittedPlotChecker = checker
	permittedPlotGridOriginGetter = gridOriginGetter
end

--[[
	Sets the build region (restricts placement to specific area)
	@param region - Part or Model defining the allowed build area
]]
function BuildRegion.set(region)
	if typeof(region) ~= "Instance" then
		warn("Invalid build region - must be a Part or Model")
		return
	end

	local boundsPart = nil

	if region:IsA("BasePart") then
		boundsPart = region
	elseif region:IsA("Model") then
		boundsPart = region:FindFirstChild("Limit")
		if not boundsPart or not boundsPart:IsA("BasePart") then
			boundsPart = region:FindFirstChildWhichIsA("BasePart")
		end
	end

	if boundsPart then
		BuildState.buildRegion = boundsPart
		BuildState.gridOriginX = boundsPart.Position.X - (boundsPart.Size.X / 2)
		BuildState.gridOriginY = boundsPart.Position.Y + (boundsPart.Size.Y / 2)
		BuildState.gridOriginZ = boundsPart.Position.Z - (boundsPart.Size.Z / 2)
		print("Build region set to:", boundsPart.Name)
	else
		warn("Invalid build region - no valid BasePart found")
	end
end

--[[
	Clears the current build region
]]
function BuildRegion.clear()
	BuildState.buildRegion = nil
end

--[[
	Checks if a position is within the build region (own plot OR permitted plots)
	@param position - Vector3 world position
	@return boolean - true if position is within allowed region
	@return string|nil - plotType: "own", "permitted", or nil
	@return number|nil - plotOwnerId if permitted plot
]]
function BuildRegion.isInRegion(position)
	-- Check own plot first
	if BuildState.buildRegion then
		local part = BuildState.buildRegion
		local relativePos = part.CFrame:PointToObjectSpace(position)
		local halfSize = part.Size / 2

		local inXZ = math.abs(relativePos.X) <= halfSize.X
			and math.abs(relativePos.Z) <= halfSize.Z
		local aboveGround = position.Y >= BuildState.gridOriginY

		if inXZ and aboveGround then
			return true, "own", nil
		end
	end

	-- Check permitted plots (using registered checker to avoid circular dependency)
	if permittedPlotChecker then
		local inPermitted, plotPart, ownerUserId = permittedPlotChecker(position)
		if inPermitted then
			return true, "permitted", ownerUserId
		end
	end

	-- Not in any allowed region
	if not BuildState.buildRegion then
		return true, nil, nil  -- No region set, allow anywhere (single player fallback)
	end

	return false, nil, nil
end

--[[
	Gets extended region info - which plot a position is in
	@param position - Vector3 world position
	@return table|nil - {inRegion, plotType, ownerUserId, gridOrigin, boundsPart}
]]
function BuildRegion.getRegionInfo(position)
	-- Check own plot first
	if BuildState.buildRegion then
		local part = BuildState.buildRegion
		local relativePos = part.CFrame:PointToObjectSpace(position)
		local halfSize = part.Size / 2

		local inXZ = math.abs(relativePos.X) <= halfSize.X
			and math.abs(relativePos.Z) <= halfSize.Z
		local aboveGround = position.Y >= BuildState.gridOriginY

		if inXZ and aboveGround then
			return {
				inRegion = true,
				plotType = "own",
				ownerUserId = nil,
				gridOrigin = BuildState.getGridOrigin(),
				boundsPart = part
			}
		end
	end

	-- Check permitted plots (using registered checker to avoid circular dependency)
	if permittedPlotChecker then
		local inPermitted, plotPart, ownerUserId = permittedPlotChecker(position)
		if inPermitted then
			local gridOrigin = nil
			if permittedPlotGridOriginGetter then
				gridOrigin = permittedPlotGridOriginGetter(ownerUserId)
			end

			local boundsPart = plotPart:FindFirstChild("Limit")
			if not boundsPart or not boundsPart:IsA("BasePart") then
				boundsPart = plotPart:FindFirstChildWhichIsA("BasePart")
			end

			return {
				inRegion = true,
				plotType = "permitted",
				ownerUserId = ownerUserId,
				gridOrigin = gridOrigin,
				boundsPart = boundsPart
			}
		end
	end

	return nil
end

--[[
	Auto-detects build region on load (single-player)
]]
function BuildRegion.autoDetect()
	if BuildState.isMultiplayer then
		print("Multiplayer mode - claim a plot to start building")
		return
	end

	local region = workspace:FindFirstChild("BuildRegion") or workspace:FindFirstChild("Plot")
	if region and region:IsA("BasePart") then
		BuildRegion.set(region)
	else
		print("No build region found - building allowed anywhere")
	end
end

return BuildRegion
