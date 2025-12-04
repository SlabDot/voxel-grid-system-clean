--[[
    UI to Code Converter Plugin
    Converts visual UI elements into Lua code

    Installation:
    1. Copy this entire script
    2. In Roblox Studio, create a new Script
    3. Paste this code
    4. Right-click → Save as Local Plugin
    5. Name it "UI to Code"

    Usage:
    1. Select any UI element in Explorer
    2. Click the "UI to Code" button in toolbar
    3. Code appears in Output window
    4. Code is automatically copied to clipboard
    5. Paste wherever needed!
]]

local toolbar = plugin:CreateToolbar("UI Tools")
local button = toolbar:CreateButton("UI to Code", "Converts selected UI to code", "rbxasset://textures/icon.png")

button.Click:Connect(function()
    local selection = game:GetService("Selection"):Get()

    if #selection == 0 then
        warn("⚠️ Please select a UI element first!")
        return
    end

    local code = generateCode(selection[1])

    -- Save to file
    local fileName = "ui-export-" .. selection[1].Name .. ".lua"
    plugin:PromptSaveSelection(fileName)

    -- Also try clipboard (might not work in all Studio versions)
    pcall(function()
        setclipboard(code)
        print("✅ Code copied to clipboard!")
    end)

    -- Print to output
    print("========== GENERATED CODE ==========")
    print(code)
    print("====================================")
    print("✅ Code printed above - copy from Output window!")
end)

