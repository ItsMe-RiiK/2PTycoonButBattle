local CombatUtils = {}
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Functions = require(Modules:WaitForChild("Functions"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local GlobalEvent = Remotes:WaitForChild("Fire")

function CombatUtils.canDamage(player1, player2)
	if not player1 or not player2 then
		return true
	end

	if player1 == player2 then
		return false
	end

	if not player1.Team or not player2.Team then
		return true
	end

	if player1.Team.Name == "Neutral" or player2.Team.Name == "Neutral" then
		return true
	end
	return player1.Team ~= player2.Team
end

function CombatUtils.isIgnoredTarget(instance)
	local current = instance
	while current and current ~= workspace do
		if CollectionService:HasTag(current, "Statue") then
			return true
		end
		current = current.Parent
	end
	return false
end

function CombatUtils.HandleKill(killer, victimHum, weaponType)
	local victimChar = victimHum and victimHum.Parent
	local victimName = victimChar and victimChar.Name or "Destroyed Object"
	local victimPlayer = victimChar and Players:GetPlayerFromCharacter(victimChar)

	if victimPlayer then
		local killerData = _G.GetPlayerData(killer)
		if killerData then
			killerData:AddKills(1)
			local reward = Functions.killReward(killer)
			killerData:AddCash(reward)

			if _G.TrackQuest then
				_G.TrackQuest(killer, "Kill", weaponType)
				_G.TrackQuest(killer, "Killstreak")
			end
			GlobalEvent:FireClient(killer, "KillNotif", victimName, reward)
		end

		local victimData = _G.GetPlayerData(victimPlayer)
		if victimData then
			victimHum:SetAttribute("KilledByWeapon", true)
			victimData:AddDeaths(1)
			GlobalEvent:FireClient(victimPlayer, "DeathNotif", killer.Name)
		end
	end
end

return CombatUtils