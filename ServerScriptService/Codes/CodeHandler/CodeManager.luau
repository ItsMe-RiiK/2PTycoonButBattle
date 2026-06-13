local CodeManager = {}
CodeManager.__index = CodeManager

local CODES = {
	["RELEASE"] = {Reward = 100, Active = false},
}

function CodeManager.new()
	return setmetatable({}, CodeManager)
end

function CodeManager:Redeem(player, codeInput)
	if not codeInput or typeof(codeInput) ~= "string" then
		return "Error Input", false
	end

	local cleanCode = string.upper(string.gsub(codeInput, "%s+", ""))

	local codeData = CODES[cleanCode]
	if not codeData then
		return "Invalid Code", false
	end

	if not codeData.Active then
		return "Code Expired", false
	end

	local playerData = _G.GetPlayerData(player)
	if not playerData then
		return "Data Error", false
	end

	if playerData:IsCodeRedeemed(cleanCode) then
		return "Already Redeemed", false
	end

	playerData:AddDiamond(codeData.Reward)

	playerData:MarkCodeRedeemed(cleanCode)

	return "Success!", true, codeData.Reward
end

return CodeManager