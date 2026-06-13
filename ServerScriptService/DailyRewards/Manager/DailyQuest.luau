local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modules = ReplicatedStorage:WaitForChild("Modules")

local DailyRewardsConfig = require(Modules.DailyRewards)
local Functions = require(Modules.Functions)

local DailyQuest = {}
DailyQuest.__index = DailyQuest

function DailyQuest.new(player, playerData)
	local self = setmetatable({}, DailyQuest)
	self.Player = player
	self.Data = playerData
	return self
end

function DailyQuest:GetState()
	local currentDay = math.floor(os.time() / 86400)
	local nextReset = (currentDay + 1) * 86400

	local activeQuests = self.Data:Get("ActiveQuests") or {}
	local savedReset = self.Data:Get("NextQuestReset") or 0

	if os.time() > savedReset or not next(activeQuests) then
		activeQuests = self:GenerateNew()
		self.Data.Stores.ActiveQuests:Set(activeQuests)
		self.Data.Stores.NextQuestReset:Set(nextReset)
	end

	local clientData = {}
	for qId, qData in pairs(activeQuests) do
		clientData[qId] = { Progress = qData.Progress, Config = DailyRewardsConfig.Quest[qId] }
	end

	local passes = self.Player:FindFirstChild("Passes")
	return {
		ActiveQuests = clientData,
		NextReset = nextReset,
		IsVIP = passes and passes:FindFirstChild("VIP") and passes.VIP.Value == true or false
	}
end

function DailyQuest:GenerateNew()
	local allKeys = {}
	for k, _ in pairs(DailyRewardsConfig.Quest) do
		table.insert(allKeys, k)
	end

	local selected = {}
	for i = 1, 3 do
		if #allKeys == 0 then
			break
		end
		local randIndex = math.random(1, #allKeys)
		selected[allKeys[randIndex]] = { Progress = 0, Completed = false }
		table.remove(allKeys, randIndex)
	end
	return selected
end

function DailyQuest:Refresh()
	local newQuests = self:GenerateNew()
	local currentDay = math.floor(os.time() / 86400)
	local nextReset = (currentDay + 1) * 86400

	self.Data.Stores.ActiveQuests:Set(newQuests)
	self.Data.Stores.NextQuestReset:Set(nextReset)
	return self:GetState()
end

function DailyQuest:Track(actionType, arg, increment)
	local activeQuests = self.Data:Get("ActiveQuests")
	if not activeQuests then
		return false
	end

	local isChanged = false
	for questId, data in pairs(activeQuests) do
		local config = DailyRewardsConfig.Quest[questId]
		if config and not data.Completed then
			local isMatch = (config.type == actionType)
			if isMatch and config.arg and string.lower(tostring(config.arg)) ~= string.lower(tostring(arg)) then
				isMatch = false
			end

			if isMatch then
				data.Progress = math.min(data.Progress + (increment or 1), config.amount)
				isChanged = true

				if data.Progress >= config.amount then
					data.Completed = true
					local reward = config.reward
					local passes = self.Player:FindFirstChild("Passes")
					if passes and passes:FindFirstChild("VIP") and passes.VIP.Value then
						reward = math.floor(reward * 1.5)
					end

					self.Data:AddDiamond(reward)
					self.Data.Stores.TotalQuests:Increment(1)
					ReplicatedStorage.Remotes.Daily:FireClient(self.Player, "QuestClaimed", reward)
				end
				ReplicatedStorage.Remotes.Daily:FireClient(self.Player, "UpdateQuestProgress", questId, data.Progress)
			end
		end
	end

	if isChanged then
		self.Data.Stores.ActiveQuests:Set(activeQuests)
	end
	return isChanged
end

return DailyQuest