local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Upgrades = require(Modules.UpgradeConfig)

local Functions = {}
Functions.__index = Functions

Functions.Suffixes = {"", "k", "M", "B", "T", "Qd", "Qn", "Sx", "Sp", "Oc", "No", 
	"Dc", "Ud", "Dd", "Td", "Qad", "Qid", "Sxd", "Spd", "Od", "Nd", 
	"Vg", "Uvg", "Dvg", "Tvg", "Qavg", "Qivg", "Sxvg", "Spvg", "Ovg", "Nvg",
	"Tg", "Utg", "Dtg", "Ttg", "Qatg", "Qitg", "Sxtg", "Sptg", "Otg", "Ntg",
	"Qag", "Uqag", "Dqag", "Tqag", "Qqag", "Qiqag", "Sxqag", "Spqag", "Oqag", "Nqag",
	"Qig", "Uqig", "Dqig", "Tqig", "Qqig", "Qiqig", "Sxqig", "Spqig", "Oqig", "Nqig",
	"Sxg", "Usxg", "Dsxg", "Tsxg", "Qsxg", "Qisxg", "Sxsxg", "Spsxg", "Osxg", "Nsxg",
	"Spg", "Uspg", "Dspg", "Tspg", "Qspg", "Qispg", "Sxspg", "Spspg", "Ospg", "Nspg",
	"Ocg", "Uocg", "Docg", "Tocg", "Qocg", "Qiocg", "Sxocg", "Spocg", "Oocg", "Nocg",
	"Nog", "Unog", "Dnog", "Tnog", "Qnog", "Qinog", "Sxnog", "Spnog", "Onog", "Nnog",
	"Cnt"
}

Functions.CachedShorts = {}

function Functions.Format(value)
	if not value then
		return "0"
	end

	if value == math.huge then
		return "inf"
	end

	if type(value) == "string" then
		local num = tonumber(value)
		if num then
			value = num
		else
			return value
		end
	end

	if value < 1000 then
		return tostring(math.floor(value))
	end

	local index = math.floor(math.log10(value) / 3)
	local suffix = Functions.Suffixes[index + 1] or "e+" .. index * 3
	local shortened = value / (10 ^ (index * 3))

	return string.format("%.2f", shortened):gsub("%.?0+$", "") .. suffix
end

function Functions.ShortToLong(str)
	if type(str) == "number" then
		return str
	end
	if Functions.CachedShorts[str] then
		return Functions.CachedShorts[str]
	end

	local cleanStr = string.gsub(str, "%s+", "")
	local numStr, suffixStr = cleanStr:match("^(%d[%d%.]*)(%a*)$")
	local num = tonumber(numStr) or 0
	local multiplier = 1
	if suffixStr and suffixStr ~= "" then
		for i, v in ipairs(Functions.Suffixes) do
			if v:lower() == suffixStr:lower() then
				multiplier = 10 ^ ((i - 1) * 3)
				break
			end
		end
	end

	local result = num * multiplier
	Functions.CachedShorts[str] = result
	return result
end

function Functions.HandleLife(lifeValue)
	local num = tonumber(lifeValue) or 0
	local ordinal = "th"
	local lastDigit = num % 10
	local lastTwoDigits = num % 100

	if lastTwoDigits >= 11 and lastTwoDigits <= 13 then
		ordinal = "th"
	elseif lastDigit == 1 then
		ordinal = "st"
	elseif lastDigit == 2 then
		ordinal = "nd"
	elseif lastDigit == 3 then
		ordinal = "rd"
	end
	return tostring(num) .. ordinal
end

