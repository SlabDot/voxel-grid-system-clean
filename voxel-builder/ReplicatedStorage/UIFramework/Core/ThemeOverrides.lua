--[[
	ThemeOverrides - Component-specific style overrides

	Allows easy customization of component styles without modifying core code.
	When importing a GUI package, update these overrides to match the new style.

	Usage:
		local ThemeOverrides = require(ReplicatedStorage.UIFramework.Core.ThemeOverrides)

		-- Get style for a button variant
		local style = ThemeOverrides.getStyle("Button", "Primary")

		-- Apply a GUI package
		ThemeOverrides.applyPackage({
			Button = {
				Default = { BackgroundColor = Color3.new(1, 0, 0) }
			}
		})
]]

local Theme = require(script.Parent.Theme)

local ThemeOverrides = {}

-- ============================================================================
-- BUTTON STYLES
-- ============================================================================
ThemeOverrides.Button = {
	Default = {
		BackgroundColor = Theme.Colors.Panel,
		HoverColor = Theme.Colors.SlotHover,
		ActiveColor = Theme.Colors.SlotSelected,
		TextColor = Theme.Colors.TextPrimary,
		BorderColor = Theme.Colors.SlotBorder,
		BorderRadius = Theme.Radius.MD,
		Padding = Theme.Spacing.SM,
	},
	Primary = {
		BackgroundColor = Theme.Colors.Primary,
		HoverColor = Theme.Colors.PrimaryHover,
		ActiveColor = Theme.Colors.Primary,
		TextColor = Theme.Colors.TextPrimary,
		BorderColor = Theme.Colors.Primary,
		BorderRadius = Theme.Radius.MD,
	},
	Secondary = {
		BackgroundColor = Theme.Colors.Secondary,
		HoverColor = Theme.Colors.SlotHover,
		ActiveColor = Theme.Colors.SlotSelected,
		TextColor = Theme.Colors.TextPrimary,
		BorderColor = Theme.Colors.Secondary,
		BorderRadius = Theme.Radius.MD,
	},
	Danger = {
		BackgroundColor = Theme.Colors.Danger,
		HoverColor = Color3.fromRGB(255, 100, 100),
		ActiveColor = Theme.Colors.Danger,
		TextColor = Theme.Colors.TextPrimary,
		BorderColor = Theme.Colors.Danger,
		BorderRadius = Theme.Radius.MD,
	},
	Success = {
		BackgroundColor = Theme.Colors.Success,
		HoverColor = Color3.fromRGB(50, 220, 110),
		ActiveColor = Theme.Colors.Success,
		TextColor = Theme.Colors.TextPrimary,
		BorderColor = Theme.Colors.Success,
		BorderRadius = Theme.Radius.MD,
	},
	Ghost = {
		BackgroundColor = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.9,
		HoverColor = Theme.Colors.SlotHover,
		HoverTransparency = 0.7,
		TextColor = Theme.Colors.TextSecondary,
		BorderColor = Theme.Colors.SlotBorder,
		BorderRadius = Theme.Radius.MD,
	},
}

-- ============================================================================
-- MENU STYLES
-- ============================================================================
ThemeOverrides.Menu = {
	Default = {
		BackgroundColor = Theme.Colors.Background,
		BackgroundTransparency = 0.02,
		BorderColor = Theme.Colors.SlotBorder,
		BorderWidth = 2,
		BorderRadius = Theme.Radius.LG,
		HeaderHeight = 50,
		HeaderColor = Theme.Colors.Panel,
		Padding = Theme.Spacing.MD,
	},
	SidePanel = {
		BackgroundColor = Theme.Colors.Background,
		BackgroundTransparency = 0.05,
		BorderColor = Theme.Colors.SlotBorder,
		BorderWidth = 1,
		BorderRadius = Theme.Radius.MD,
		HeaderHeight = 40,
		HeaderColor = Theme.Colors.Panel,
		Padding = Theme.Spacing.SM,
	},
}

