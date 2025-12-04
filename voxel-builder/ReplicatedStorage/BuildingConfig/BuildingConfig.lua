--[[
	BuildingConfig - Main Module
	Combines all config files and provides helper functions
]]

local BuildingConfig = {}

-- Load sub-modules
BuildingConfig.Categories = require(script.Parent.Categories)
BuildingConfig.Materials = require(script.Parent.Materials)
BuildingConfig.Colors = require(script.Parent.Colors)
BuildingConfig.Blocks = require(script.Parent.Blocks)

-- Cache for quick lookups
local categoryById = {}
for _, cat in ipairs(BuildingConfig.Categories) do
	categoryById[cat.id] = cat
end

--[[
	Get block info by template name
	@param templateName - Name of the block template
	@return Block info table or nil
]]
function BuildingConfig.getBlock(templateName)
	return BuildingConfig.Blocks[templateName]
end

--[[
	Get category info by ID
	@param categoryId - Category ID string
	@return Category info table or nil
]]
function BuildingConfig.getCategory(categoryId)
	return categoryById[categoryId]
end

--[[
	Get all blocks in a category
	@param categoryId - Category ID string
	@return Array of {templateName, blockInfo} pairs
]]
function BuildingConfig.getBlocksByCategory(categoryId)
	local results = {}
	for templateName, blockInfo in pairs(BuildingConfig.Blocks) do
		if blockInfo.category == categoryId then
			table.insert(results, {
				templateName = templateName,
				info = blockInfo
			})
		end
	end
	-- Sort by display name
	table.sort(results, function(a, b)
		return a.info.displayName < b.info.displayName
	end)
	return results
end

--[[
	Get sorted categories
	@return Array of categories sorted by order
]]
function BuildingConfig.getSortedCategories()
	local sorted = {}
	for _, cat in ipairs(BuildingConfig.Categories) do
		table.insert(sorted, cat)
	end
	table.sort(sorted, function(a, b)
		return a.order < b.order
	end)
	return sorted
end

--[[
	Get material enum from ID
	@param materialId - Material ID string (e.g., "SmoothPlastic")
	@return Enum.Material value or nil
]]
function BuildingConfig.getMaterialEnum(materialId)
	local success, material = pcall(function()
		return Enum.Material[materialId]
	end)
	return success and material or nil
end

return BuildingConfig
