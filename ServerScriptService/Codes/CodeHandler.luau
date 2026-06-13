local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CodeManagerModule = require(script:WaitForChild("CodeManager"))
local Manager = CodeManagerModule.new()

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local CodeEvent = Remotes:FindFirstChild("Code")

CodeEvent.OnServerEvent:Connect(function(player, codeText)
	local message, success, rewardAmount = Manager:Redeem(player, codeText)
	CodeEvent:FireClient(player, message, success)
	local GlobalEvent = Remotes:FindFirstChild("Fire")
	if GlobalEvent then
		if success then
			GlobalEvent:FireClient(player, "CodeRedeem", rewardAmount)
		else
			GlobalEvent:FireClient(player, "CodeError", message)
		end
	end
end)