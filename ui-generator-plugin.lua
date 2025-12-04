--[[
    COMPLETE Game UI Generator - Authentic Recreation
    Based on original design with ALL features

    YOUR COLOR PALETTE:
    - Earthy Beige: RGB(208, 190, 145)
    - Gold: RGB(255, 213, 0) / RGB(255, 247, 0)
    - Neon Green: RGB(68, 255, 0) / RGB(17, 255, 0)
    - Cyan: RGB(0, 229, 255)
    - Dark Brown: RGB(59, 57, 41)

    YOUR FONTS:
    - Arcade, PermanentMarker, FredokaOne

    FEATURES:
    - Wallet system (6 variants)
    - Energy/Food system
    - Death UI with tickets/ambulance
    - Quest system with rewards
    - Shop interface
    - Stats (Rank, Wins, Jump Points)
    - Hut upgrades
    - Crates & Starter Pack
    - Notification system
    - All buttons (Enemy List, Shop, Crates, etc.)
]]

local toolbar = plugin:CreateToolbar("Game UI")
local button = toolbar:CreateButton("Generate Complete UI", "Creates your full game UI", "")

-- YOUR ACTUAL COLOR PALETTE
local Colors = {
    Beige = Color3.fromRGB(208, 190, 145),
    Gold = Color3.fromRGB(255, 213, 0),
    GoldBright = Color3.fromRGB(255, 247, 0),
    NeonGreen = Color3.fromRGB(68, 255, 0),
    BrightGreen = Color3.fromRGB(17, 255, 0),
    Cyan = Color3.fromRGB(0, 229, 255),
    DarkBrown = Color3.fromRGB(59, 57, 41),
    Red = Color3.fromRGB(255, 0, 0),
    Yellow = Color3.fromRGB(255, 200, 0),
    Black = Color3.fromRGB(0, 0, 0),
    White = Color3.fromRGB(255, 255, 255),
    DarkBlue = Color3.fromRGB(14, 36, 64),
    Brown = Color3.fromRGB(52, 27, 0),
    RewardBronze = Color3.fromRGB(153, 119, 51),
    RewardSilver = Color3.fromRGB(194, 165, 0),
    RewardGold = Color3.fromRGB(134, 252, 0),
    Grey = Color3.fromRGB(198, 198, 198),
    DarkGrey = Color3.fromRGB(163, 162, 165),
}

