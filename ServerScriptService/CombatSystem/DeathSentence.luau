local Players = game:GetService("Players")

Players.PlayerAdded:Connect(function(player)
	player.CharacterAdded:Connect(function(char)
		local hum = char:WaitForChild("Humanoid")
		hum.Died:Connect(function()
			task.wait()
			if hum:GetAttribute("KilledByWeapon") then
				return 
			end
			
			local lastCombatTime = hum:GetAttribute("Combat") or 0
			if (tick() - lastCombatTime) <= 60 then
				local pData = _G.GetPlayerData(player)
				if pData then
					pData:AddDeaths(1)
				end
			end
		end)
	end)
end)