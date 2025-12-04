--[[
	Categories Configuration
	Easy to add/remove block categories

	Each category has:
	- name: Display name
	- color: Button/label color
	- order: Sort order in UI
]]

return {
	{
		id = "Basic",
		name = "Basic",
		color = Color3.fromRGB(250, 204, 21),  -- Yellow
		order = 1
	},
	{
		id = "Defense",
		name = "Defense",
		color = Color3.fromRGB(248, 113, 113), -- Red
		order = 2
	},
	{
		id = "Advanced",
		name = "Advanced",
		color = Color3.fromRGB(244, 114, 182), -- Pink
		order = 3
	},
	{
		id = "Farming",
		name = "Farming",
		color = Color3.fromRGB(74, 222, 128),  -- Green
		order = 4
	},
	{
		id = "Furniture",
		name = "Furniture",
		color = Color3.fromRGB(217, 186, 153), -- Beige
		order = 5
	},
	{
		id = "Decor",
		name = "Decor",
		color = Color3.fromRGB(156, 163, 175), -- Gray
		order = 6
	},
}
