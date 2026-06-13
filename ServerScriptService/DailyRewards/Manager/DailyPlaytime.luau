local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modules = ReplicatedStorage:WaitForChild("Modules")

local DailyRewardsConfig = require(Modules.DailyRewards)

local DailyPlaytime = {}
DailyPlaytime.__index = DailyPlaytime

function DailyPlaytime.new(player, playerData)
	local self = setmetatable({}, DailyPlaytime)
	self.Player = player
	self.Data = playerData
	self.SessionStart = os.time()
	self.IsInstant = false
	return self
end

function DailyPlaytime:GetState()
	local claimedData = self.Data:Get("PlaytimeClaimed") or {}
	local todayKey = os.date("!%Y-%j")

	if claimedData.LastResetDate ~= todayKey then
		self.Data.Stores.AccumulatedPlaytime:Set(0)
		claimedData = { LastResetDate = todayKey }
		self.Data.Stores.PlaytimeClaimed:Set(claimedData)
		self.SessionStart = os.time()
	end

	local savedSeconds = self.Data:Get("AccumulatedPlaytime") or 0
	local passes = self.Player:FindFirstChild("Passes")

	return {
		JoinTime = self.SessionStart,
		SavedTime = savedSeconds, 
		ClaimedData = claimedData,
		IsInstant = self.IsInstant,
		IsVIP = passes and passes:FindFirstChild("VIP") and passes.VIP.Value == true or false
	}
end

function DailyPlaytime:Claim(slotId)
	local state = self:GetState()
	local config = DailyRewardsConfig.Playtime[slotId]

	if config and not state.ClaimedData[tostring(slotId)] then
		local totalPlayed = (os.time() - self.SessionStart) + state.SavedTime
		if self.IsInstant or totalPlayed >= config.Seconds then
			local reward = state.IsVIP and math.round(config.Reward * 1.5) or config.Reward
			self.Data:AddDiamond(reward)

			state.ClaimedData[tostring(slotId)] = true
			state.ClaimedData.LastResetDate = os.date("!%Y-%j") 
			self.Data.Stores.PlaytimeClaimed:Set(state.ClaimedData)

			ReplicatedStorage.Remotes.Daily:FireClient(self.Player, "PlaytimeClaimSuccess", slotId)
		end
	end
	return self:GetState()
end

function DailyPlaytime:ClaimAll()
	local state = self:GetState()
	local totalPlayed = (os.time() - self.SessionStart) + state.SavedTime
	local totalGiven = 0
	local claimedAny = false

	for i, config in ipairs(DailyRewardsConfig.Playtime) do
		if not state.ClaimedData[tostring(i)] then
			if self.IsInstant or totalPlayed >= config.Seconds then
				local reward = state.IsVIP and math.round(config.Reward * 1.5) or config.Reward
				totalGiven += reward
				state.ClaimedData[tostring(i)] = true
				claimedAny = true
			end
		end
	end

	if claimedAny then
		state.ClaimedData.LastResetDate = os.date("!%Y-%j")
		self.Data:AddDiamond(totalGiven)
		self.Data.Stores.PlaytimeClaimed:Set(state.ClaimedData)
		ReplicatedStorage.Remotes.Daily:FireClient(self.Player, "PlaytimeClaimAllSuccess", totalGiven)
	end
	return self:GetState()
end

function DailyPlaytime:SaveSession()
	local sessionDuration = os.time() - self.SessionStart
	local savedTime = self.Data:Get("AccumulatedPlaytime") or 0

	local claimedData = self.Data:Get("PlaytimeClaimed") or {}
	if claimedData.LastResetDate == os.date("!%Y-%j") then
		self.Data.Stores.AccumulatedPlaytime:Set(savedTime + sessionDuration)
	end
end

return DailyPlaytime