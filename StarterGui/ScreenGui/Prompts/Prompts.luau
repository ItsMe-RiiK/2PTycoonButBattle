local Prompt = {}
Prompt.__index = Prompt

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

local LocalPlayer = Players.LocalPlayer
local ModuleScripts = ReplicatedStorage:WaitForChild("Modules")
local UIParent = script.Parent

local Rebirths = require(ModuleScripts:WaitForChild("RebirthConfig"))
local Functions = require(ModuleScripts:WaitForChild("Functions"))
local Upgrades = require(ModuleScripts:WaitForChild("UpgradeConfig"))

local SoundsContainer = script.Parent 
local function playSound(soundName)
	local sound = SoundsContainer:FindFirstChild(soundName)
	if sound then
		local clone = sound:Clone()
		clone.Parent = SoundsContainer
		clone:Play()
		Debris:AddItem(clone, 3)
	else
	end
end

Prompt.Texts = {} 
function Prompt.rebirth(life)
	playSound("Rebirth")
	return "Rebirth Successful! Now at <font color=\"#ffaa00\"><stroke color=\"#a56b00\" thickness=\"1.5\" transparency=\"0\">"
		.. life .. "</stroke></font> Life"
end

function Prompt.rebirthPoints(amount)
	playSound("Reward")
	return "You gained <font color=\"#00FFFF\"><stroke color=\"#008888\" thickness=\"1.5\" transparency=\"0\">+" 
		.. amount .. " Rebirth Points</stroke></font>!"
end

function Prompt.purchase(item, price)
	playSound("Purchase") 
	return "You bought a <font color=\"#ffaa00\"><stroke color=\"#a56b00\" thickness=\"1.5\" transparency=\"0\">"
		.. tostring(item) .. "</stroke></font> for <font color=\"#55ff00\"><stroke color=\"#2d8600\" thickness=\"1.5\" transparency=\"0\">$"
		.. tostring(price) .. "</stroke></font>"
end

function Prompt.purchaseDiamond(item, price)
	playSound("Purchase") 
	if price == "FREE" or price == "0" or price == 0 then
		return "You claimed <font color=\"#ffaa00\"><stroke color=\"#a56b00\" thickness=\"1.5\" transparency=\"0\">"
			.. tostring(item) .. "</stroke></font> for <font color=\"#55ff00\"><stroke color=\"#2d8600\" thickness=\"1.5\" transparency=\"0\">FREE!</stroke></font>"
	end
	return "You bought a <font color=\"#ffaa00\"><stroke color=\"#a56b00\" thickness=\"1.5\" transparency=\"0\">"
		.. tostring(item) .. "</stroke></font> for <font color=\"#55aaff\"><stroke color=\"#2a537d\" thickness=\"1.5\" transparency=\"0\">"
		.. tostring(price) .. " Diamonds</stroke></font> 💎"
end

function Prompt.purchaseRobux(item, price)
	playSound("Purchase") 
	if price == "FREE" or price == "0" or price == 0 then
		return "You claimed <font color=\"#ffaa00\"><stroke color=\"#a56b00\" thickness=\"1.5\" transparency=\"0\">"
			.. tostring(item) .. "</stroke></font> for <font color=\"#55ff00\"><stroke color=\"#2d8600\" thickness=\"1.5\" transparency=\"0\">FREE!</stroke></font>"
	end
	return "You bought a <font color=\"#ffaa00\"><stroke color=\"#a56b00\" thickness=\"1.5\" transparency=\"0\">"
		.. tostring(item) .. "</stroke></font> for <font color=\"#ffffff\"><stroke color=\"#00aa00\" thickness=\"1.5\" transparency=\"0\"> "
		.. tostring(price) .. " Robux</stroke></font>"
end

Prompt.Upgrade = {}
function Prompt.Upgrade.WalkSpeed(value)
	playSound("Reward")
	return "+" .. math.floor(value)
		.. "<font color=\"#00aaff\"><stroke color=\"#0069af\" thickness=\"1.5\" transparency=\"0\"> WalkSpeed</stroke></font>"
end
function Prompt.Upgrade.Health(value)
	playSound("Reward")
	return "+" .. math.floor(value)
		.. "<font color=\"#ff0004\"><stroke color=\"#8c0000\" thickness=\"1.5\" transparency=\"0\"> Health</stroke></font>"
end
function Prompt.Upgrade.Ammo(value)
	playSound("Reward")
	return "+" .. math.floor(value * 100) 
		.. "% <font color=\"#ffbe32\"><stroke color=\"#966e1d\" thickness=\"1.5\" transparency=\"0\"> Ammo</stroke></font>"