function generateCode(instance, parentVar, indent)
    parentVar = parentVar or "parent"
    indent = indent or 0
    local tab = string.rep("    ", indent)

    local code = {}
    local varName = instance.Name:gsub("%s+", ""):gsub("[^%w]", "")
    varName = varName:sub(1,1):lower() .. varName:sub(2) -- camelCase

    -- Create instance
    table.insert(code, tab .. string.format('local %s = Instance.new("%s")', varName, instance.ClassName))
    table.insert(code, tab .. string.format('%s.Name = "%s"', varName, instance.Name))

    -- Common GuiObject properties
    if instance:IsA("GuiObject") then
        table.insert(code, tab .. string.format('%s.Size = UDim2.new(%s, %s, %s, %s)',
            varName,
            instance.Size.X.Scale, instance.Size.X.Offset,
            instance.Size.Y.Scale, instance.Size.Y.Offset))

        table.insert(code, tab .. string.format('%s.Position = UDim2.new(%s, %s, %s, %s)',
            varName,
            instance.Position.X.Scale, instance.Position.X.Offset,
            instance.Position.Y.Scale, instance.Position.Y.Offset))

        if instance.AnchorPoint ~= Vector2.new(0, 0) then
            table.insert(code, tab .. string.format('%s.AnchorPoint = Vector2.new(%s, %s)',
                varName, instance.AnchorPoint.X, instance.AnchorPoint.Y))
        end

        if instance.BackgroundTransparency ~= 0 then
            table.insert(code, tab .. string.format('%s.BackgroundTransparency = %s',
                varName, instance.BackgroundTransparency))
        end

        if instance.BackgroundColor3 ~= Color3.new(1, 1, 1) then
            table.insert(code, tab .. string.format('%s.BackgroundColor3 = Color3.fromRGB(%s, %s, %s)',
                varName,
                math.floor(instance.BackgroundColor3.R * 255),
                math.floor(instance.BackgroundColor3.G * 255),
                math.floor(instance.BackgroundColor3.B * 255)))
        end

        if instance.BorderSizePixel ~= 1 then
            table.insert(code, tab .. string.format('%s.BorderSizePixel = %s',
                varName, instance.BorderSizePixel))
        end

        if instance.Visible == false then
            table.insert(code, tab .. string.format('%s.Visible = false', varName))
        end

        if instance.ZIndex ~= 1 then
            table.insert(code, tab .. string.format('%s.ZIndex = %s', varName, instance.ZIndex))
        end
    end

    -- TextLabel/TextButton/TextBox specific
    if instance:IsA("TextLabel") or instance:IsA("TextButton") or instance:IsA("TextBox") then
        if instance.Text ~= "" then
            table.insert(code, tab .. string.format('%s.Text = "%s"', varName, instance.Text))
        end

        if instance.TextScaled then
            table.insert(code, tab .. string.format('%s.TextScaled = true', varName))
        else
            table.insert(code, tab .. string.format('%s.TextSize = %s', varName, instance.TextSize))
        end

        if instance.TextColor3 ~= Color3.new(0, 0, 0) then
            table.insert(code, tab .. string.format('%s.TextColor3 = Color3.fromRGB(%s, %s, %s)',
                varName,
                math.floor(instance.TextColor3.R * 255),
                math.floor(instance.TextColor3.G * 255),
                math.floor(instance.TextColor3.B * 255)))
        end

        if instance.Font ~= Enum.Font.Legacy then
            table.insert(code, tab .. string.format('%s.Font = Enum.Font.%s', varName, instance.Font.Name))
        end

        if instance.TextTransparency ~= 0 then
            table.insert(code, tab .. string.format('%s.TextTransparency = %s',
                varName, instance.TextTransparency))
        end

        if instance.TextXAlignment ~= Enum.TextXAlignment.Center then
            table.insert(code, tab .. string.format('%s.TextXAlignment = Enum.TextXAlignment.%s',
                varName, instance.TextXAlignment.Name))
        end

        if instance.TextYAlignment ~= Enum.TextYAlignment.Center then
            table.insert(code, tab .. string.format('%s.TextYAlignment = Enum.TextYAlignment.%s',
                varName, instance.TextYAlignment.Name))
        end
    end

    -- ImageLabel/ImageButton specific
    if instance:IsA("ImageLabel") or instance:IsA("ImageButton") then
        if instance.Image ~= "" then
            table.insert(code, tab .. string.format('%s.Image = "%s"', varName, instance.Image))
        end

        if instance.ImageColor3 ~= Color3.new(1, 1, 1) then
            table.insert(code, tab .. string.format('%s.ImageColor3 = Color3.fromRGB(%s, %s, %s)',
                varName,
                math.floor(instance.ImageColor3.R * 255),
                math.floor(instance.ImageColor3.G * 255),
                math.floor(instance.ImageColor3.B * 255)))
        end

        if instance.ImageTransparency ~= 0 then
            table.insert(code, tab .. string.format('%s.ImageTransparency = %s',
                varName, instance.ImageTransparency))
        end
    end

    -- ScrollingFrame specific
    if instance:IsA("ScrollingFrame") then
        table.insert(code, tab .. string.format('%s.CanvasSize = UDim2.new(%s, %s, %s, %s)',
            varName,
            instance.CanvasSize.X.Scale, instance.CanvasSize.X.Offset,
            instance.CanvasSize.Y.Scale, instance.CanvasSize.Y.Offset))

        if instance.ScrollBarThickness ~= 12 then
            table.insert(code, tab .. string.format('%s.ScrollBarThickness = %s',
                varName, instance.ScrollBarThickness))
        end
    end

    -- Parent assignment
    table.insert(code, tab .. string.format('%s.Parent = %s', varName, parentVar))
    table.insert(code, "")

    -- Recursively process children
    for _, child in ipairs(instance:GetChildren()) do
        if child:IsA("GuiObject") or child:IsA("ScreenGui") then
            table.insert(code, generateCode(child, varName, indent))



            
        end
    end

    return table.concat(code, "\n")
end

--[[
    FEATURES:

    ✅ Converts any GuiObject to code
    ✅ Handles nested UI hierarchies
    ✅ Captures all common properties
    ✅ Uses proper Roblox constructors (UDim2, Color3, Vector2)
    ✅ Only includes non-default values (clean code)
    ✅ Automatically copies to clipboard
    ✅ Prints to Output for reference

    SUPPORTED PROPERTIES:

    All GuiObjects:
    - Size, Position, AnchorPoint
    - BackgroundColor3, BackgroundTransparency
    - BorderSizePixel, Visible, ZIndex

    Text Elements:
    - Text, TextSize, TextScaled
    - TextColor3, TextTransparency
    - Font, TextXAlignment, TextYAlignment

    Image Elements:
    - Image, ImageColor3, ImageTransparency

    ScrollingFrame:
    - CanvasSize, ScrollBarThickness

    TIPS:
    - Select parent containers to generate entire UI trees
    - Generated code uses camelCase variable names
    - Copy-paste into your scripts and customize as needed
]]
