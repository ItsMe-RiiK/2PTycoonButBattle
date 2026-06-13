local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Functions = require(Modules:WaitForChild("Functions"))

local itemsFolder = ReplicatedStorage:WaitForChild("Items")
local arrowTemplate = itemsFolder:WaitForChild("Arrow")

local CASH_STAT_NAME = "Cash" 
local MAX_PURCHASES_FOR_CLICK_GUIDE = 5

local MANUAL_DROPPER_NAMES = {
	"ClickDropper1",
	"ClickDropper2",
	"ClickDropper3",
	"ClickDropper4",
	"ClickDropper5"
}

local mainBeam = arrowTemplate:Clone()
mainBeam.Enabled = false

local playerAttachment = Instance.new("Attachment")
playerAttachment.Name = "PathfindingRoot"

local targetAttachment = Instance.new("Attachment")
targetAttachment.Name = "PathfindingTarget"
targetAttachment.Parent = Workspace.Terrain
mainBeam.Attachment0 = playerAttachment
mainBeam.Attachment1 = targetAttachment

local gateBeams = {} 

local function getPlayerRebirths()
	local leaderstats = player:FindFirstChild("leaderstats")
	if leaderstats and leaderstats:FindFirstChild("Life") then
		local cleanLife = string.gsub(tostring(leaderstats.Life.Value), "%D", "")
		return tonumber(cleanLife) or 0 
	end
	return 0
end

local function getPlayerCash()
	local ls = player:FindFirstChild("leaderstats")
	local cashVal = ls and ls:FindFirstChild(CASH_STAT_NAME)
	if not cashVal then
		return 0
	end
	if type(cashVal.Value) == "string" then
		return Functions.ShortToLong(cashVal.Value) 
	end
	return cashVal.Value
end

local function getCheapestButton(tycoon)
	local buttonsFolder = tycoon:FindFirstChild("Buttons")
	if not buttonsFolder then
		return nil, 0
	end

	local owner1 = tycoon:FindFirstChild("Owner1")
	local isP1 = (owner1 and owner1.Value == player)

	local cheapestBtn = nil
	local minPrice = math.huge

	for _, btn in ipairs(buttonsFolder:GetChildren()) do
		if btn:GetAttribute("Currency") == "Robux" or btn:GetAttribute("IsRobux") == true or btn:GetAttribute("Currency") == "Diamond" then
			continue
		end

		local headPart = btn:FindFirstChild("Head") or btn:FindFirstChildWhichIsA("BasePart")
		if not headPart then
			continue
		end

		local btnName = btn.Name
		local isShared = btn:GetAttribute("IsShared")
		local validForMe = false

		if isShared then
			validForMe = true
		elseif isP1 and string.sub(btnName, -3) ~= "_P2" then
			validForMe = true
		elseif not isP1 and string.sub(btnName, -3) ~= "_P1" then
			validForMe = true 
		end

		if validForMe then
			local rawPrice = btn:GetAttribute("Price")
			local numericPrice = type(rawPrice) == "string" and Functions.ShortToLong(rawPrice) or tonumber(rawPrice) or 0

			if numericPrice < minPrice then
				minPrice = numericPrice
				cheapestBtn = btn
			end
		end
	end
	return cheapestBtn, minPrice
end

local function getMyCollector(tycoon, isP1)
	local slotStr = isP1 and "P1" or "P2"
	local folders = {tycoon:FindFirstChild("Essentials"), tycoon:FindFirstChild("PurchasedObjects")}

	for _, folder in ipairs(folders) do
		if folder then
			for _, model in ipairs(folder:GetChildren()) do
				if model:IsA("Model") and model:FindFirstChild("BufferedCash") and model:FindFirstChild("Touch") then
					local name = model.Name
					if string.sub(name, -2) == slotStr or not string.match(name, "P[12]$") then
						return model
					end
				end
			end
		end
	end
	return nil
end

local function getManualClicker(tycoon, isP1)
	local slotStr = isP1 and "_P1" or "_P2"
	local purchased = tycoon:FindFirstChild("PurchasedObjects")

	local closestClickerPart = nil
	local minDistance = math.huge

	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return nil
	end
	local hrpPos = hrp.Position

	if purchased then
		for _, model in ipairs(purchased:GetChildren()) do

			local isClickerMachine = false
			for _, allowedName in ipairs(MANUAL_DROPPER_NAMES) do
				if model.Name == allowedName .. slotStr or model.Name == allowedName then
					isClickerMachine = true
					break
				end
			end

			if isClickerMachine then
				local targetPart = nil

				for _, desc in ipairs(model:GetDescendants()) do
					if desc:IsA("ProximityPrompt") and desc.Enabled == true then
						targetPart = desc.Parent
						break
					elseif desc:IsA("ClickDetector") and desc.MaxActivationDistance > 0 then
						targetPart = desc.Parent
						break
					end
				end

				if not targetPart then
					targetPart = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
				end

				if targetPart then
					local targetPos = nil

					if targetPart:IsA("BasePart") then
						targetPos = targetPart.Position
					elseif targetPart:IsA("Attachment") then
						targetPos = targetPart.WorldPosition
					elseif targetPart:IsA("Model") then
						targetPos = targetPart:GetPivot().Position
					end

					if targetPos then
						local dist = (targetPos - hrpPos).Magnitude
						if dist < minDistance then
							minDistance = dist
							closestClickerPart = targetPart
						end
					end
				end
			end
		end
	end
	return closestClickerPart