end
function Prompt.Upgrade.Cash(value)
	playSound("Reward")
	return "+" .. math.floor(value * 100) 
		.. "% <font color=\"#55ff00\"><stroke color=\"#2d8600\" thickness=\"1.5\" transparency=\"0\"> Cash</stroke></font>"
end


function Prompt.flagCaptured(flagName, teamColorHex, teamName)
	return "<font color=\"#"..teamColorHex.."\"><stroke color=\"#323232\" thickness=\"1.5\" transparency=\"0\">"..teamName.."</stroke></font> Captured <font color=\"#ffaa00\"><stroke color=\"#a56b00\" thickness=\"1.5\" transparency=\"0\">"..flagName.."</stroke></font>!"
end

function Prompt.groupInvite(bonusPercent)
	return "Thumbs up 👍 the game & join our group for <font color=\"#55ff00\"><stroke color=\"#2d8600\" thickness=\"1.5\" transparency=\"0\">+"..bonusPercent.."% Income!</stroke></font>"
end

function Prompt.flagStatus(statusType, flagName, multiplier)
	if statusType == "Single" then
		return "Controlling <font color=\"#ffaa00\"><stroke color=\"#a56b00\" thickness=\"1.5\" transparency=\"0\">"..flagName.."</stroke></font> (+"..multiplier.."% Cash)"
	elseif statusType == "All" then
		return "Controlling <font color=\"#ffaa00\"><stroke color=\"#a56b00\" thickness=\"1.5\" transparency=\"0\">Both Flags</stroke></font> (+"..multiplier.."% Cash)"
	end
end

function Prompt.collectionDiamond(amount)
	playSound("Collect")
	return string.format('+%s <font color="#55aaff">Diamonds</font> 💎', tostring(amount))
end

function Prompt.funds(missingAmount)
	playSound("Error")
	return "You need another <font color=\"#55ff00\"><stroke color=\"#2d8600\" thickness=\"1.5\" transparency=\"0\">$"
		.. tostring(missingAmount) .. "</stroke></font> to buy this."
end

function Prompt.diamondFunds(missingAmount)
	playSound("Error")
	return "You need another <font color=\"#55aaff\"><stroke color=\"#2a537d\" thickness=\"1.5\" transparency=\"0\">"
		.. tostring(missingAmount) .. " Diamonds</stroke></font> to buy this."
end

function Prompt.flagLost(flagName)
	return "<font color=\"#ff0000\"><stroke color=\"#550000\" thickness=\"1.5\" transparency=\"0\">Lost Control</stroke></font> of "..flagName.." Bonus!"
end

function Prompt.collection(amount)
	return "+<font color=\"#55ff00\"><stroke color=\"#2d8600\" thickness=\"1.5\" transparency=\"0\">$"
		.. Functions.Format(amount) .. "</stroke></font>"
end

function Prompt.airdropSpawn()
	playSound("Warning")
	return "An <font color=\"#ffaa00\"><stroke color=\"#a56b00\" thickness=\"1.5\" transparency=\"0\">airdrop</stroke></font> has spawned!"
end

function Prompt.airdropClaimed(amount)
	return "You looted the <font color=\"#ffaa00\"><stroke color=\"#a56b00\" thickness=\"1.5\" transparency=\"0\">Airdrop</stroke></font>! <font color=\"#55ff00\"><stroke color=\"#2d8600\" thickness=\"1.5\" transparency=\"0\">+$" .. Functions.Format(amount) .. "</stroke></font>"
end

function Prompt.RainStart(buyerName)
	playSound("Warning")
	local name
	if typeof(buyerName) == "Instance" then
		name = buyerName.Name
	else
		name = buyerName or "Someone"
	end
	return "<font color=\"#ffaa00\"><b>" .. name .. "</b></font> has summoned an <font color=\"#2050ff\"><stroke color=\"#550000\" thickness=\"2\">AIRDROP RAIN!</stroke></font>"
end

function Prompt.nukeIncoming(buyerName, timeLeft)
	local color = "#ff0000"
	if timeLeft <= 3 then
		color = "#ffffff"
	end

	return "<font color='#ff0000'><b>☢️ TACTICAL NUKE ☢️</b></font><br/>" 
		.. "Launched by: <b>" .. buyerName .. "</b><br/>"
		.. "Impact in: <font color='"..color.."'><b>" .. timeLeft .. "</b></font>"
end

function Prompt.nukeSummary(killCount, totalMoney)
	playSound("Reward")
	return "<font color=\"#ff0000\" size=\"18\"><b>☢️ NUKE REPORT ☢️</b></font><br/>" 
		.. "Eliminated: <font color=\"#ffaa00\"><b>" .. tostring(killCount) .. " Players</b></font><br/>"
		.. "Earned: <font color=\"#55ff00\"><b>$" .. Functions.Format(totalMoney) .. "</b></font>"
