local Functions = require(script.Parent.Functions)

local RebirthConfig = {}
RebirthConfig.__index = RebirthConfig

RebirthConfig.Lifes = {
	Life1 = "1.5M",
	Life2 = "10M",
	Life3 = "50M",
	Life4 = "100M",
	Life5 = "250M",
	Life6 = "1B",
	Life7 = "5B",
	Life8 = "7.5B",
	Life9 = "10B",
	Life10 = "15B",
}

RebirthConfig.Unlocks = {}

function RebirthConfig.GetRebirthPrice(currentLife)
	local cleanLife = string.gsub(tostring(currentLife), "%D", "")
	currentLife = tonumber(cleanLife) or 0

	local nextLife = currentLife + 1
	local staticKey = "Life" .. nextLife
	if RebirthConfig.Lifes[staticKey] then
		return Functions.ShortToLong(RebirthConfig.Lifes[staticKey])
	else
		local lastDefinedPrice = Functions.ShortToLong(RebirthConfig.Lifes["Life10"])
		local extraLevels = nextLife - 10
		local multiplier = 1.1 
		local newPrice = lastDefinedPrice * (multiplier ^ extraLevels)

		return newPrice
	end
end

function RebirthConfig.CanRebirth(player)
	local leaderstats = player:FindFirstChild("leaderstats")
	if not leaderstats then
		return false, "No Leaderstats"
	end

	local currentLifeStr = string.gsub(leaderstats.Life.Value, "%D", "") 
	local currentLife = tonumber(currentLifeStr) or 0
	local cost = RebirthConfig.GetRebirthPrice(currentLife)
	local cash = leaderstats.Cash.Value
	if cash >= cost then
		return true, cost
	else
		return false, cost - cash
	end
end

return RebirthConfig