function Functions.getOwnerTycoon(player)
	if not player then
		return nil
	end
	local tycoonsFolder = workspace:FindFirstChild("Tycoons")
	if not tycoonsFolder then
		return nil
	end

	for _, tycoon in ipairs(tycoonsFolder:GetChildren()) do
		local owner1 = tycoon:FindFirstChild("Owner1")
		local owner2 = tycoon:FindFirstChild("Owner2")
		local id1 = tycoon:FindFirstChild("Id1")
		local id2 = tycoon:FindFirstChild("Id2")

		if (owner1 and owner1.Value == player) or (owner2 and owner2.Value == player) then
			return tycoon
		end

		if (id1 and id1.Value == player.UserId) or (id2 and id2.Value == player.UserId) then
			return tycoon
		end
	end
	return nil
end

function Functions.getAvailableTycoons()
	local availableData = {} 
	local tycoonsFolder = workspace:FindFirstChild("Tycoons")
	if not tycoonsFolder then
		return availableData
	end

	for _, tycoon in ipairs(tycoonsFolder:GetChildren()) do
		local owner1 = tycoon:FindFirstChild("Owner1")
		local owner2 = tycoon:FindFirstChild("Owner2")
		local essentials = tycoon:FindFirstChild("Essentials")
		local gate = essentials and essentials:FindFirstChild("Gate")

		if gate then
			local gate1 = gate:FindFirstChild("GateP1")
			local gate2 = gate:FindFirstChild("GateP2")
			local availableGates = {}

			if owner1 and owner1.Value == nil and gate1 then
				table.insert(availableGates, gate1)
			end

			if owner2 and owner2.Value == nil and gate2 then
				table.insert(availableGates, gate2)
			end

			if #availableGates > 0 then
				table.insert(availableData, {
					Tycoon = tycoon,
					Gates = availableGates
				})
			end
		end
	end
	return availableData
end

function Functions.getMulti(player)
	if not player then
		return 1
	end
	local multi = 1

	local passes = player:FindFirstChild("Passes")
	if passes then
		local x2 = passes:FindFirstChild("X2_Cash")
		local vip = passes:FindFirstChild("VIP")
		local x3 = passes:FindFirstChild("X3_Cash")

		if x2 and x2.Value then
			multi *= 2
		end
		if vip and vip.Value then
			multi *= 1.5
		end
		if x3 and x3.Value then
			multi *= 3
		end
	end

	-- Group Check
	local success, inGroup = pcall(function()
		return player:IsInGroup(580137230)
	end)
	if success and inGroup then
		multi *= 1.1
	end

	-- Rebirth Life Check
	local leaderstats = player:FindFirstChild("leaderstats")
	local lifeVal = leaderstats and leaderstats:FindFirstChild("Life")
	if lifeVal then
		local cleanString = string.gsub(tostring(lifeVal.Value), "%D", "") 
		local life = tonumber(cleanString) or 1
		if life > 1 then
			multi *= ((life - 1) * 0.25 + 1)
		end
	end

	-- Flag Area Check
	local flagFolder = workspace:FindFirstChild("Flag")
	if flagFolder and player.Team then
		local flagBonus = 0
		local teamName = player.Team.Name

		for _, flag in ipairs(flagFolder:GetChildren()) do
			if flag:IsA("Model") then
				local ownerTeam = flag:GetAttribute("OwnerTeam")
				local progress = flag:GetAttribute("Progress") or 0
				if ownerTeam == teamName and progress >= 0.99 then
					flagBonus += 0.3
				end
			end
		end
		multi *= (1 + flagBonus)
	end

	-- Booster Item Check
	local booster = player:FindFirstChild("Booster")
	if booster and booster.Value > 0 then
		local tycoon = Functions.getOwnerTycoon(player)
		if tycoon then
			local purchased = tycoon:FindFirstChild("PurchasedObjects")
			if purchased then
				for _, obj in ipairs(purchased:GetChildren()) do
					if string.find(obj.Name, "CashBooster") then
						multi *= 1.15
						break
					end
				end
			end
		end
	end

	-- Premium Membership Check
	if player.MembershipType == Enum.MembershipType.Premium then
		multi *= 1.15
	end

	-- Permanent Upgrades Check
	local upgrades = player:FindFirstChild("Upgrades")
	local cashUpgrade = upgrades and upgrades:FindFirstChild("Cash")
	if cashUpgrade then
		local cashUpgradeLvl = cashUpgrade.Value
		multi *= (1 + (Upgrades.Cash.amount * cashUpgradeLvl))
	end

	return multi