end


function Prompt.kill(victimName)
	return "You killed <font color=\"#ffaa00\"><stroke color=\"#a56b00\" thickness=\"1.5\" transparency=\"0\">" .. victimName .. "</stroke></font>"
end

function Prompt.death(killerName)
	return "You were killed by <font color=\"#ffaa00\"><stroke color=\"#a56b00\" thickness=\"1.5\" transparency=\"0\">" .. killerName .. "</stroke></font>"
end	

function Prompt.invalidCode()
	return "<font color=\"#ff0000\"><stroke color=\"#550000\" thickness=\"1.5\" transparency=\"0\">Invalid code</stroke></font>"
end

function Prompt.expiredCode()
	return "<font color=\"#ff0000\"><stroke color=\"#550000\" thickness=\"1.5\" transparency=\"0\">Code expired</stroke></font>"
end

function Prompt.usedCode()
	return "<font color=\"#ff0000\"><stroke color=\"#550000\" thickness=\"1.5\" transparency=\"0\">Code already redeemed</stroke></font>"
end

function Prompt.claimedCode(amount)
	playSound("Reward") 

	return "Code Redeemed! <font color=\"#55aaff\"><stroke color=\"#2a537d\" thickness=\"1.5\" transparency=\"0\">+" 
		.. tostring(amount) .. " Diamonds</stroke></font> 💎"
end

function Prompt.booster()
	playSound("TeslaOn")
	return "<font color=\"#ffaa00\"><stroke color=\"#a56b00\" thickness=\"1.5\" transparency=\"0\">Cash Booster</stroke></font> +3m"
end

function Prompt.boosterExpired()
	playSound("TeslaOff")
	return "<font color=\"#ff0000\"><stroke color=\"#550000\" thickness=\"1.5\" transparency=\"0\">Cash Booster Ran Out of Fuel!\n</stroke></font>"
end

function Prompt.weaponBroke(weaponName)
	return "<font color=\"#ff0000\"><stroke color=\"#550000\" thickness=\"1.5\" transparency=\"0\">" .. weaponName .. " Broke!</stroke></font> <br/> Out of ammo."
end

function Prompt.loadoutEquipped()
	return "Loadout <font color=\"#55ff00\"><stroke color=\"#2d8600\" thickness=\"1.5\" transparency=\"0\">Equipped!</stroke></font>"
end

function Prompt.loadoutReset()
	return "Loadout <font color=\"#ffaa00\"><stroke color=\"#a56b00\" thickness=\"1.5\" transparency=\"0\">Reset!</stroke></font>"
end

function Prompt.loadoutSlotUnlocked(price)
	playSound("Purchase") 
	return "Slot <font color=\"#ffaa00\"><stroke color=\"#a56b00\" thickness=\"1.5\" transparency=\"0\">Unlocked</stroke></font> for <font color=\"#55aaff\"><stroke color=\"#2a537d\" thickness=\"1.5\" transparency=\"0\">" .. tostring(price) .. " Diamonds</stroke></font> 💎"
end

function Prompt.claimFirst()
	playSound("Error")
	return "<font color=\"#ff0000\"><stroke color=\"#550000\" thickness=\"1.5\" transparency=\"0\"> Claim a Tycoon First!</stroke></font>"
end

function Prompt.baseAttack()
	return "<font color=\"#00aaff\"><stroke color=\"#00557f\" thickness=\"1.5\" transparency=\"0\">Forcefield is Under Attack!</stroke></font> <br/> Someone attacking your base"
end

function Prompt.baseDown()
	return "<font color=\"#00aaff\"><stroke color=\"#00557f\" thickness=\"1.5\" transparency=\"0\">Forcefield Down!</stroke></font> <br/> Your base is vulnerable!"
end

function Prompt.diamondSpawn()
	playSound("Warning") 
	return "A cluster of <font color=\"#55aaff\"><stroke color=\"#2a537d\" thickness=\"1.5\" transparency=\"0\">Diamonds</stroke></font> 💎 has appeared in the <font color=\"#ffaa00\"><stroke color=\"#a56b00\" thickness=\"1.5\" transparency=\"0\">Cave!</stroke></font>"
end

function Prompt.antiCheat(seconds)
	return "<font color=\"#ff0000\" size=\"14\"><b>AntiCheat Warning</b></font><br/>Action Blocked. Frozen for: <font color=\"#ffaa00\"><b>" .. seconds .. "s</b></font>"
end

function Prompt.flagClaimNeutral()
	playSound("Error")
	return "<font color=\"#ff0000\"><stroke color=\"#550000\" thickness=\"1.5\" transparency=\"0\"> Claim a Tycoon First!</stroke></font>"
end

return Prompt