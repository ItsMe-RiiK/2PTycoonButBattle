local Players = game:GetService("Players")
local PlayerDataClass = require(script:WaitForChild('PlayerDataClass'))

local Sessions = {}

Players.PlayerAdded:Connect(function(player)
	local data = PlayerDataClass.new(player)
	Sessions[player] = data
end)

Players.PlayerRemoving:Connect(function(player)
	local data = Sessions[player]
	if data then
		data:SaveToGlobalLeaderboard()
		data:Destroy()
		Sessions[player] = nil
	end
end)

game:BindToClose(function()
	for _, player in ipairs(Players:GetPlayers()) do
		local data = Sessions[player]
		if data then
			data:SaveToGlobalLeaderboard()
		end
	end
end)

_G.GetPlayerData = function(player)
	return Sessions[player]
end