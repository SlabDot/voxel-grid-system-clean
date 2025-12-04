--[[
	DebugPanel Initialization

	This LocalScript initializes the debug panel for DataStore monitoring.
	Press F9 to toggle the panel (admin/owner only).
]]

local DebugPanel = require(script.Parent.DebugPanel)

-- Initialize when player's GUI is ready
task.spawn(function()
	task.wait(2) -- Wait for game to load
	DebugPanel.initialize()
end)

return DebugPanel
