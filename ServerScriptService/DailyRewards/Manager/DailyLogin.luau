local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modules = ReplicatedStorage:WaitForChild("Modules")

local DailyRewardsConfig = require(Modules.DailyRewards)

local DailyLogin = {}
DailyLogin.__index = DailyLogin

function DailyLogin.new(player, playerData)
	local self = setmetatable({}, DailyLogin)
	self.Player = player
	self.Data = playerData
	return self
end

function DailyLogin:GetState()
	local currentDay = math.floor(os.time() / 86400)
	local lastClaimDay = self.Data:Get("NextDailyClaim") or 0

	if lastClaimDay > 1000000 then
		lastClaimDay = 0
	end

	local streak = self.Data:Get("DailyStreak") or 1
	local canClaim = (currentDay > lastClaimDay)

	if currentDay - lastClaimDay > 1 and lastClaimDay ~= 0 then
		streak = 1
		self.Data.Stores.DailyStreak:Set(streak)
	end

	local nextClaimTime
	if canClaim then
		nextClaimTime = 0 
	else
		nextClaimTime = (currentDay + 1) * 86400 
	end

	local passes = self.Player:FindFirstChild("Passes")
	local isVIP = passes and passes:FindFirstChild("VIP") and passes.VIP.Value == true or false

	return {
		Streak = streak,
		NextClaimTime = nextClaimTime,
		ClaimedToday = not canClaim,
		IsVIP = isVIP
	}
end

function DailyLogin:Claim()
	local state = self:GetState()
	if state.ClaimedToday then
		return state
	end

	local currentDay = math.floor(os.time() / 86400)
	local dayIndex = math.clamp(state.Streak, 1, 7)
	local reward = DailyRewardsConfig.Login["Day" .. dayIndex]

	if state.IsVIP then
		reward = math.floor(reward * 1.5)
	end

	self.Data:AddDiamond(reward)
	self.Data.Stores.NextDailyClaim:Set(currentDay) 

	local nextStreak = state.Streak + 1
	if nextStreak > 7 then
		nextStreak = 1
	end

	self.Data.Stores.DailyStreak:Set(nextStreak)

	return self:GetState()
end

function DailyLogin:Skip()
	local currentDay = math.floor(os.time() / 86400)
	self.Data.Stores.NextDailyClaim:Set(currentDay - 1)

	return self:GetState()
end

return DailyLogin