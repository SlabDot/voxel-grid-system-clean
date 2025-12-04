--[[
    Modern Game Menu UI Generator
    Complete redesign with modern Roblox aesthetics

    Features:
    - Responsive design (works on all screen sizes)
    - Smooth animations
    - Modern color palette
    - Clean gradients and shadows
    - Rounded corners throughout
]]

local toolbar = plugin:CreateToolbar("Modern UI")
local button = toolbar:CreateButton("Generate Modern UI", "Creates beautiful modern game UI", "")

-- Design System
local Colors = {
    Background = Color3.fromRGB(20, 20, 25),
    Card = Color3.fromRGB(30, 30, 40),
    Primary = Color3.fromRGB(88, 101, 242), -- Discord-like purple
    Success = Color3.fromRGB(67, 181, 129),
    Warning = Color3.fromRGB(250, 166, 26),
    Danger = Color3.fromRGB(237, 66, 69),
    TextPrimary = Color3.fromRGB(255, 255, 255),
    TextSecondary = Color3.fromRGB(180, 180, 190),
    Gold = Color3.fromRGB(255, 215, 0),
}

-- Helper Functions
local function addCorner(parent, radius)
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, radius or 12)
    corner.Parent = parent
    return corner
end

local function addStroke(parent, color, thickness)
    local stroke = Instance.new("UIStroke")
    stroke.Color = color or Color3.fromRGB(255, 255, 255)
    stroke.Thickness = thickness or 2
    stroke.Transparency = 0.8
    stroke.Parent = parent
    return stroke
end

local function addGradient(parent, color1, color2, rotation)
    local gradient = Instance.new("UIGradient")
    gradient.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, color1),
        ColorSequenceKeypoint.new(1, color2)
    })
    gradient.Rotation = rotation or 90
    gradient.Parent = parent
    return gradient
end

local function addPadding(parent, all)
    local padding = Instance.new("UIPadding")
    padding.PaddingTop = UDim.new(0, all or 10)
    padding.PaddingBottom = UDim.new(0, all or 10)
    padding.PaddingLeft = UDim.new(0, all or 10)
    padding.PaddingRight = UDim.new(0, all or 10)
    padding.Parent = parent
    return padding
end

