local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")
local Command = require(script:WaitForChild("Command"))

Command:LoadCommands()

local function onPlayerAdded(player)
	player.Chatted:Connect(function(msg)
		Command:ProcessChat(player, msg)
	end)
end

Players.PlayerAdded:Connect(onPlayerAdded)

for _, p in pairs(Players:GetPlayers()) do
	onPlayerAdded(p)
end