end

local function getClosestFlag(hrp)
	local flagFolder = Workspace:FindFirstChild("Flag")
	if not flagFolder then
		return nil
	end
	local closestFlagZone = nil
	local minDistance = math.huge
	local myTeamName = player.Team and player.Team.Name

	for _, flagModel in ipairs(flagFolder:GetChildren()) do
		if flagModel:GetAttribute("OwnerTeam") == myTeamName and (flagModel:GetAttribute("Progress") or 0) >= 1 then
			continue 
		end
		local zone = flagModel:FindFirstChild("Zone") or flagModel.PrimaryPart
		if zone then
			local dist = (hrp.Position - zone.Position).Magnitude
			if dist < minDistance then
				minDistance = dist; closestFlagZone = zone
			end
		end
	end
	return closestFlagZone
end

local cachedTycoon = nil
task.spawn(function()
	while task.wait(1) do 
		local character = player.Character
		local hrp = character and character:FindFirstChild("HumanoidRootPart")
		if not hrp then
			mainBeam.Enabled = false 
			for _, b in pairs(gateBeams) do
				b.Enabled = false
			end
			continue 
		end

		if playerAttachment.Parent ~= hrp then
			playerAttachment.Parent = hrp
			mainBeam.Parent = hrp
		end

		if not cachedTycoon or not cachedTycoon.Parent then
			cachedTycoon = Functions.getOwnerTycoon(player) 
		end

		if player.Team then
			local teamColor = player.TeamColor.Color
			mainBeam.Color = ColorSequence.new(teamColor)
			for _, beam in pairs(gateBeams) do
				beam.Color = ColorSequence.new(teamColor)
			end
		end

		if not cachedTycoon then
			local availableData = Functions.getAvailableTycoons()
			local currentGates = {}

			for _, data in ipairs(availableData) do
				for _, gatePart in ipairs(data.Gates) do
					currentGates[gatePart] = true
					if not gateBeams[gatePart] then
						local targetAtt = gatePart:FindFirstChildWhichIsA("Attachment")
						if targetAtt then
							local nb = arrowTemplate:Clone()
							nb.Attachment0 = playerAttachment
							nb.Attachment1 = targetAtt
							nb.Parent = hrp
							nb.Enabled = true
							gateBeams[gatePart] = nb
						end
					else
						gateBeams[gatePart].Enabled = true
					end
				end
			end

			for gp, beam in pairs(gateBeams) do
				if not currentGates[gp] then
					beam:Destroy()
					gateBeams[gp] = nil
				end
			end
			mainBeam.Enabled = false
		else
			for gp, beam in pairs(gateBeams) do
				beam:Destroy()
			end
			table.clear(gateBeams)
			
			if player:GetAttribute("PathfindingEnabled") == false then
				mainBeam.Enabled = false
				continue
			end

			local owner1 = cachedTycoon:FindFirstChild("Owner1")
			local isP1 = (owner1 and owner1.Value == player)
			local mySlot = isP1 and 1 or 2
			local isAutoActive = cachedTycoon:GetAttribute("AutoCollectActive" .. mySlot) == true
			local purchasedObjects = cachedTycoon:FindFirstChild("PurchasedObjects")
			local purchasedCount = purchasedObjects and #purchasedObjects:GetChildren() or 0
			local cash = getPlayerCash()
			local cheapestBtn, price = getCheapestButton(cachedTycoon)
			local currentTargetPart = nil

			if cheapestBtn then
				local myCollector = getMyCollector(cachedTycoon, isP1)
				local bufferedCash = (myCollector and myCollector.BufferedCash.Value) or 0

				if price == 0 or cash >= price then
					currentTargetPart = cheapestBtn:FindFirstChild("Head") or cheapestBtn:FindFirstChildWhichIsA("BasePart")

				elseif (cash + bufferedCash) >= price and bufferedCash > 0 and not isAutoActive then
					currentTargetPart = myCollector.Touch

				else
					local myClicker = getManualClicker(cachedTycoon, isP1)
					local closestFlag = getClosestFlag(hrp)

					if myClicker and purchasedCount <= MAX_PURCHASES_FOR_CLICK_GUIDE then
						currentTargetPart = myClicker

					elseif closestFlag then
						currentTargetPart = closestFlag

					elseif myCollector and bufferedCash > 0 and not isAutoActive then
						currentTargetPart = myCollector.Touch

					elseif myClicker then
						currentTargetPart = myClicker
					end
				end
			else
				currentTargetPart = getClosestFlag(hrp)
			end

			if currentTargetPart then
				local existingAtt = currentTargetPart:FindFirstChildWhichIsA("Attachment")
				if existingAtt then
					targetAttachment.WorldPosition = existingAtt.WorldPosition
				else
					if currentTargetPart:IsA("Model") then
						targetAttachment.WorldPosition = currentTargetPart:GetPivot().Position
					else
						targetAttachment.WorldPosition = currentTargetPart.Position
					end
				end
				mainBeam.Enabled = true
			else
				mainBeam.Enabled = false
			end
		end
	end
end)