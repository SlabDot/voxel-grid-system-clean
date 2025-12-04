--[[
	Theme - Centralized design tokens for all UIs

	Contains all shared design tokens used across the game's UI system:
	- Colors (backgrounds, accents, text)
	- Typography (fonts, sizes)
	- Spacing (padding, margins)
	- Radius (corner rounding)
	- Animation timing

	Individual UIs can extend this with their own tokens.
]]

local Theme = {}

-- ============================================================================
-- COLORS (Shared across all UIs)
-- ============================================================================
Theme.Colors = {
	-- Backgrounds
	Background = Color3.fromRGB(20, 20, 25),
	Panel = Color3.fromRGB(35, 35, 45),
	PanelLight = Color3.fromRGB(45, 45, 55),
	Surface = Color3.fromRGB(30, 30, 40),

	-- Slots/Buttons
	SlotBg = Color3.fromRGB(35, 35, 45),
	SlotHover = Color3.fromRGB(50, 50, 65),
	SlotSelected = Color3.fromRGB(60, 60, 75),
	SlotBorder = Color3.fromRGB(60, 60, 75),

	-- Accents
	Primary = Color3.fromRGB(99, 102, 241),   -- Indigo
	PrimaryHover = Color3.fromRGB(129, 132, 255),
	Secondary = Color3.fromRGB(75, 85, 99),
	Success = Color3.fromRGB(34, 197, 94),    -- Green
	Danger = Color3.fromRGB(239, 68, 68),     -- Red
	Warning = Color3.fromRGB(251, 191, 36),   -- Yellow
	Info = Color3.fromRGB(100, 180, 255),     -- Light Blue

	-- Text
	TextPrimary = Color3.fromRGB(255, 255, 255),
	TextSecondary = Color3.fromRGB(180, 180, 190),
	TextMuted = Color3.fromRGB(120, 120, 135),
	TextDisabled = Color3.fromRGB(80, 80, 90),

	-- Overlay
	Overlay = Color3.fromRGB(0, 0, 0),
}

-- ============================================================================
-- TYPOGRAPHY
-- ============================================================================
Theme.Typography = {
	-- Font families
	FontFamily = {
		Default = Enum.Font.Gotham,
		Medium = Enum.Font.GothamMedium,
		Bold = Enum.Font.GothamBold,
		Black = Enum.Font.GothamBlack,
	},

	-- Font sizes (in pixels)
	Size = {
		XS = 10,
		SM = 12,
		MD = 14,
		LG = 16,
		XL = 20,
		XXL = 24,
		XXXL = 32,
	},
}

-- ============================================================================
-- SPACING
-- ============================================================================
Theme.Spacing = {
	XS = 4,
	SM = 8,
	MD = 12,
	LG = 16,
	XL = 24,
	XXL = 32,
	XXXL = 48,
}

-- ============================================================================
-- BORDER RADIUS
-- ============================================================================
Theme.Radius = {
	None = 0,
	SM = 4,
	MD = 8,
	LG = 12,
	XL = 16,
	XXL = 24,
	Full = 9999,  -- Fully rounded (pill shape)
}

-- ============================================================================
-- ANIMATION TIMING
-- ============================================================================
Theme.Animation = {
	-- Durations (in seconds)
	Fast = 0.1,
	Normal = 0.15,
	Slow = 0.25,
	Slower = 0.35,

	-- Easing styles
	EasingStyle = Enum.EasingStyle.Quint,
	EasingDirection = Enum.EasingDirection.Out,
}

-- ============================================================================
-- ASSETS (for GUI package swapping)
-- ============================================================================
Theme.Assets = {
	-- Placeholder asset IDs - replace when importing GUI packages
	-- ButtonBackground = "rbxassetid://...",
	-- MenuBackground = "rbxassetid://...",
	-- IconSet = "rbxassetid://...",
}

-- ============================================================================
-- EXTEND FUNCTION
-- ============================================================================
-- Create a new colors table that includes all Theme.Colors plus additional colors
-- @param extraColors: Table of additional colors to merge
-- @return table: Merged colors table
function Theme.extend(extraColors)
	local merged = {}

	-- Start with all Theme.Colors
	for key, value in pairs(Theme.Colors) do
		merged[key] = value
	end

	-- Add/override with extra colors
	if extraColors then
		for key, value in pairs(extraColors) do
			merged[key] = value
		end
	end

	return merged
end

return Theme
