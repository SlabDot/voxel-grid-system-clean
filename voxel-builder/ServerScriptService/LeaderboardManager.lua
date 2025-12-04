--[[
	LeaderboardManager - Server Script
	Creates and manages the standard Roblox leaderboard (leaderstats)

	Shows: Coins, Wins
]]

local Players = game:GetService("Players")

local LeaderboardManager = {}

-- Cache of leaderstats for quick access
local playerLeaderstats = {}

--[[
	Creates leaderstats folder for a player
	@param player - Player to create leaderstats for
	@return leaderstats folder
]]
function LeaderboardManager.createLeaderstats(player)
	-- Check if already exists
	if player:FindFirstChild("leaderstats") then
		return player.leaderstats
	end

	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"

	-- Create Coins value
	local coins = Instance.new("IntValue")
	coins.Name = "Coins"
	coins.Value = 0
	coins.Parent = leaderstats

	-- Create Wins value
	local wins = Instance.new("IntValue")
	wins.Name = "Wins"
	wins.Value = 0
	wins.Parent = leaderstats

	leaderstats.Parent = player

	-- Cache reference
	playerLeaderstats[player.UserId] = leaderstats

	print("[LeaderboardManager] Created leaderstats for", player.Name)
	return leaderstats
end

--[[
	Updates a player's coins on the leaderboard
	@param player - Player to update
	@param amount - New coin amount
]]
function LeaderboardManager.setCoins(player, amount)
	local leaderstats = playerLeaderstats[player.UserId] or player:FindFirstChild("leaderstats")
	if leaderstats then
		local coins = leaderstats:FindFirstChild("Coins")
		if coins then
			coins.Value = amount
		end
	end
end

--[[
	Updates a player's wins on the leaderboard
	@param player - Player to update
	@param amount - New wins amount
]]
function LeaderboardManager.setWins(player, amount)
	local leaderstats = playerLeaderstats[player.UserId] or player:FindFirstChild("leaderstats")
	if leaderstats then
		local wins = leaderstats:FindFirstChild("Wins")
		if wins then
			wins.Value = amount
		end
	end
end

--[[
	Updates all stats for a player from their stats table
	@param player - Player to update
	@param stats - Stats table with coins, wins fields
]]
function LeaderboardManager.updateFromStats(player, stats)
	if not stats then return end

	LeaderboardManager.setCoins(player, stats.coins or 0)
	LeaderboardManager.setWins(player, stats.wins or 0)
end

--[[
	Initializes leaderstats for a player and loads their data
	@param player - Player to initialize
]]
function LeaderboardManager.initPlayer(player)
	LeaderboardManager.createLeaderstats(player)

	-- Load stats from DataStore
	local DataManagerFolder = game:GetService("ServerScriptService"):FindFirstChild("DataManager")
	if DataManagerFolder then
		local PlayerStatsManager = require(DataManagerFolder:WaitForChild("PlayerStatsManager"))
		local stats = PlayerStatsManager.getStats(player)
		LeaderboardManager.updateFromStats(player, stats)
	end
end

-- ============================================================================
-- AUTO-SETUP
-- ============================================================================

-- Create leaderstats when player joins
Players.PlayerAdded:Connect(function(player)
	LeaderboardManager.initPlayer(player)
end)

-- Handle players already in game (for late script load)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(function()
		LeaderboardManager.initPlayer(player)
	end)
end

-- Cleanup when player leaves
Players.PlayerRemoving:Connect(function(player)
	playerLeaderstats[player.UserId] = nil
end)

-- Expose globally for other scripts to use
_G.LeaderboardManager = LeaderboardManager

print("[LeaderboardManager] Loaded!")

return LeaderboardManager