-- ============================================================================
-- POPUP STYLES
-- ============================================================================
ThemeOverrides.Popup = {
	Default = {
		BackgroundColor = Theme.Colors.Background,
		BackgroundTransparency = 0.02,
		BorderColor = Theme.Colors.Primary,
		BorderWidth = 2,
		BorderRadius = Theme.Radius.LG,
		OverlayColor = Theme.Colors.Overlay,
		OverlayTransparency = 0.5,
		Padding = Theme.Spacing.LG,
	},
	Modal = {
		BackgroundColor = Theme.Colors.Panel,
		BackgroundTransparency = 0,
		BorderColor = Theme.Colors.SlotBorder,
		BorderWidth = 2,
		BorderRadius = Theme.Radius.XL,
		OverlayColor = Theme.Colors.Overlay,
		OverlayTransparency = 0.4,
		Padding = Theme.Spacing.XL,
	},
}

-- ============================================================================
-- TOAST STYLES
-- ============================================================================
ThemeOverrides.Toast = {
	Default = {
		BackgroundColor = Color3.fromRGB(60, 60, 70),
		BackgroundTransparency = 0.05,
		BorderRadius = Theme.Radius.MD,
		TextColor = Theme.Colors.TextPrimary,
		IconSize = 32,
		Padding = Theme.Spacing.SM,
	},
}

-- ============================================================================
-- TOGGLE STYLES
-- ============================================================================
ThemeOverrides.Toggle = {
	Default = {
		OnColor = Theme.Colors.Success,
		OffColor = Color3.fromRGB(60, 60, 75),
		KnobColor = Color3.new(1, 1, 1),
		Width = 40,
		Height = 20,
		BorderRadius = Theme.Radius.Full,
	},
}

-- ============================================================================
-- INPUT STYLES
-- ============================================================================
ThemeOverrides.Input = {
	Default = {
		BackgroundColor = Theme.Colors.Panel,
		BorderColor = Theme.Colors.SlotBorder,
		FocusBorderColor = Theme.Colors.Primary,
		TextColor = Theme.Colors.TextPrimary,
		PlaceholderColor = Theme.Colors.TextMuted,
		BorderRadius = Theme.Radius.MD,
		Padding = Theme.Spacing.SM,
	},
}

-- ============================================================================
-- CARD STYLES
-- ============================================================================
ThemeOverrides.Card = {
	Default = {
		BackgroundColor = Theme.Colors.SlotBg,
		HoverColor = Theme.Colors.SlotHover,
		SelectedColor = Theme.Colors.SlotSelected,
		BorderColor = Theme.Colors.SlotBorder,
		BorderRadius = Theme.Radius.MD,
		Padding = Theme.Spacing.SM,
	},
}

-- ============================================================================
-- HELPER FUNCTIONS
-- ============================================================================

-- Get style for a component variant
-- @param componentType: "Button", "Menu", "Popup", etc.
-- @param variant: Style variant (default "Default")
-- @return table: Style properties
function ThemeOverrides.getStyle(componentType, variant)
	variant = variant or "Default"
	local component = ThemeOverrides[componentType]
	if not component then
		warn("[ThemeOverrides] Unknown component type: " .. tostring(componentType))
		return {}
	end

	local style = component[variant]
	if not style then
		-- Fall back to Default variant
		style = component.Default or {}
	end

	return style
end

-- Apply a GUI package (override multiple styles at once)
-- @param packageOverrides: Table of { ComponentType = { Variant = { property = value } } }
function ThemeOverrides.applyPackage(packageOverrides)
	for componentType, variants in pairs(packageOverrides) do
		if ThemeOverrides[componentType] then
			for variantName, overrides in pairs(variants) do
				if ThemeOverrides[componentType][variantName] then
					-- Merge overrides into existing style
					for key, value in pairs(overrides) do
						ThemeOverrides[componentType][variantName][key] = value
					end
				else
					-- Create new variant
					ThemeOverrides[componentType][variantName] = overrides
				end
			end
		else
			-- Create new component type
			ThemeOverrides[componentType] = variants
		end
	end
end

-- Reset all styles to defaults (reload Theme values)
function ThemeOverrides.reset()
	-- This would require re-requiring Theme, which isn't ideal
	-- For now, users should reload the place to reset
	warn("[ThemeOverrides] reset() not implemented - reload place to reset styles")
end

return ThemeOverrides
