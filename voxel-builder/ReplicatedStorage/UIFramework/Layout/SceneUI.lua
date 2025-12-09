--[[
	SceneUI - Utilities for working with scene-based UI elements

	Handles UI elements placed in a special folder in StarterGui (like "DoneScreens").
	Provides utilities to find, clone, wire up, and integrate scene UIs with the framework.

	Configuration:
		SceneUI.CONFIG.FOLDER_NAME = "DoneScreens"  -- Change this to use a different folder

	Usage:
		local SceneUI = UIFramework.SceneUI

		-- Get the scene folder (creates reference on first call)
		local folder = SceneUI.getSceneFolder()

		-- Clone a UI element from the scene folder
		local spinWheel = SceneUI.clone("SpinWheel", screenGui)

		-- Find child by path (dot notation)
		local mainWheel = SceneUI.findByPath(spinWheel, "Wheel.Main")

		-- Wire close button automatically
		SceneUI.wireCloseButton(spinWheel, function()
			MyMenu.close()
		end)

		-- Wire any button by name
		SceneUI.wireButton(spinWheel, "SpinButton", function()
			doSpin()
		end)

		-- Full integration: clone + wire + register with MenuManager
		local api = SceneUI.createMenu({
			name = "SpinWheel",
			menuId = "spinWheelMenu",
			parent = screenGui,
			layer = MenuManager.Layer.FLOATING_POPUP,
			closeButtons = {"CloseButton"},  -- Auto-wire these
			onOpen = function(frame) end,
			onClose = function(frame) end,
		})
		-- Returns: { frame, open, close, toggle, isOpen }
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")  -- Needed for spin animations with custom easing

local SceneUI = {}

-- ============================================================================
-- CONFIGURATION
-- ============================================================================
SceneUI.CONFIG = {
	-- Name of the folder in StarterGui containing scene-based UIs
	-- Change this to use a different folder name
	FOLDER_NAME = "DoneScreens",

	-- Common close button names to auto-detect
	CLOSE_BUTTON_NAMES = {
		"CloseButton",
		"Close",
		"CloseBtn",
		"XButton",
		"X",
		"Exit",
		"ExitButton",
	},

	-- Pattern for finding buttons (ImageButton or TextButton)
	BUTTON_CLASSES = {"ImageButton", "TextButton"},
}

-- Internal references
SceneUI._sceneFolder = nil
SceneUI._menuManager = nil
SceneUI._animations = nil

-- ============================================================================
-- SCENE FOLDER ACCESS
-- ============================================================================

-- Get the scene folder from PlayerGui
-- @return Folder|nil: The scene folder, or nil if not found
function SceneUI.getSceneFolder()
	-- Return cached reference if valid
	if SceneUI._sceneFolder and SceneUI._sceneFolder.Parent then
		return SceneUI._sceneFolder
	end

	local player = Players.LocalPlayer
	if not player then
		warn("[SceneUI] No LocalPlayer found")
		return nil
	end

	local playerGui = player:WaitForChild("PlayerGui", 5)
	if not playerGui then
		warn("[SceneUI] PlayerGui not found")
		return nil
	end

	-- Find the scene folder
	local folder = playerGui:FindFirstChild(SceneUI.CONFIG.FOLDER_NAME)
	if not folder then
		-- Try to find in StarterGui (before it's cloned to PlayerGui)
		local starterGui = game:GetService("StarterGui")
		folder = starterGui:FindFirstChild(SceneUI.CONFIG.FOLDER_NAME)
		if folder then
			-- Wait for it to appear in PlayerGui
			folder = playerGui:WaitForChild(SceneUI.CONFIG.FOLDER_NAME, 5)
		end
	end

	if not folder then
		warn("[SceneUI] Scene folder '" .. SceneUI.CONFIG.FOLDER_NAME .. "' not found in PlayerGui")
		return nil
	end

	SceneUI._sceneFolder = folder
	return folder
end

-- Check if a scene UI element exists
-- @param name: Name of the UI element
-- @return boolean: True if exists
function SceneUI.exists(name)
	local folder = SceneUI.getSceneFolder()
	if not folder then return false end
	return folder:FindFirstChild(name) ~= nil
end

-- Get a scene UI element (original, not cloned)
-- @param name: Name of the UI element
-- @return Instance|nil: The UI element, or nil if not found
function SceneUI.get(name)
	local folder = SceneUI.getSceneFolder()
	if not folder then return nil end
	return folder:FindFirstChild(name)
end

-- ============================================================================
-- CLONING
-- ============================================================================

-- Clone a UI element from the scene folder
-- @param name: Name of the UI element to clone
-- @param parent: Parent to attach the clone to
-- @param options: Optional table { visible = false, name = "NewName" }
-- @return Instance|nil: The cloned UI element, or nil if not found
function SceneUI.clone(name, parent, options)
	options = options or {}

	local folder = SceneUI.getSceneFolder()
	if not folder then return nil end

	local original = folder:FindFirstChild(name)
	if not original then
		warn("[SceneUI] UI element '" .. name .. "' not found in scene folder")
		return nil
	end

	local clone = original:Clone()
	clone.Name = options.name or name
	clone.Visible = options.visible ~= nil and options.visible or false
	clone.Parent = parent

	return clone
end

-- Clone and hide original (prevents duplicates if script reruns)
-- @param name: Name of the UI element
-- @param parent: Parent for the clone
-- @param options: Optional table
-- @return Instance|nil: The cloned UI element
function SceneUI.cloneAndHideOriginal(name, parent, options)
	local folder = SceneUI.getSceneFolder()
	if not folder then return nil end

	local original = folder:FindFirstChild(name)
	if not original then
		warn("[SceneUI] UI element '" .. name .. "' not found in scene folder")
		return nil
	end

	-- Hide original to prevent visual duplicates
	original.Visible = false

	return SceneUI.clone(name, parent, options)
end

-- ============================================================================
-- FINDING CHILDREN
-- ============================================================================

-- Find a child by dot-notation path
-- @param root: Root instance to search from
-- @param path: Dot-separated path (e.g., "Wheel.Main.Purple")
-- @return Instance|nil: The found instance, or nil
function SceneUI.findByPath(root, path)
	if not root or not path then return nil end

	local current = root
	for segment in string.gmatch(path, "[^%.]+") do
		current = current:FindFirstChild(segment)
		if not current then
			return nil
		end
	end

	return current
end

-- Find first child matching any of the given names
-- @param root: Root instance to search from
-- @param names: Array of names to try
-- @param recursive: If true, search descendants too
-- @return Instance|nil: First matching instance
function SceneUI.findFirstByNames(root, names, recursive)
	if not root then return nil end

	for _, name in ipairs(names) do
		local child
		if recursive then
			child = root:FindFirstChild(name, true)
		else
			child = root:FindFirstChild(name)
		end
		if child then
			return child
		end
	end

	return nil
end

-- Find all buttons in a frame
-- @param root: Root instance to search
-- @return table: Array of button instances
function SceneUI.findAllButtons(root)
	local buttons = {}

	for _, descendant in ipairs(root:GetDescendants()) do
		for _, className in ipairs(SceneUI.CONFIG.BUTTON_CLASSES) do
			if descendant:IsA(className) then
				table.insert(buttons, descendant)
				break
			end
		end
	end

	return buttons
end

-- Find all elements with a specific attribute
-- @param root: Root instance
-- @param attributeName: Name of the attribute
-- @param attributeValue: Optional value to match (if nil, any value matches)
-- @return table: Array of matching instances
function SceneUI.findByAttribute(root, attributeName, attributeValue)
	local results = {}

	for _, descendant in ipairs(root:GetDescendants()) do
		local value = descendant:GetAttribute(attributeName)
		if value ~= nil then
			if attributeValue == nil or value == attributeValue then
				table.insert(results, descendant)
			end
		end
	end

	return results
end

-- ============================================================================
-- WIRING BUTTONS
-- ============================================================================

-- Wire a close button (auto-detects common close button names)
-- @param root: Root frame to search in
-- @param callback: Function to call when clicked
-- @return boolean: True if a close button was found and wired
function SceneUI.wireCloseButton(root, callback)
	local closeBtn = SceneUI.findFirstByNames(root, SceneUI.CONFIG.CLOSE_BUTTON_NAMES, true)

	if not closeBtn then
		return false
	end

	-- Handle both ImageButton and TextButton
	if closeBtn:IsA("ImageButton") or closeBtn:IsA("TextButton") then
		closeBtn.MouseButton1Click:Connect(callback)
		return true
	end

	-- If it's a Frame with a child button, try to find it
	local childButton = closeBtn:FindFirstChildWhichIsA("ImageButton") or closeBtn:FindFirstChildWhichIsA("TextButton")
	if childButton then
		childButton.MouseButton1Click:Connect(callback)
		return true
	end

	return false
end

-- Wire a button by name
-- @param root: Root frame to search in
-- @param buttonName: Name of the button
-- @param callback: Function to call when clicked
-- @param recursive: Search descendants (default true)
-- @return GuiButton|nil: The button if found
function SceneUI.wireButton(root, buttonName, callback, recursive)
	if recursive == nil then recursive = true end

	local button = recursive and root:FindFirstChild(buttonName, true) or root:FindFirstChild(buttonName)

	if not button then
		return nil
	end

	if button:IsA("ImageButton") or button:IsA("TextButton") then
		button.MouseButton1Click:Connect(callback)
		return button
	end

	return nil
end

-- Wire multiple buttons by name
-- @param root: Root frame
-- @param buttonMap: Table of { buttonName = callback }
-- @return table: Table of { buttonName = button } for successfully wired buttons
function SceneUI.wireButtons(root, buttonMap)
	local wired = {}

	for buttonName, callback in pairs(buttonMap) do
		local button = SceneUI.wireButton(root, buttonName, callback)
		if button then
			wired[buttonName] = button
		end
	end

	return wired
end

-- ============================================================================
-- TEXT/VALUE UPDATES
-- ============================================================================

-- Update text in a TextLabel by path
-- @param root: Root frame
-- @param path: Path to the TextLabel (e.g., "SpinButton.TxT")
-- @param text: New text value
-- @return boolean: True if updated
function SceneUI.setText(root, path, text)
	local label = SceneUI.findByPath(root, path)
	if label and (label:IsA("TextLabel") or label:IsA("TextButton") or label:IsA("TextBox")) then
		label.Text = text
		return true
	end
	return false
end

-- Update image in an ImageLabel by path
-- @param root: Root frame
-- @param path: Path to the ImageLabel
-- @param imageId: New image asset ID
-- @return boolean: True if updated
function SceneUI.setImage(root, path, imageId)
	local image = SceneUI.findByPath(root, path)
	if image and (image:IsA("ImageLabel") or image:IsA("ImageButton")) then
		image.Image = imageId
		return true
	end
	return false
end

-- ============================================================================
-- ANIMATION HELPERS (Spin wheel specific - uses TweenService for custom easing)
-- ============================================================================

-- Rotate a frame with custom easing (for spin wheels, dials, etc.)
-- NOTE: For simple animations, use UIFramework.smoothTween instead
-- @param frame: Frame to rotate
-- @param degrees: Target rotation in degrees
-- @param duration: Animation duration
-- @param easingStyle: Optional easing style (default Quart for natural deceleration)
-- @param easingDirection: Optional direction (default Out)
-- @return Tween: The tween object (call :Play() to start)
function SceneUI.rotateTo(frame, degrees, duration, easingStyle, easingDirection)
	local tweenInfo = TweenInfo.new(
		duration or 1,
		easingStyle or Enum.EasingStyle.Quart,
		easingDirection or Enum.EasingDirection.Out
	)

	return TweenService:Create(frame, tweenInfo, { Rotation = degrees })
end

-- Spin animation (for spin wheels) - rotates multiple times then lands on target
-- Creates satisfying deceleration effect with Quart easing
-- @param frame: Frame to spin
-- @param targetDegrees: Final rotation (where to land, 0-360)
-- @param options: { spins = 5, duration = 4, easing = Enum.EasingStyle, onComplete = function() end }
-- @return Tween: The tween object (call :Play() to start)
function SceneUI.spinTo(frame, targetDegrees, options)
	options = options or {}
	local spins = options.spins or 5
	local duration = options.duration or 4
	local easing = options.easing or Enum.EasingStyle.Quart

	-- Calculate total rotation: multiple full spins + offset to land on target
	-- Start from current rotation to allow consecutive spins
	local startRotation = frame.Rotation
	local totalRotation = startRotation + (spins * 360) + (targetDegrees - (startRotation % 360))

	local tweenInfo = TweenInfo.new(duration, easing, Enum.EasingDirection.Out)
	local tween = TweenService:Create(frame, tweenInfo, { Rotation = totalRotation })

	if options.onComplete then
		tween.Completed:Once(options.onComplete)
	end

	return tween
end

-- Reset rotation (useful after spin completes to normalize the value)
-- @param frame: Frame to reset
-- @param normalize: If true, keeps visual position but normalizes to 0-360 range
function SceneUI.resetRotation(frame, normalize)
	if normalize then
		frame.Rotation = frame.Rotation % 360
	else
		frame.Rotation = 0
	end
end

-- ============================================================================
-- MENU INTEGRATION
-- ============================================================================

-- Create a full menu from scene UI with MenuManager integration
-- @param config: Configuration table
--   - name: Name of the UI element in scene folder (required)
--   - menuId: Unique menu ID for MenuManager (required)
--   - parent: Parent to attach cloned UI to (required)
--   - layer: MenuManager layer (default FLOATING_POPUP)
--   - closeButtons: Array of button names to wire as close buttons
--   - onOpen: Callback when menu opens (receives frame)
--   - onClose: Callback when menu closes (receives frame)
--   - onInit: Callback after frame is cloned but before registration (receives frame)
-- @return table|nil: { frame, open, close, toggle, isOpen } or nil on failure
function SceneUI.createMenu(config)
	if not config.name then
		warn("[SceneUI] createMenu requires 'name'")
		return nil
	end
	if not config.menuId then
		warn("[SceneUI] createMenu requires 'menuId'")
		return nil
	end
	if not config.parent then
		warn("[SceneUI] createMenu requires 'parent'")
		return nil
	end

	-- Clone the UI
	local frame = SceneUI.cloneAndHideOriginal(config.name, config.parent)
	if not frame then
		return nil
	end

	-- Prepare popup animations if available
	if SceneUI._animations then
		SceneUI._animations.preparePopup(frame)
	end

	-- Call init callback for custom setup
	if config.onInit then
		config.onInit(frame)
	end

	-- Wire close buttons
	if config.closeButtons then
		for _, buttonName in ipairs(config.closeButtons) do
			SceneUI.wireButton(frame, buttonName, function()
				if SceneUI._menuManager then
					SceneUI._menuManager.close(config.menuId)
				end
			end)
		end
	end

	-- Auto-detect close button if none specified
	if not config.closeButtons or #config.closeButtons == 0 then
		SceneUI.wireCloseButton(frame, function()
			if SceneUI._menuManager then
				SceneUI._menuManager.close(config.menuId)
			end
		end)
	end

	-- Register with MenuManager
	if SceneUI._menuManager then
		SceneUI._menuManager.registerMenu({
			id = config.menuId,
			frame = frame,
			layer = config.layer or SceneUI._menuManager.Layer.FLOATING_POPUP,
			onOpen = function()
				if config.onOpen then
					config.onOpen(frame)
				end
			end,
			onClose = function()
				if config.onClose then
					config.onClose(frame)
				end
			end,
		})

		-- Create API
		local api = SceneUI._menuManager.createAPI(config.menuId)

		return {
			frame = frame,
			open = api.open,
			close = api.close,
			toggle = api.toggle,
			isOpen = api.isOpen,
		}
	end

	-- Fallback if no MenuManager (manual visibility control)
	return {
		frame = frame,
		open = function() frame.Visible = true end,
		close = function() frame.Visible = false end,
		toggle = function() frame.Visible = not frame.Visible end,
		isOpen = function() return frame.Visible end,
	}
end

-- ============================================================================
-- SLOT/PRIZE SYSTEM HELPERS (for spin wheels, gacha, etc.)
-- ============================================================================

-- Initialize prize slots from configuration
-- @param root: Root frame containing slots
-- @param slots: Array of slot configs { path, name, chance, icon }
-- @param templates: Template paths { header = "HeaderTxT", value = "ValueTxT", icon = "SkateboardPH" }
function SceneUI.initPrizeSlots(root, slots, templates)
	templates = templates or {
		header = "HeaderTxT",
		value = "ValueTxT",
		icon = "SkateboardPH",
	}

	for _, slot in ipairs(slots) do
		local slotFrame = SceneUI.findByPath(root, slot.path)
		if slotFrame then
			-- Set header text
			if slot.name and templates.header then
				local header = slotFrame:FindFirstChild(templates.header, true)
				if header and header:IsA("TextLabel") then
					header.Text = slot.name
				end
			end

			-- Set value/chance text
			if slot.chance and templates.value then
				local value = slotFrame:FindFirstChild(templates.value, true)
				if value and value:IsA("TextLabel") then
					value.Text = string.format("%.1f%%", slot.chance)
				end
			end

			-- Set icon image
			if slot.icon and templates.icon then
				local icon = slotFrame:FindFirstChild(templates.icon, true)
				if icon and (icon:IsA("ImageLabel") or icon:IsA("ImageButton")) then
					icon.Image = slot.icon
				end
			end
		end
	end
end

-- ============================================================================
-- DEBUG
-- ============================================================================

-- Print the structure of a scene UI element
-- @param name: Name of the element, or instance directly
-- @param indent: Internal use for recursion
function SceneUI.debugPrint(nameOrInstance, indent)
	indent = indent or 0
	local prefix = string.rep("  ", indent)

	local instance
	if typeof(nameOrInstance) == "string" then
		instance = SceneUI.get(nameOrInstance)
		if not instance then
			print("[SceneUI] Element '" .. nameOrInstance .. "' not found")
			return
		end
	else
		instance = nameOrInstance
	end

	local info = instance.Name .. " [" .. instance.ClassName .. "]"

	-- Add relevant properties
	if instance:IsA("GuiObject") then
		info = info .. string.format(" Size(%s) Pos(%s)",
			tostring(instance.Size),
			tostring(instance.Position)
		)
	end

	print(prefix .. info)

	-- Recurse into children
	for _, child in ipairs(instance:GetChildren()) do
		SceneUI.debugPrint(child, indent + 1)
	end
end

return SceneUI