end

function Functions.getBaseMPS(player)
	local baseMps = 0
	local tycoon = Functions.getOwnerTycoon(player)

	if tycoon then
		local purchased = tycoon:FindFirstChild("PurchasedObjects")
		if purchased then
			for _, obj in ipairs(purchased:GetChildren()) do
				local incomeAttr = obj:GetAttribute("Income")
				if incomeAttr then
					local income = Functions.ShortToLong(incomeAttr)
					baseMps += income
				end
			end
		end
	end
	return baseMps
end

function Functions.getMPS(player)
	return Functions.getBaseMPS(player) * Functions.getMulti(player)
end

local killRewardsTable = {5000, 10000, 25000, 50000, 100000}
function Functions.killReward(player)
	local baseMps = Functions.getBaseMPS(player)
	local reward = killRewardsTable[1] 
	local wealthScore = baseMps * 5 

	for _, val in ipairs(killRewardsTable) do
		if wealthScore >= val then
			reward = val
		end
	end

	return reward
end

function Functions.getAmount(player, packType)
	local life = 0

	if _G.GetPlayerData then
		local playerData = _G.GetPlayerData(player)
		if playerData then
			life = playerData:Get("Life") or 0
		end
	end

	if life == 0 then
		local leaderstats = player:FindFirstChild("leaderstats")
		if leaderstats and leaderstats:FindFirstChild("Life") then
			local cleanLife = string.gsub(tostring(leaderstats.Life.Value), "%D", "")
			life = tonumber(cleanLife) or 0
		end
	end

	local baseSmall, baseMedium, baseLarge = 500, 2500, 5000
	local multipliers = {
		[0] = 1,
		[1] = 5,
		[2] = 20,
		[3] = 30,
		[4] = 60,
		[5] = 120,
		[6] = 240,
		[7] = 480,
		[8] = 960,
		[9] = 1500,
		[10] = 2200,
	}

	local multiplier = multipliers[life]
	if not multiplier then
		multiplier = multipliers[10] * (1.1 ^ (life - 10))
	end

	local finalSmall = math.floor(baseSmall * multiplier)
	local finalMedium = math.floor(baseMedium * multiplier)
	local finalLarge = math.floor(baseLarge * multiplier)

	if packType == "All" then
		return finalSmall, finalMedium, finalLarge
	elseif packType == "Small" then
		return finalSmall
	elseif packType == "Medium" then
		return finalMedium
	elseif packType == "Large" then
		return finalLarge
	end

	return 0, 0, 0
end

function Functions.getCashProduct(player, amount)
	local s, m, l = Functions.getAmount(player, "All")
	if amount <= s then
		return "SmallCashPack"
	elseif amount <= m then
		return "MediumCashPack"
	else
		return "LargeCashPack"
	end
end

function Functions.getDiamondProduct(player, amount)
	if amount < 250 then
		return "SmallDiamondPack"
	elseif amount < 750 then
		return "MediumDiamondPack"
	else
		return "LargeDiamondPack"
	end
end

function Functions.Ordinal(number)
	local n = tonumber(number)
	if not n or n == 0 then
		return tostring(number)
	end
	local lastDigit = n % 10
	local lastTwo = n % 100

	if lastTwo >= 11 and lastTwo <= 13 then
		return n .. "th"
	elseif lastDigit == 1 then
		return n .. "st"
	elseif lastDigit == 2 then
		return n .. "nd"
	elseif lastDigit == 3 then
		return n .. "rd"
	else
		return n .. "th"
	end
end

return Functions