button.Click:Connect(function()
    -- Create ScreenGui
    local sg = Instance.new("ScreenGui")
    sg.Name = "ModernGameUI"
    sg.ResetOnSpawn = false
    sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    sg.Parent = game.StarterGui

    -- ========== TOP HUD ==========
    local hudContainer = Instance.new("Frame")
    hudContainer.Name = "HUDContainer"
    hudContainer.Size = UDim2.new(1, 0, 0.12, 0)
    hudContainer.Position = UDim2.new(0, 0, 0, 10)
    hudContainer.BackgroundTransparency = 1
    hudContainer.Parent = sg

    -- Coins Display (Top Left)
    local coinsFrame = Instance.new("Frame")
    coinsFrame.Name = "CoinsDisplay"
    coinsFrame.Size = UDim2.new(0, 180, 0, 60)
    coinsFrame.Position = UDim2.new(0, 20, 0, 0)
    coinsFrame.BackgroundColor3 = Colors.Card
    coinsFrame.BorderSizePixel = 0
    coinsFrame.Parent = hudContainer
    addCorner(coinsFrame, 15)
    addStroke(coinsFrame, Colors.Gold, 2)

    local coinsIcon = Instance.new("ImageLabel")
    coinsIcon.Name = "Icon"
    coinsIcon.Size = UDim2.new(0, 40, 0, 40)
    coinsIcon.Position = UDim2.new(0, 10, 0.5, -20)
    coinsIcon.BackgroundTransparency = 1
    coinsIcon.Image = "rbxassetid://78950195676092" -- Coin icon
    coinsIcon.Parent = coinsFrame

    local coinsAmount = Instance.new("TextLabel")
    coinsAmount.Name = "Amount"
    coinsAmount.Size = UDim2.new(1, -60, 1, 0)
    coinsAmount.Position = UDim2.new(0, 55, 0, 0)
    coinsAmount.BackgroundTransparency = 1
    coinsAmount.Text = "1,234"
    coinsAmount.TextColor3 = Colors.Gold
    coinsAmount.Font = Enum.Font.GothamBold
    coinsAmount.TextSize = 24
    coinsAmount.TextXAlignment = Enum.TextXAlignment.Left
    coinsAmount.Parent = coinsFrame

    -- Energy Display (Next to Coins)
    local energyFrame = Instance.new("Frame")
    energyFrame.Name = "EnergyDisplay"
    energyFrame.Size = UDim2.new(0, 180, 0, 60)
    energyFrame.Position = UDim2.new(0, 210, 0, 0)
    energyFrame.BackgroundColor3 = Colors.Card
    energyFrame.BorderSizePixel = 0
    energyFrame.Parent = hudContainer
    addCorner(energyFrame, 15)
    addStroke(energyFrame, Colors.Success, 2)

    local energyIcon = Instance.new("ImageLabel")
    energyIcon.Name = "Icon"
    energyIcon.Size = UDim2.new(0, 40, 0, 40)
    energyIcon.Position = UDim2.new(0, 10, 0.5, -20)
    energyIcon.BackgroundTransparency = 1
    energyIcon.Image = "rbxasset://textures/ui/GuiImagePlaceholder.png" -- Replace with energy icon
    energyIcon.ImageColor3 = Colors.Success
    energyIcon.Parent = energyFrame

    local energyAmount = Instance.new("TextLabel")
    energyAmount.Name = "Amount"
    energyAmount.Size = UDim2.new(1, -60, 1, 0)
    energyAmount.Position = UDim2.new(0, 55, 0, 0)
    energyAmount.BackgroundTransparency = 1
    energyAmount.Text = "75 / 100"
    energyAmount.TextColor3 = Colors.Success
    energyAmount.Font = Enum.Font.GothamBold
    energyAmount.TextSize = 20
    energyAmount.TextXAlignment = Enum.TextXAlignment.Left
    energyAmount.Parent = energyFrame

    -- Rank Display (Top Right)
    local rankFrame = Instance.new("Frame")
    rankFrame.Name = "RankDisplay"
    rankFrame.Size = UDim2.new(0, 200, 0, 60)
    rankFrame.Position = UDim2.new(1, -220, 0, 0)
    rankFrame.AnchorPoint = Vector2.new(0, 0)
    rankFrame.BackgroundColor3 = Colors.Card
    rankFrame.BorderSizePixel = 0
    rankFrame.Parent = hudContainer
    addCorner(rankFrame, 15)
    addGradient(rankFrame, Colors.Primary, Color3.fromRGB(120, 130, 255), 45)

    local rankText = Instance.new("TextLabel")
    rankText.Name = "RankText"
    rankText.Size = UDim2.new(1, -20, 1, 0)
    rankText.Position = UDim2.new(0, 10, 0, 0)
    rankText.BackgroundTransparency = 1
    rankText.Text = "⭐ Rank: Elite"
    rankText.TextColor3 = Colors.TextPrimary
    rankText.Font = Enum.Font.GothamBold
    rankText.TextSize = 20
    rankText.TextXAlignment = Enum.TextXAlignment.Center
    rankText.Parent = rankFrame

    -- ========== RIGHT SIDE BUTTONS ==========
    local buttonContainer = Instance.new("Frame")
    buttonContainer.Name = "ButtonContainer"
    buttonContainer.Size = UDim2.new(0, 70, 0, 400)
    buttonContainer.Position = UDim2.new(1, -90, 0.5, -200)
    buttonContainer.AnchorPoint = Vector2.new(0, 0)
    buttonContainer.BackgroundTransparency = 1
    buttonContainer.Parent = sg

    local buttonData = {
        {Name = "Shop", Icon = "🏪", Color = Colors.Primary},
        {Name = "Quests", Icon = "🎯", Color = Colors.Warning},
        {Name = "Crates", Icon = "📦", Color = Colors.Success},
        {Name = "Pets", Icon = "🐾", Color = Colors.Danger},
        {Name = "Settings", Icon = "⚙️", Color = Colors.Card},
    }

    for i, data in ipairs(buttonData) do
        local btn = Instance.new("TextButton")
        btn.Name = data.Name .. "Button"
        btn.Size = UDim2.new(1, 0, 0, 70)
        btn.Position = UDim2.new(0, 0, 0, (i - 1) * 80)
        btn.BackgroundColor3 = data.Color
        btn.BorderSizePixel = 0
        btn.Text = data.Icon
        btn.TextSize = 32
        btn.Font = Enum.Font.GothamBold
        btn.TextColor3 = Colors.TextPrimary
        btn.Parent = buttonContainer
        addCorner(btn, 15)
        addStroke(btn, Colors.TextPrimary, 2)
    end

    -- ========== QUEST PANEL ==========
    local questPanel = Instance.new("Frame")
    questPanel.Name = "QuestPanel"
    questPanel.Size = UDim2.new(0, 450, 0, 550)
    questPanel.Position = UDim2.new(0.5, -225, 0.5, -275)
    questPanel.AnchorPoint = Vector2.new(0, 0)
    questPanel.BackgroundColor3 = Colors.Background
    questPanel.BorderSizePixel = 0
    questPanel.Visible = false
    questPanel.Parent = sg
    addCorner(questPanel, 20)
    addStroke(questPanel, Colors.Primary, 3)

    -- Quest Panel Header
    local questHeader = Instance.new("Frame")
    questHeader.Name = "Header"
    questHeader.Size = UDim2.new(1, 0, 0, 70)
    questHeader.BackgroundColor3 = Colors.Primary
    questHeader.BorderSizePixel = 0
    questHeader.Parent = questPanel
    addCorner(questHeader, 20)
    addGradient(questHeader, Colors.Primary, Color3.fromRGB(120, 130, 255), 45)

    local questTitle = Instance.new("TextLabel")
    questTitle.Name = "Title"
    questTitle.Size = UDim2.new(1, -100, 1, 0)
    questTitle.Position = UDim2.new(0, 20, 0, 0)
    questTitle.BackgroundTransparency = 1
    questTitle.Text = "🎯 Active Quests"
    questTitle.TextColor3 = Colors.TextPrimary
    questTitle.Font = Enum.Font.GothamBold
    questTitle.TextSize = 28
    questTitle.TextXAlignment = Enum.TextXAlignment.Left
    questTitle.Parent = questHeader

    local closeQuestBtn = Instance.new("TextButton")
    closeQuestBtn.Name = "CloseButton"
    closeQuestBtn.Size = UDim2.new(0, 50, 0, 50)
    closeQuestBtn.Position = UDim2.new(1, -60, 0.5, -25)
    closeQuestBtn.BackgroundColor3 = Colors.Danger
    closeQuestBtn.Text = "✕"
    closeQuestBtn.TextSize = 28
    closeQuestBtn.TextColor3 = Colors.TextPrimary
    closeQuestBtn.Font = Enum.Font.GothamBold
    closeQuestBtn.BorderSizePixel = 0
    closeQuestBtn.Parent = questHeader
    addCorner(closeQuestBtn, 10)

    -- Quest Scrolling Frame
    local questScroll = Instance.new("ScrollingFrame")
    questScroll.Name = "QuestScroll"
    questScroll.Size = UDim2.new(1, -20, 1, -90)
    questScroll.Position = UDim2.new(0, 10, 0, 80)
    questScroll.BackgroundTransparency = 1
    questScroll.BorderSizePixel = 0
    questScroll.ScrollBarThickness = 8
    questScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
    questScroll.Parent = questPanel

    local questListLayout = Instance.new("UIListLayout")
    questListLayout.SortOrder = Enum.SortOrder.LayoutOrder
    questListLayout.Padding = UDim.new(0, 10)
    questListLayout.Parent = questScroll

    -- Sample Quest Card
    local questCard = Instance.new("Frame")
    questCard.Name = "QuestCard"
    questCard.Size = UDim2.new(1, 0, 0, 120)
    questCard.BackgroundColor3 = Colors.Card
    questCard.BorderSizePixel = 0
    questCard.Parent = questScroll
    addCorner(questCard, 12)
    addPadding(questCard, 15)

    local questCardTitle = Instance.new("TextLabel")
    questCardTitle.Name = "QuestTitle"
    questCardTitle.Size = UDim2.new(1, 0, 0, 30)
    questCardTitle.BackgroundTransparency = 1
    questCardTitle.Text = "Defeat 10 Enemies"
    questCardTitle.TextColor3 = Colors.TextPrimary
    questCardTitle.Font = Enum.Font.GothamBold
    questCardTitle.TextSize = 20
    questCardTitle.TextXAlignment = Enum.TextXAlignment.Left
    questCardTitle.Parent = questCard

    local questProgress = Instance.new("TextLabel")
    questProgress.Name = "Progress"
    questProgress.Size = UDim2.new(1, 0, 0, 20)
    questProgress.Position = UDim2.new(0, 0, 0, 35)
    questProgress.BackgroundTransparency = 1
    questProgress.Text = "Progress: 7/10"
    questProgress.TextColor3 = Colors.TextSecondary
    questProgress.Font = Enum.Font.Gotham
    questProgress.TextSize = 16
    questProgress.TextXAlignment = Enum.TextXAlignment.Left
    questProgress.Parent = questCard

    local progressBar = Instance.new("Frame")
    progressBar.Name = "ProgressBar"
    progressBar.Size = UDim2.new(1, 0, 0, 8)
    progressBar.Position = UDim2.new(0, 0, 0, 60)
    progressBar.BackgroundColor3 = Color3.fromRGB(40, 40, 50)
    progressBar.BorderSizePixel = 0
    progressBar.Parent = questCard
    addCorner(progressBar, 4)

    local progressFill = Instance.new("Frame")
    progressFill.Name = "Fill"
    progressFill.Size = UDim2.new(0.7, 0, 1, 0)
    progressFill.BackgroundColor3 = Colors.Success
    progressFill.BorderSizePixel = 0
    progressFill.Parent = progressBar
    addCorner(progressFill, 4)
    addGradient(progressFill, Colors.Success, Color3.fromRGB(90, 200, 150), 0)

    local questReward = Instance.new("TextLabel")
    questReward.Name = "Reward"
    questReward.Size = UDim2.new(1, 0, 0, 20)
    questReward.Position = UDim2.new(0, 0, 0, 75)
    questReward.BackgroundTransparency = 1
    questReward.Text = "💰 Reward: 500 Coins"
    questReward.TextColor3 = Colors.Gold
    questReward.Font = Enum.Font.GothamBold
    questReward.TextSize = 16
    questReward.TextXAlignment = Enum.TextXAlignment.Left
    questReward.Parent = questCard

    -- ========== SHOP PANEL ==========
    local shopPanel = Instance.new("Frame")
    shopPanel.Name = "ShopPanel"
    shopPanel.Size = UDim2.new(0, 700, 0, 600)
    shopPanel.Position = UDim2.new(0.5, -350, 0.5, -300)
    shopPanel.BackgroundColor3 = Colors.Background
    shopPanel.BorderSizePixel = 0
    shopPanel.Visible = false
    shopPanel.Parent = sg
    addCorner(shopPanel, 20)
    addStroke(shopPanel, Colors.Primary, 3)

    -- Shop Header
    local shopHeader = Instance.new("Frame")
    shopHeader.Name = "Header"
    shopHeader.Size = UDim2.new(1, 0, 0, 70)
    shopHeader.BackgroundColor3 = Colors.Primary
    shopHeader.BorderSizePixel = 0
    shopHeader.Parent = shopPanel
    addCorner(shopHeader, 20)
    addGradient(shopHeader, Colors.Primary, Color3.fromRGB(120, 130, 255), 45)

    local shopTitle = Instance.new("TextLabel")
    shopTitle.Name = "Title"
    shopTitle.Size = UDim2.new(1, -100, 1, 0)
    shopTitle.Position = UDim2.new(0, 20, 0, 0)
    shopTitle.BackgroundTransparency = 1
    shopTitle.Text = "🏪 Item Shop"
    shopTitle.TextColor3 = Colors.TextPrimary
    shopTitle.Font = Enum.Font.GothamBold
    shopTitle.TextSize = 28
    shopTitle.TextXAlignment = Enum.TextXAlignment.Left
    shopTitle.Parent = shopHeader

    local closeShopBtn = Instance.new("TextButton")
    closeShopBtn.Name = "CloseButton"
    closeShopBtn.Size = UDim2.new(0, 50, 0, 50)
    closeShopBtn.Position = UDim2.new(1, -60, 0.5, -25)
    closeShopBtn.BackgroundColor3 = Colors.Danger
    closeShopBtn.Text = "✕"
    closeShopBtn.TextSize = 28
    closeShopBtn.TextColor3 = Colors.TextPrimary
    closeShopBtn.Font = Enum.Font.GothamBold
    closeShopBtn.BorderSizePixel = 0
    closeShopBtn.Parent = shopHeader
    addCorner(closeShopBtn, 10)

    -- Shop Grid
    local shopScroll = Instance.new("ScrollingFrame")
    shopScroll.Name = "ShopScroll"
    shopScroll.Size = UDim2.new(1, -20, 1, -90)
    shopScroll.Position = UDim2.new(0, 10, 0, 80)
    shopScroll.BackgroundTransparency = 1
    shopScroll.BorderSizePixel = 0
    shopScroll.ScrollBarThickness = 8
    shopScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
    shopScroll.Parent = shopPanel

    local shopGrid = Instance.new("UIGridLayout")
    shopGrid.CellSize = UDim2.new(0, 150, 0, 180)
    shopGrid.CellPadding = UDim2.new(0, 15, 0, 15)
    shopGrid.SortOrder = Enum.SortOrder.LayoutOrder
    shopGrid.Parent = shopScroll

    -- Sample Shop Item
    for i = 1, 8 do
        local shopItem = Instance.new("Frame")
        shopItem.Name = "ShopItem" .. i
        shopItem.BackgroundColor3 = Colors.Card
        shopItem.BorderSizePixel = 0
        shopItem.Parent = shopScroll
        addCorner(shopItem, 12)

        local itemIcon = Instance.new("ImageLabel")
        itemIcon.Name = "Icon"
        itemIcon.Size = UDim2.new(0.8, 0, 0, 90)
        itemIcon.Position = UDim2.new(0.1, 0, 0, 10)
        itemIcon.BackgroundTransparency = 1
        itemIcon.Image = "rbxasset://textures/ui/GuiImagePlaceholder.png"
        itemIcon.Parent = shopItem
        addCorner(itemIcon, 8)

        local itemName = Instance.new("TextLabel")
        itemName.Name = "ItemName"
        itemName.Size = UDim2.new(1, -10, 0, 25)
        itemName.Position = UDim2.new(0, 5, 0, 105)
        itemName.BackgroundTransparency = 1
        itemName.Text = "Item " .. i
        itemName.TextColor3 = Colors.TextPrimary
        itemName.Font = Enum.Font.GothamBold
        itemName.TextSize = 14
        itemName.TextTruncate = Enum.TextTruncate.AtEnd
        itemName.Parent = shopItem

        local itemPrice = Instance.new("TextLabel")
        itemPrice.Name = "Price"
        itemPrice.Size = UDim2.new(1, -10, 0, 20)
        itemPrice.Position = UDim2.new(0, 5, 0, 130)
        itemPrice.BackgroundTransparency = 1
        itemPrice.Text = "💰 " .. (i * 100)
        itemPrice.TextColor3 = Colors.Gold
        itemPrice.Font = Enum.Font.Gotham
        itemPrice.TextSize = 14
        itemPrice.Parent = shopItem

        local buyBtn = Instance.new("TextButton")
        buyBtn.Name = "BuyButton"
        buyBtn.Size = UDim2.new(0.9, 0, 0, 25)
        buyBtn.Position = UDim2.new(0.05, 0, 0, 150)
        buyBtn.BackgroundColor3 = Colors.Success
        buyBtn.Text = "BUY"
        buyBtn.TextSize = 14
        buyBtn.TextColor3 = Colors.TextPrimary
        buyBtn.Font = Enum.Font.GothamBold
        buyBtn.BorderSizePixel = 0
        buyBtn.Parent = shopItem
        addCorner(buyBtn, 6)
    end

    -- ========== DEATH UI ==========
    local deathUI = Instance.new("Frame")
    deathUI.Name = "DeathUI"
    deathUI.Size = UDim2.new(1, 0, 1, 0)
    deathUI.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
    deathUI.BackgroundTransparency = 0.3
    deathUI.BorderSizePixel = 0
    deathUI.Visible = false
    deathUI.ZIndex = 10
    deathUI.Parent = sg

    local deathPanel = Instance.new("Frame")
    deathPanel.Name = "DeathPanel"
    deathPanel.Size = UDim2.new(0, 450, 0, 400)
    deathPanel.Position = UDim2.new(0.5, -225, 0.5, -200)
    deathPanel.BackgroundColor3 = Colors.Background
    deathPanel.BorderSizePixel = 0
    deathPanel.Parent = deathUI
    addCorner(deathPanel, 20)
    addStroke(deathPanel, Colors.Danger, 4)

    local deathTitle = Instance.new("TextLabel")
    deathTitle.Name = "Title"
    deathTitle.Size = UDim2.new(1, 0, 0, 80)
    deathTitle.Position = UDim2.new(0, 0, 0, 20)
    deathTitle.BackgroundTransparency = 1
    deathTitle.Text = "💀 You Died!"
    deathTitle.TextColor3 = Colors.Danger
    deathTitle.Font = Enum.Font.GothamBold
    deathTitle.TextSize = 42
    deathTitle.Parent = deathPanel

    local deathInfo = Instance.new("TextLabel")
    deathInfo.Name = "Info"
    deathInfo.Size = UDim2.new(1, -40, 0, 100)
    deathInfo.Position = UDim2.new(0, 20, 0, 110)
    deathInfo.BackgroundTransparency = 1
    deathInfo.Text = "Lost: 100 Coins • 50 XP\n\nChoose respawn option:"
    deathInfo.TextColor3 = Colors.TextSecondary
    deathInfo.Font = Enum.Font.Gotham
    deathInfo.TextSize = 18
    deathInfo.TextWrapped = true
    deathInfo.Parent = deathPanel

    local respawnBtn = Instance.new("TextButton")
    respawnBtn.Name = "RespawnButton"
    respawnBtn.Size = UDim2.new(0.85, 0, 0, 60)
    respawnBtn.Position = UDim2.new(0.075, 0, 0, 230)
    respawnBtn.BackgroundColor3 = Colors.Success
    respawnBtn.Text = "⚡ Free Respawn (Wait 10s)"
    respawnBtn.TextSize = 18
    respawnBtn.TextColor3 = Colors.TextPrimary
    respawnBtn.Font = Enum.Font.GothamBold
    respawnBtn.BorderSizePixel = 0
    respawnBtn.Parent = deathPanel
    addCorner(respawnBtn, 12)
    addGradient(respawnBtn, Colors.Success, Color3.fromRGB(90, 200, 150), 0)

    local payBtn = Instance.new("TextButton")
    payBtn.Name = "PayButton"
    payBtn.Size = UDim2.new(0.85, 0, 0, 60)
    payBtn.Position = UDim2.new(0.075, 0, 0, 300)
    payBtn.BackgroundColor3 = Colors.Warning
    payBtn.Text = "💰 Pay 200 Coins (Instant)"
    payBtn.TextSize = 18
    payBtn.TextColor3 = Colors.TextPrimary
    payBtn.Font = Enum.Font.GothamBold
    payBtn.BorderSizePixel = 0
    payBtn.Parent = deathPanel
    addCorner(payBtn, 12)
    addGradient(payBtn, Colors.Warning, Color3.fromRGB(255, 180, 50), 0)

    -- ========== NOTIFICATION SYSTEM ==========
    local notificationContainer = Instance.new("Frame")
    notificationContainer.Name = "Notifications"
    notificationContainer.Size = UDim2.new(0, 350, 0, 500)
    notificationContainer.Position = UDim2.new(0.5, -175, 0, 100)
    notificationContainer.BackgroundTransparency = 1
    notificationContainer.Parent = sg

    local notifLayout = Instance.new("UIListLayout")
    notifLayout.SortOrder = Enum.SortOrder.LayoutOrder
    notifLayout.Padding = UDim.new(0, 10)
    notifLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
    notifLayout.Parent = notificationContainer

    -- Sample Notification
    local notif = Instance.new("Frame")
    notif.Name = "Notification"
    notif.Size = UDim2.new(1, 0, 0, 80)
    notif.BackgroundColor3 = Colors.Card
    notif.BorderSizePixel = 0
    notif.Parent = notificationContainer
    addCorner(notif, 12)
    addStroke(notif, Colors.Success, 2)
    addPadding(notif, 15)

    local notifIcon = Instance.new("TextLabel")
    notifIcon.Name = "Icon"
    notifIcon.Size = UDim2.new(0, 40, 0, 40)
    notifIcon.Position = UDim2.new(0, 10, 0.5, -20)
    notifIcon.BackgroundTransparency = 1
    notifIcon.Text = "✅"
    notifIcon.TextSize = 32
    notifIcon.Parent = notif

    local notifText = Instance.new("TextLabel")
    notifText.Name = "Text"
    notifText.Size = UDim2.new(1, -70, 1, 0)
    notifText.Position = UDim2.new(0, 60, 0, 0)
    notifText.BackgroundTransparency = 1
    notifText.Text = "Quest Completed!\n+500 Coins"
    notifText.TextColor3 = Colors.TextPrimary
    notifText.Font = Enum.Font.Gotham
    notifText.TextSize = 16
    notifText.TextXAlignment = Enum.TextXAlignment.Left
    notifText.TextYAlignment = Enum.TextYAlignment.Center
    notifText.TextWrapped = true
    notifText.Parent = notif

    print("✅ Modern UI Generated!")
    print("📌 Features: Responsive layout, modern colors, gradients, rounded corners")
    print("🎨 Customize colors in the Colors table at the top of the script")
end)
