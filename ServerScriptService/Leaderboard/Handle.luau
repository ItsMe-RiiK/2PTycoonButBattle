local Players = game:GetService("Players")

local LeaderboardClass = require(script:WaitForChild("ObjectModule"))
local BoardModels = workspace:WaitForChild("Leaderboards")

local Config = {
	["Cash"] 	 = {Stat = "Cash", 			Key = "TopCash", IsLogScale = true},
	["Kills"] 	 = {Stat = "Kills", 		Key = "TopKills"},
	["Rebirths"] = {Stat = "Life", 			Key = "TopRebirths"}, 
	["Quests"] 	 = {Stat = "TotalQuests", 	Key = "TopQuests"},
}

local ActiveBoards = {}
local delayCount = 0
for modelName, setting in pairs(Config) do
	local model = BoardModels:FindFirstChild(modelName)
	if model then
		ActiveBoards[setting.Stat] = LeaderboardClass.new(model, setting.Stat, setting.Key, setting.IsLogScale)
		task.spawn(function()
			task.wait(delayCount * 1.5) 
			if ActiveBoards[setting.Stat] then
				ActiveBoards[setting.Stat]:Update()
			end
		end)
		delayCount = delayCount + 1
	else
	end
end

task.spawn(function()
	while true do
		task.wait(180) 
		for _, board in pairs(ActiveBoards) do
			board:Update()
			task.wait(2) 
		end
	end
end)

local function OnPlayerRemoving(player)
	local playerData = _G.GetPlayerData(player)
	if playerData then
		playerData:SaveToGlobalLeaderboard()
	end
end

Players.PlayerRemoving:Connect(OnPlayerRemoving)

game:BindToClose(function()
	task.wait(3)
end)