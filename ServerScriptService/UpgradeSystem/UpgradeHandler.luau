local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local ServerStorage = game:GetService('ServerStorage')

local Events = ServerStorage:WaitForChild('BindEvent')
local TriggerResetStats = Events:WaitForChild("ResetStats")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local UpgradeConfig = require(Modules:WaitForChild("UpgradeConfig"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local UpgradeRemote = Remotes:WaitForChild("UpgradeStat") 

UpgradeRemote.OnServerEvent:Connect(function(player, statName)
	local playerData = _G.GetPlayerData(player)
	if not playerData then
		return
	end

	local statConfig = UpgradeConfig[statName]
	if not statConfig then
		warn(player.Name .. " mencoba meng-upgrade status yang tidak valid: " .. tostring(statName))
		return 
	end

	local currentPoints = playerData:Get("Points")
	if currentPoints <= 0 then
		return
	end

	local upgradeStoreKey = "Upgrade_" .. statName
	local currentLevel = playerData:Get(upgradeStoreKey)

	if currentLevel >= statConfig.max then
		return
	end

	playerData.Stores.Points:Increment(-1)
	playerData.Stores[upgradeStoreKey]:Increment(1)
end)

TriggerResetStats.Event:Connect(function(player)
	local playerData = _G.GetPlayerData(player)
	if not playerData then
		return
	end

	local hpLevel = playerData:Get("Upgrade_Health")
	local speedLevel = playerData:Get("Upgrade_WalkSpeed")
	local ammoLevel = playerData:Get("Upgrade_Ammo")
	local cashLevel = playerData:Get("Upgrade_Cash")

	local totalSpent = hpLevel + speedLevel + ammoLevel + cashLevel

	if totalSpent > 0 then
		playerData.Stores.Points:Increment(totalSpent)

		playerData.Stores.Upgrade_Health:Set(0)
		playerData.Stores.Upgrade_WalkSpeed:Set(0)
		playerData.Stores.Upgrade_Ammo:Set(0)
		playerData.Stores.Upgrade_Cash:Set(0)

		if player.Character then
			playerData:UpdateCharacterStats(player.Character)
		end
	end
end)