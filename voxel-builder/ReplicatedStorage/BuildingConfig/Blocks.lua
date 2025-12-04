--[[
	Blocks Configuration
	Easy to add/remove blocks

	Each block maps template name to:
	- category: Category ID (from Categories.lua)
	- price: Cost to place (display only for now)
	- displayName: Name shown in UI
	- interactable: Optional, shows indicator in UI
	- priceExponential: Optional, price increases with count
]]

return {
	-- Basic blocks
	Block = {
		category = "Basic",
		price = 5,
		displayName = "Stone Block",
	},
	Cube = {
		category = "Basic",
		price = 10,
		displayName = "Cube",
	},
	Block_Red = {
		category = "Basic",
		price = 5,
		displayName = "Red Block",
	},
	Block_Green = {
		category = "Basic",
		price = 5,
		displayName = "Green Block",
	},
	Block_Blue = {
		category = "Basic",
		price = 5,
		displayName = "Blue Block",
	},
	Block_Yellow = {
		category = "Basic",
		price = 5,
		displayName = "Yellow Block",
	},

	-- Defense blocks
	Wall = {
		category = "Defense",
		price = 25,
		displayName = "Wall",
	},
	Tower = {
		category = "Defense",
		price = 50,
		displayName = "Tower",
		priceExponential = true,
	},

	-- Advanced blocks
	Platform = {
		category = "Advanced",
		price = 30,
		displayName = "Platform",
	},
	Beam = {
		category = "Advanced",
		price = 20,
		displayName = "Beam",
	},
	Pillar = {
		category = "Advanced",
		price = 40,
		displayName = "Pillar",
	},
	Shape_L = {
		category = "Advanced",
		price = 35,
		displayName = "L-Shape",
	},

	-- Add more blocks here as needed:
	-- YourBlock = {
	--     category = "Farming",  -- or "Furniture", "Decor", etc.
	--     price = 15,
	--     displayName = "Your Block Name",
	-- },
}
