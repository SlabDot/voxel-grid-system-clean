--[[
	LayoutDefaults - Device-specific layout values for all UIs

	Contains generic layout values that can be used across all UI systems:
	- Device-specific values (touch targets, corner radius, padding)
	- Menu sizing presets (fullscreen, large, medium, small, bottomSheet)
]]

local LayoutDefaults = {}

-- ============================================================================
-- DEVICE-SPECIFIC VALUES
-- ============================================================================
-- Generic values that apply to all UIs per device type
LayoutDefaults.Device = {
	phone = {
		minTouchTarget = 44,
		cornerRadius = 12,
		padding = 8,
		fontSize = { min = 10, max = 14 },
		strokeWidth = 1,
	},
	tablet = {
		minTouchTarget = 44,
		cornerRadius = 14,
		padding = 10,
		fontSize = { min = 11, max = 16 },
		strokeWidth = 1,
	},
	pc = {
		minTouchTarget = 32,
		cornerRadius = 16,
		padding = 12,
		fontSize = { min = 12, max = 18 },
		strokeWidth = 2,
	},
	console = {
		minTouchTarget = 48,
		cornerRadius = 18,
		padding = 14,
		fontSize = { min = 14, max = 20 },
		strokeWidth = 2,
	},
}

-- ============================================================================
-- MENU SIZING PRESETS
-- ============================================================================
-- Common menu sizes that can be used by any UI
-- widthScale/heightScale are relative to screen size (0-1)
LayoutDefaults.MenuPresets = {
	fullscreen = {
		phone = { widthScale = 0.96, heightScale = 0.90 },
		tablet = { widthScale = 0.85, heightScale = 0.85 },
		pc = { widthScale = 0.70, heightScale = 0.80 },
		console = { widthScale = 0.75, heightScale = 0.80 },
	},
	large = {
		phone = { widthScale = 0.96, heightScale = 0.70 },
		tablet = { widthScale = 0.70, heightScale = 0.60 },
		pc = { widthScale = 0.50, heightScale = 0.55 },
		console = { widthScale = 0.55, heightScale = 0.55 },
	},
	medium = {
		phone = { widthScale = 0.90, heightScale = 0.50 },
		tablet = { widthScale = 0.50, heightScale = 0.50 },
		pc = { widthScale = 0.35, heightScale = 0.45 },
		console = { widthScale = 0.40, heightScale = 0.45 },
	},
	small = {
		phone = { widthScale = 0.80, heightScale = 0.35 },
		tablet = { widthScale = 0.40, heightScale = 0.35 },
		pc = { widthScale = 0.25, heightScale = 0.30 },
		console = { widthScale = 0.30, heightScale = 0.35 },
	},
	bottomSheet = {
		phone = { widthScale = 0.96, heightScale = 0.50 },
		tablet = { widthScale = 0.70, heightScale = 0.45 },
		pc = { widthScale = 0.40, heightScale = 0.40 },
		console = { widthScale = 0.45, heightScale = 0.45 },
	},
	sidePanel = {
		phone = { widthScale = 0.85, heightScale = 0.90 },
		tablet = { widthScale = 0.40, heightScale = 0.80 },
		pc = { widthScale = 0.25, heightScale = 0.70 },
		console = { widthScale = 0.30, heightScale = 0.70 },
	},
}

-- ============================================================================
-- GET DEVICE CONFIG
-- ============================================================================
-- Get layout config for current or specified device type
-- @param deviceType: Optional device type (phone/tablet/pc/console)
-- @return table: Device-specific layout values
function LayoutDefaults.getDeviceConfig(deviceType)
	deviceType = deviceType or "pc"
	return LayoutDefaults.Device[deviceType] or LayoutDefaults.Device.pc
end

-- ============================================================================
-- GET MENU PRESET
-- ============================================================================
-- Get menu sizing preset for current or specified device
-- @param presetName: Preset name (fullscreen/large/medium/small/bottomSheet/sidePanel)
-- @param deviceType: Optional device type
-- @return table: { widthScale, heightScale }
function LayoutDefaults.getMenuPreset(presetName, deviceType)
	deviceType = deviceType or "pc"
	local preset = LayoutDefaults.MenuPresets[presetName]
	if not preset then
		preset = LayoutDefaults.MenuPresets.medium
	end
	return preset[deviceType] or preset.pc
end

-- ============================================================================
-- HELPER: CREATE MENU SIZE UDIM2
-- ============================================================================
-- Convert menu preset to UDim2 size
-- @param presetName: Preset name
-- @param deviceType: Optional device type
-- @return UDim2: Menu size
function LayoutDefaults.getMenuSize(presetName, deviceType)
	local preset = LayoutDefaults.getMenuPreset(presetName, deviceType)
	return UDim2.new(preset.widthScale, 0, preset.heightScale, 0)
end

return LayoutDefaults