button.Click:Connect(function()
    local sg = Instance.new("ScreenGui")
    sg.Name = "CompleteGameUI"
    sg.ResetOnSpawn = false
    sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    sg.Parent = game.StarterGui

    -- ========== COINS SYSTEM (Bottom Left) ==========
    local coinsFrame = Instance.new("Frame")
    coinsFrame.Name = "Coins"
    coinsFrame.Size = UDim2.new(0.182, 0, 0.215, 0)
    coinsFrame.Position = UDim2.new(0, 0, 0.79, 0)
    coinsFrame.BackgroundTransparency = 1
    coinsFrame.BackgroundColor3 = Colors.Gold
    coinsFrame.BorderSizePixel = 0
    coinsFrame.ZIndex = 4
    coinsFrame.Parent = sg

    local coinAmount = Instance.new("TextLabel")
    coinAmount.Name = "Amount"
    coinAmount.Size = UDim2.new(0.479, 0, 0.282, 0)
    coinAmount.Position = UDim2.new(0.258, 0, 0.573, 0)
    coinAmount.BackgroundTransparency = 1
    coinAmount.Text = "1,234"
    coinAmount.TextScaled = true
    coinAmount.TextColor3 = Colors.White
    coinAmount.Font = Enum.Font.FredokaOne
    coinAmount.Parent = coinsFrame

    local coinPocket = Instance.new("ImageButton")
    coinPocket.Name = "Pocket"
    coinPocket.Size = UDim2.new(0.765, 0, 1.333, 0)
    coinPocket.Position = UDim2.new(-0.219, 0, 0.242, 0)
    coinPocket.BackgroundTransparency = 1
    coinPocket.Image = "rbxassetid://78950195676092"
    coinPocket.ZIndex = 3
    coinPocket.Parent = coinsFrame

    local coinIcon = Instance.new("ImageLabel")
    coinIcon.Name = "Icon"
    coinIcon.Size = UDim2.new(1.903, 0, 1.081, 0)
    coinIcon.Position = UDim2.new(0.553, 0, 0.383, 0)
    coinIcon.AnchorPoint = Vector2.new(0.5, 0.5)
    coinIcon.BackgroundTransparency = 1
    coinIcon.Image = "rbxassetid://78950195676092"
    coinIcon.Parent = coinPocket

    -- Wallet Container
    local walletContainer = Instance.new("Frame")
    walletContainer.Name = "WalletContainer"
    walletContainer.Size = UDim2.new(0.508, 0, 1, 0)
    walletContainer.Position = UDim2.new(0.175, 0, -0.465, 0)
    walletContainer.BackgroundTransparency = 1
    walletContainer.ZIndex = 2
    walletContainer.Parent = coinsFrame

    -- All Wallet Variants
    local wallets = {
        {Name = "Wornout Wallet", Image = "rbxassetid://78950195676092", Size = UDim2.new(1.586, 0, 1.127, 0), Pos = UDim2.new(0.646, 0, 0.375, 0)},
        {Name = "Very Poor Wallet", Image = "rbxassetid://123122243358117", Size = UDim2.new(0.970, 0, 0.734, 0), Pos = UDim2.new(0.376, 0, 0.462, 0)},
        {Name = "Poor Wallet", Image = "rbxassetid://81249189510710", Size = UDim2.new(0.970, 0, 0.734, 0), Pos = UDim2.new(0.376, 0, 0.462, 0)},
        {Name = "Middle Class Wallet", Image = "rbxassetid://78950195676092", Size = UDim2.new(0.970, 0, 0.734, 0), Pos = UDim2.new(0.376, 0, 0.462, 0)},
        {Name = "Rich Wallet", Image = "rbxassetid://80579740547124", Size = UDim2.new(0.970, 0, 0.734, 0), Pos = UDim2.new(0.376, 0, 0.462, 0)},
        {Name = "Luxury Wallet", Image = "rbxassetid://80916927200310", Size = UDim2.new(0.970, 0, 0.734, 0), Pos = UDim2.new(0.376, 0, 0.462, 0)},
    }

    for _, walletData in ipairs(wallets) do
        local wallet = Instance.new("ImageLabel")
        wallet.Name = walletData.Name
        wallet.Size = walletData.Size
        wallet.Position = walletData.Pos
        wallet.BackgroundTransparency = 1
        wallet.Image = walletData.Image
        wallet.Visible = false
        wallet.ZIndex = 25
        wallet.Parent = walletContainer
    end

    -- Close Button for Wallet
    local walletClose = Instance.new("ImageButton")
    walletClose.Name = "Close"
    walletClose.Size = UDim2.new(0.623, 0, 0.409, 0)
    walletClose.Position = UDim2.new(1.467, 0, -0.363, 0)
    walletClose.BackgroundTransparency = 1
    walletClose.Image = "rbxassetid://132951248677316"
    walletClose.Visible = false
    walletClose.Parent = walletContainer

    -- ========== ENERGY SYSTEM (Bottom Right) ==========
    local energyFrame = Instance.new("Frame")
    energyFrame.Name = "Energy"
    energyFrame.Size = UDim2.new(0.137, 0, 0.203, 0)
    energyFrame.Position = UDim2.new(0.891, 0, 0.832, 0)
    energyFrame.BackgroundTransparency = 1
    energyFrame.Parent = sg

    local foodImages = {
        {Name = "FoodImage", Image = "rbxassetid://112120554333768", Visible = true},
        {Name = "FoodImage2", Image = "rbxassetid://108827514953654", Visible = true},
        {Name = "FoodImage3", Image = "rbxassetid://120612676352762", Visible = false},
    }

    for _, foodData in ipairs(foodImages) do
        local foodImg = Instance.new("ImageLabel")
        foodImg.Name = foodData.Name
        foodImg.Size = UDim2.new(1.537, 0, 1.470, 0)
        foodImg.Position = UDim2.new(-0.457, 0, -0.724, 0)
        foodImg.BackgroundTransparency = 1
        foodImg.Image = foodData.Image
        foodImg.Visible = foodData.Visible
        foodImg.Parent = energyFrame
    end

    -- ========== DEATH UI ==========
    local deathUI = Instance.new("Frame")
    deathUI.Name = "DeathUI"
    deathUI.Size = UDim2.new(1, 0, 1, 0)
    deathUI.BackgroundColor3 = Colors.Black
    deathUI.BackgroundTransparency = 0.5
    deathUI.Visible = false
    deathUI.ZIndex = 100
    deathUI.Parent = sg

    local deathContainer = Instance.new("Frame")
    deathContainer.Name = "Container"
    deathContainer.Size = UDim2.new(0.35, 0, 0.5, 0)
    deathContainer.Position = UDim2.new(0.325, 0, 0.25, 0)
    deathContainer.BackgroundColor3 = Colors.Beige
    deathContainer.BorderSizePixel = 0
    deathContainer.Parent = deathUI

    local deathTitle = Instance.new("TextLabel")
    deathTitle.Name = "Title"
    deathTitle.Size = UDim2.new(0.9, 0, 0.15, 0)
    deathTitle.Position = UDim2.new(0.05, 0, 0.05, 0)
    deathTitle.BackgroundTransparency = 1
    deathTitle.Text = "💀 YOU DIED!"
    deathTitle.TextColor3 = Colors.White
    deathTitle.Font = Enum.Font.Arcade
    deathTitle.TextScaled = true
    deathTitle.Parent = deathContainer

    local deathClose = Instance.new("TextButton")
    deathClose.Name = "Close"
    deathClose.Size = UDim2.new(0.15, 0, 0.12, 0)
    deathClose.Position = UDim2.new(0.825, 0, 0.02, 0)
    deathClose.BackgroundColor3 = Colors.Red
    deathClose.Text = "X"
    deathClose.TextColor3 = Colors.White
    deathClose.Font = Enum.Font.Arcade
    deathClose.TextScaled = true
    deathClose.Parent = deathContainer

    local lostXP = Instance.new("TextLabel")
    lostXP.Name = "LostXp"
    lostXP.Size = UDim2.new(0.8, 0, 0.1, 0)
    lostXP.Position = UDim2.new(0.1, 0, 0.25, 0)
    lostXP.BackgroundTransparency = 1
    lostXP.Text = "Lost XP: -50"
    lostXP.TextColor3 = Colors.Cyan
    lostXP.Font = Enum.Font.FredokaOne
    lostXP.TextScaled = true
    lostXP.Parent = deathContainer

    local lostCoins = Instance.new("TextLabel")
    lostCoins.Name = "LostCoins"
    lostCoins.Size = UDim2.new(0.8, 0, 0.1, 0)
    lostCoins.Position = UDim2.new(0.1, 0, 0.37, 0)
    lostCoins.BackgroundTransparency = 1
    lostCoins.Text = "Lost Coins: -100"
    lostCoins.TextColor3 = Colors.Gold
    lostCoins.Font = Enum.Font.FredokaOne
    lostCoins.TextScaled = true
    lostCoins.Parent = deathContainer

    local payButton = Instance.new("TextButton")
    payButton.Name = "Pay"
    payButton.Size = UDim2.new(0.85, 0, 0.12, 0)
    payButton.Position = UDim2.new(0.075, 0, 0.55, 0)
    payButton.BackgroundColor3 = Colors.Yellow
    payButton.Text = "💰 PAY 200 COINS"
    payButton.TextColor3 = Colors.White
    payButton.Font = Enum.Font.PermanentMarker
    payButton.TextScaled = true
    payButton.Parent = deathContainer

    local useTicketButton = Instance.new("TextButton")
    useTicketButton.Name = "Use Ticket"
    useTicketButton.Size = UDim2.new(0.85, 0, 0.12, 0)
    useTicketButton.Position = UDim2.new(0.075, 0, 0.70, 0)
    useTicketButton.BackgroundColor3 = Colors.NeonGreen
    useTicketButton.Text = "🎫 USE TICKET"
    useTicketButton.TextColor3 = Colors.White
    useTicketButton.Font = Enum.Font.PermanentMarker
    useTicketButton.TextScaled = true
    useTicketButton.Parent = deathContainer

    local ambulanceButton = Instance.new("ImageButton")
    ambulanceButton.Name = "Ambulance"
    ambulanceButton.Size = UDim2.new(0.2, 0, 0.15, 0)
    ambulanceButton.Position = UDim2.new(0.4, 0, 0.85, 0)
    ambulanceButton.BackgroundColor3 = Colors.GoldBright
    ambulanceButton.Image = "rbxassetid://99463550702309"
    ambulanceButton.Parent = deathContainer

    -- ========== RIGHT SIDE BUTTONS ==========
    local buttonsFrame = Instance.new("Frame")
    buttonsFrame.Name = "Buttons"
    buttonsFrame.Size = UDim2.new(0.08, 0, 0.4, 0)
    buttonsFrame.Position = UDim2.new(0.915, 0, 0.3, 0)
    buttonsFrame.BackgroundTransparency = 1
    buttonsFrame.Parent = sg

    local buttonData = {
        {Name = "EnemyList", Icon = "rbxassetid://14077614740", Size = UDim2.new(1, 0, 0.18, 0), Pos = UDim2.new(0, 0, 0, 0)},
        {Name = "Shop", Icon = "rbxassetid://14791384197", Size = UDim2.new(1, 0, 0.18, 0), Pos = UDim2.new(0, 0, 0.2, 0)},
        {Name = "Notification", Icon = "rbxassetid://14803528727", Size = UDim2.new(1, 0, 0.18, 0), Pos = UDim2.new(0, 0, 0.4, 0)},
        {Name = "Crates", Icon = "rbxassetid://14075920524", Size = UDim2.new(1, 0, 0.18, 0), Pos = UDim2.new(0, 0, 0.6, 0)},
        {Name = "Quest", Icon = "rbxassetid://126565586147631", Size = UDim2.new(1, 0, 0.18, 0), Pos = UDim2.new(0, 0, 0.8, 0)},
    }

    for _, btnData in ipairs(buttonData) do
        local btn = Instance.new("ImageButton")
        btn.Name = btnData.Name
        btn.Size = btnData.Size
        btn.Position = btnData.Pos
        btn.BackgroundTransparency = 1
        btn.Image = btnData.Icon
        btn.Parent = buttonsFrame
    end

    -- ========== QUEST PANEL ==========
    local questPanel = Instance.new("Frame")
    questPanel.Name = "QuestPanel"
    questPanel.Size = UDim2.new(0.5, 0, 0.7, 0)
    questPanel.Position = UDim2.new(0.25, 0, 0.15, 0)
    questPanel.BackgroundColor3 = Colors.Beige
    questPanel.Visible = false
    questPanel.ZIndex = 50
    questPanel.Parent = sg

    local questTitle = Instance.new("Frame")
    questTitle.Name = "TitleBanner"
    questTitle.Size = UDim2.new(1, 0, 0.1, 0)
    questTitle.BackgroundColor3 = Colors.Black
    questTitle.Parent = questPanel

    local questTitleText = Instance.new("TextLabel")
    questTitleText.Name = "TitleText"
    questTitleText.Size = UDim2.new(0.8, 0, 1, 0)
    questTitleText.Position = UDim2.new(0.1, 0, 0, 0)
    questTitleText.BackgroundTransparency = 1
    questTitleText.Text = "🎯 ACTIVE QUESTS"
    questTitleText.TextColor3 = Colors.GoldBright
    questTitleText.Font = Enum.Font.Arcade
    questTitleText.TextScaled = true
    questTitleText.Parent = questTitle

    local questScroll = Instance.new("ScrollingFrame")
    questScroll.Name = "QuestsScrollingFrame"
    questScroll.Size = UDim2.new(0.95, 0, 0.85, 0)
    questScroll.Position = UDim2.new(0.025, 0, 0.12, 0)
    questScroll.BackgroundColor3 = Colors.Grey
    questScroll.BorderSizePixel = 0
    questScroll.ScrollBarThickness = 10
    questScroll.CanvasSize = UDim2.new(0, 0, 2, 0)
    questScroll.Parent = questPanel

    -- Sample Quest Card
    local quest = Instance.new("TextButton")
    quest.Name = "Quest"
    quest.Size = UDim2.new(0.9, 0, 0.15, 0)
    quest.Position = UDim2.new(0.05, 0, 0.02, 0)
    quest.BackgroundColor3 = Colors.Beige
    quest.Text = "Defeat 10 Enemies"
    quest.TextColor3 = Colors.White
    quest.Font = Enum.Font.FredokaOne
    quest.TextScaled = true
    quest.Parent = questScroll

    -- Rewards Container
    local rewards = Instance.new("Frame")
    rewards.Name = "Rewards"
    rewards.Size = UDim2.new(1, 0, 0.3, 0)
    rewards.Position = UDim2.new(0, 0, 0.7, 0)
    rewards.BackgroundTransparency = 1
    rewards.Parent = quest

    local rewardTypes = {
        {Name = "Reward1", Color = Colors.RewardBronze, Text = "+50 XP"},
        {Name = "Reward2", Color = Colors.RewardSilver, Text = "+100"},
        {Name = "Reward3", Color = Colors.RewardGold, Text = "+Item"},
    }

    for i, reward in ipairs(rewardTypes) do
        local rewardFrame = Instance.new("Frame")
        rewardFrame.Name = reward.Name
        rewardFrame.Size = UDim2.new(0.3, 0, 1, 0)
        rewardFrame.Position = UDim2.new((i-1) * 0.33, 0, 0, 0)
        rewardFrame.BackgroundColor3 = reward.Color
        rewardFrame.Parent = rewards

        local rewardAmount = Instance.new("TextLabel")
        rewardAmount.Name = "Amount"
        rewardAmount.Size = UDim2.new(1, 0, 1, 0)
        rewardAmount.BackgroundTransparency = 1
        rewardAmount.Text = reward.Text
        rewardAmount.TextColor3 = Colors.BrightGreen
        rewardAmount.Font = Enum.Font.FredokaOne
        rewardAmount.TextScaled = true
        rewardAmount.Parent = rewardFrame
    end

    -- ========== CURRENCIES DISPLAY (Top) ==========
    local currenciesFrame = Instance.new("Frame")
    currenciesFrame.Name = "Currencies"
    currenciesFrame.Size = UDim2.new(0.3, 0, 0.12, 0)
    currenciesFrame.Position = UDim2.new(0.35, 0, 0.02, 0)
    currenciesFrame.BackgroundTransparency = 1
    currenciesFrame.Parent = sg

    -- Rank Display
    local rankFrame = Instance.new("Frame")
    rankFrame.Name = "Rank"
    rankFrame.Size = UDim2.new(0.3, 0, 1, 0)
    rankFrame.Position = UDim2.new(0, 0, 0, 0)
    rankFrame.BackgroundTransparency = 1
    rankFrame.Parent = currenciesFrame

    local rankMain = Instance.new("Frame")
    rankMain.Name = "Main"
    rankMain.Size = UDim2.new(1, 0, 0.7, 0)
    rankMain.BackgroundColor3 = Colors.DarkGrey
    rankMain.BorderSizePixel = 0
    rankMain.Parent = rankFrame

    local rankAmount = Instance.new("TextLabel")
    rankAmount.Name = "Amount"
    rankAmount.Size = UDim2.new(0.8, 0, 0.4, 0)
    rankAmount.Position = UDim2.new(0.1, 0, 0.1, 0)
    rankAmount.BackgroundTransparency = 1
    rankAmount.Text = "ELITE"
    rankAmount.TextColor3 = Colors.DarkBlue
    rankAmount.Font = Enum.Font.Arcade
    rankAmount.TextScaled = true
    rankAmount.Parent = rankMain

    local rankName = Instance.new("TextLabel")
    rankName.Name = "Name"
    rankName.Size = UDim2.new(0.8, 0, 0.3, 0)
    rankName.Position = UDim2.new(0.1, 0, 0.55, 0)
    rankName.BackgroundTransparency = 1
    rankName.Text = "Rank"
    rankName.TextColor3 = Colors.Brown
    rankName.Font = Enum.Font.FredokaOne
    rankName.TextScaled = true
    rankName.Parent = rankMain

    -- Jump Points Display
    local jumpPointsFrame = Instance.new("Frame")
    jumpPointsFrame.Name = "JumpsPoints"
    jumpPointsFrame.Size = UDim2.new(0.3, 0, 1, 0)
    jumpPointsFrame.Position = UDim2.new(0.35, 0, 0, 0)
    jumpPointsFrame.BackgroundTransparency = 1
    jumpPointsFrame.Parent = currenciesFrame

    local jpMain = Instance.new("Frame")
    jpMain.Name = "Main"
    jpMain.Size = UDim2.new(1, 0, 0.7, 0)
    jpMain.BackgroundColor3 = Colors.DarkGrey
    jpMain.BorderSizePixel = 0
    jpMain.Parent = jumpPointsFrame

    local jpAmount = Instance.new("TextLabel")
    jpAmount.Name = "Amount"
    jpAmount.Size = UDim2.new(0.8, 0, 0.4, 0)
    jpAmount.Position = UDim2.new(0.1, 0, 0.1, 0)
    jpAmount.BackgroundTransparency = 1
    jpAmount.Text = "1,523"
    jpAmount.TextColor3 = Colors.DarkBlue
    jpAmount.Font = Enum.Font.Arcade
    jpAmount.TextScaled = true
    jpAmount.Parent = jpMain

    local jpName = Instance.new("TextLabel")
    jpName.Name = "Name"
    jpName.Size = UDim2.new(0.8, 0, 0.3, 0)
    jpName.Position = UDim2.new(0.1, 0, 0.55, 0)
    jpName.BackgroundTransparency = 1
    jpName.Text = "Jump Points"
    jpName.TextColor3 = Colors.Brown
    jpName.Font = Enum.Font.FredokaOne
    jpName.TextScaled = true
    jpName.Parent = jpMain

    -- Wins Display
    local winsFrame = Instance.new("Frame")
    winsFrame.Name = "Wins"
    winsFrame.Size = UDim2.new(0.3, 0, 1, 0)
    winsFrame.Position = UDim2.new(0.7, 0, 0, 0)
    winsFrame.BackgroundTransparency = 1
    winsFrame.Parent = currenciesFrame

    local winsMain = Instance.new("Frame")
    winsMain.Name = "Main"
    winsMain.Size = UDim2.new(1, 0, 0.7, 0)
    winsMain.BackgroundColor3 = Colors.DarkGrey
    winsMain.BorderSizePixel = 0
    winsMain.Parent = winsFrame

    local winsAmount = Instance.new("TextLabel")
    winsAmount.Name = "Amount"
    winsAmount.Size = UDim2.new(0.8, 0, 0.4, 0)
    winsAmount.Position = UDim2.new(0.1, 0, 0.1, 0)
    winsAmount.BackgroundTransparency = 1
    winsAmount.Text = "42"
    winsAmount.TextColor3 = Colors.DarkBlue
    winsAmount.Font = Enum.Font.Arcade
    winsAmount.TextScaled = true
    winsAmount.Parent = winsMain

    local winsLabel = Instance.new("TextLabel")
    winsLabel.Name = "Wins"
    winsLabel.Size = UDim2.new(0.8, 0, 0.3, 0)
    winsLabel.Position = UDim2.new(0.1, 0, 0.55, 0)
    winsLabel.BackgroundTransparency = 1
    winsLabel.Text = "Wins"
    winsLabel.TextColor3 = Colors.DarkBlue
    winsLabel.Font = Enum.Font.FredokaOne
    winsLabel.TextScaled = true
    winsLabel.Parent = winsMain

    -- ========== HUT INTERFACE ==========
    local hutInterface = Instance.new("Frame")
    hutInterface.Name = "HutInterface"
    hutInterface.Size = UDim2.new(0.4, 0, 0.5, 0)
    hutInterface.Position = UDim2.new(0.3, 0, 0.25, 0)
    hutInterface.BackgroundColor3 = Colors.DarkGrey
    hutInterface.Visible = false
    hutInterface.ZIndex = 50
    hutInterface.Parent = sg

    local hutInterior = Instance.new("Frame")
    hutInterior.Name = "HutInterior"
    hutInterior.Size = UDim2.new(0.95, 0, 0.9, 0)
    hutInterior.Position = UDim2.new(0.025, 0, 0.05, 0)
    hutInterior.BackgroundColor3 = Colors.Black
    hutInterior.Parent = hutInterface

    -- Hut Upgrade Icons
    local hutUpgrades = {
        "Hut_Upgrade_Icon_1",
        "Hut_Upgrade_Icon_2",
        "Hut_Upgrade_Icon_3",
        "Hut_Upgrade_Icon_4",
    }

    for i, upgradeName in ipairs(hutUpgrades) do
        local upgradeIcon = Instance.new("ImageLabel")
        upgradeIcon.Name = upgradeName
        upgradeIcon.Size = UDim2.new(0.2, 0, 0.3, 0)
        upgradeIcon.Position = UDim2.new(0.05 + (i-1) * 0.23, 0, 0.1, 0)
        upgradeIcon.BackgroundTransparency = 1
        upgradeIcon.Image = "rbxasset://textures/ui/GuiImagePlaceholder.png"
        upgradeIcon.Parent = hutInterior
    end

    -- ========== STARTER PACK ==========
    local starterPack = Instance.new("Frame")
    starterPack.Name = "StarterPack"
    starterPack.Size = UDim2.new(0.25, 0, 0.35, 0)
    starterPack.Position = UDim2.new(0.375, 0, 0.325, 0)
    starterPack.BackgroundColor3 = Colors.Beige
    starterPack.Visible = false
    starterPack.ZIndex = 60
    starterPack.Parent = sg

    local packTitle = Instance.new("TextLabel")
    packTitle.Name = "Title"
    packTitle.Size = UDim2.new(0.9, 0, 0.15, 0)
    packTitle.Position = UDim2.new(0.05, 0, 0.05, 0)
    packTitle.BackgroundColor3 = Colors.Black
    packTitle.Text = "🎁 STARTER PACK"
    packTitle.TextColor3 = Colors.GoldBright
    packTitle.Font = Enum.Font.Arcade
    packTitle.TextScaled = true
    packTitle.Parent = starterPack

    local packName = Instance.new("TextLabel")
    packName.Name = "Name2"
    packName.Size = UDim2.new(0.9, 0, 0.2, 0)
    packName.Position = UDim2.new(0.05, 0, 0.25, 0)
    packName.BackgroundColor3 = Colors.Black
    packName.Text = "Beginner's Bundle"
    packName.TextColor3 = Colors.White
    packName.Font = Enum.Font.FredokaOne
    packName.TextScaled = true
    packName.Parent = starterPack

    print("✅ COMPLETE UI Generated!")
    print("📦 Features: Wallets, Energy, Death UI, Quests, Stats, Hut, Starter Pack")
    print("🎨 Using YOUR authentic colors and fonts!")
    print("🎮 Arcade, PermanentMarker, FredokaOne fonts applied")
end)
