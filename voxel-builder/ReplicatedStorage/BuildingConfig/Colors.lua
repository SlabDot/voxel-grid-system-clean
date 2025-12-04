--[[
	Colors Configuration
	Easy to add/remove colors for Config mode color picker

	Each color has:
	- id: Unique identifier for server sync
	- name: Display name (optional, for tooltips)
	- color: Color3 value
]]

return {
	-- Reds
	{ id = "red", name = "Red", color = Color3.fromRGB(220, 50, 50) },
	{ id = "darkred", name = "Dark Red", color = Color3.fromRGB(139, 0, 0) },
	{ id = "salmon", name = "Salmon", color = Color3.fromRGB(250, 128, 114) },

	-- Oranges
	{ id = "orange", name = "Orange", color = Color3.fromRGB(255, 165, 0) },
	{ id = "darkorange", name = "Dark Orange", color = Color3.fromRGB(255, 140, 0) },

	-- Yellows
	{ id = "yellow", name = "Yellow", color = Color3.fromRGB(255, 255, 0) },
	{ id = "gold", name = "Gold", color = Color3.fromRGB(255, 215, 0) },
	{ id = "lightyellow", name = "Light Yellow", color = Color3.fromRGB(255, 255, 224) },

	-- Greens
	{ id = "green", name = "Green", color = Color3.fromRGB(50, 220, 50) },
	{ id = "darkgreen", name = "Dark Green", color = Color3.fromRGB(0, 100, 0) },
	{ id = "lime", name = "Lime", color = Color3.fromRGB(50, 205, 50) },
	{ id = "forest", name = "Forest", color = Color3.fromRGB(34, 139, 34) },

	-- Cyans
	{ id = "cyan", name = "Cyan", color = Color3.fromRGB(0, 255, 255) },
	{ id = "teal", name = "Teal", color = Color3.fromRGB(0, 128, 128) },

	-- Blues
	{ id = "blue", name = "Blue", color = Color3.fromRGB(50, 50, 220) },
	{ id = "lightblue", name = "Light Blue", color = Color3.fromRGB(135, 206, 235) },
	{ id = "navy", name = "Navy", color = Color3.fromRGB(0, 0, 128) },
	{ id = "royalblue", name = "Royal Blue", color = Color3.fromRGB(65, 105, 225) },

	-- Purples
	{ id = "purple", name = "Purple", color = Color3.fromRGB(128, 0, 128) },
	{ id = "violet", name = "Violet", color = Color3.fromRGB(138, 43, 226) },
	{ id = "magenta", name = "Magenta", color = Color3.fromRGB(255, 0, 255) },
	{ id = "lavender", name = "Lavender", color = Color3.fromRGB(230, 230, 250) },

	-- Pinks
	{ id = "pink", name = "Pink", color = Color3.fromRGB(255, 192, 203) },
	{ id = "hotpink", name = "Hot Pink", color = Color3.fromRGB(255, 105, 180) },

	-- Browns
	{ id = "brown", name = "Brown", color = Color3.fromRGB(139, 69, 19) },
	{ id = "tan", name = "Tan", color = Color3.fromRGB(210, 180, 140) },
	{ id = "beige", name = "Beige", color = Color3.fromRGB(245, 245, 220) },

	-- Grays
	{ id = "white", name = "White", color = Color3.fromRGB(255, 255, 255) },
	{ id = "lightgray", name = "Light Gray", color = Color3.fromRGB(200, 200, 200) },
	{ id = "gray", name = "Gray", color = Color3.fromRGB(128, 128, 128) },
	{ id = "darkgray", name = "Dark Gray", color = Color3.fromRGB(64, 64, 64) },
	{ id = "black", name = "Black", color = Color3.fromRGB(20, 20, 20) },
}
