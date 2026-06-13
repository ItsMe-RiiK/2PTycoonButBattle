local TextChatService = game:GetService("TextChatService")
local Players = game:GetService("Players")
local ServerScriptService = game:GetService('ServerScriptService')

local Prefixes = {"/"}

local function IsCommand(text)
	for _, prefix in pairs(Prefixes) do
		if string.sub(text, 1, string.len(prefix)) == prefix then
			return true
		end
	end
	return false
end

local function SetupChannel(channel)
	if not channel:IsA("TextChannel") then
		return
	end
	channel.ShouldDeliverCallback = function(textChatMessage, targetTextSource)
		local msg = textChatMessage.Text
		local lowerMsg = string.lower(msg)
		if string.sub(lowerMsg, 1, 6) == "/team " then
			local sender = Players:GetPlayerByUserId(textChatMessage.TextSource.UserId)
			local receiver = Players:GetPlayerByUserId(targetTextSource.UserId)
			if sender and receiver then
				if sender.Team == receiver.Team then
					return true 
				end
			end
			return false
		end
		
		if IsCommand(textChatMessage.Text) then
			return false 
		end
		return true 
	end
end

if TextChatService.ChatVersion == Enum.ChatVersion.TextChatService then
	local channels = TextChatService:WaitForChild("TextChannels", 10)
	if channels then
		for _, channel in pairs(channels:GetChildren()) do
			SetupChannel(channel)
		end
		channels.ChildAdded:Connect(SetupChannel)
	end

else
	local ChatServiceRunner = ServerScriptService:WaitForChild("ChatServiceRunner", 10)
	if ChatServiceRunner then
		local ChatService = require(ChatServiceRunner:WaitForChild("ChatService"))
		ChatService:RegisterProcessCommandsFunction("AdminBlocker", function(speakerName, message, channelName)
			if IsCommand(message) then
				return true
			end
			return false
		end)
	end
end