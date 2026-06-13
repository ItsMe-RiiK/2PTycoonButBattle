local TextChatService = game:GetService("TextChatService")
local Players = game:GetService("Players")

TextChatService.OnIncomingMessage = function(message)
	local properties = Instance.new("TextChatMessageProperties")
	if message.TextSource then
		local sender = Players:GetPlayerByUserId(message.TextSource.UserId)
		if sender then
			local passes = sender:FindFirstChild("Passes")
			if passes then
				local vipValue = passes:FindFirstChild("VIP")
				if vipValue and vipValue.Value == true then
					properties.PrefixText = "<font color='#ffaa00' weight='bold'>[VIP]</font> " .. message.PrefixText
				end
			end
		end
	end
	return properties
end