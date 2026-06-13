local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local purchaseEvent = Remotes:WaitForChild("Purchase")
local ObjectUtils = require(script.Parent:WaitForChild("ObjectUtils"))
local IDs = require(Modules.IDs)
local Functions = require(Modules.Functions)

local ServerTycoons = ServerStorage:WaitForChild("Tycoons")
local PurchaseController = {}

local function getPlayerTycoon(player) 
	return Functions.getOwnerTycoon(player) 
end

local function checkDependency(tycoon, dependencyName, buttonName)
	if not dependencyName or dependencyName == "" then
		return true
	end
	local purchased = tycoon:FindFirstChild("PurchasedObjects")
	if not purchased then
		return false
	end

	if purchased:FindFirstChild(dependencyName) then
		return true
	end

	local targetSlot = 0
	if string.sub(buttonName, -3) == "_P1" then
		targetSlot = 1
	elseif string.sub(buttonName, -3) == "_P2" then
		targetSlot = 2
	end

	local baseDepName = dependencyName
	if string.sub(dependencyName, -3) == "_P1" or string.sub(dependencyName, -3) == "_P2" then
		baseDepName = string.sub(dependencyName, 1, -4)
	end

	if targetSlot > 0 then
		return purchased:FindFirstChild(baseDepName .. "_P" .. targetSlot) ~= nil
	else
		return purchased:FindFirstChild(baseDepName) or purchased:FindFirstChild(baseDepName .. "_P1") or purchased:FindFirstChild(baseDepName .. "_P2") ~= nil
	end
end

local function onPurchase(player, buttonPart, isForced)
	if not buttonPart or not buttonPart:IsDescendantOf(workspace) then
		return
	end

	local tycoon = getPlayerTycoon(player)
	if not tycoon or not buttonPart:IsDescendantOf(tycoon) then
		return
	end

	local isShared = buttonPart:GetAttribute("IsShared") or false
	local owner1 = tycoon:FindFirstChild("Owner1")
	local owner2 = tycoon:FindFirstChild("Owner2")
	local isOwner1 = (owner1 and owner1.Value == player)
	local isOwner2 = (owner2 and owner2.Value == player)

	if not isShared then
		if string.sub(buttonPart.Name, -3) == "_P1" and not isOwner1 then
			return
		end
		if string.sub(buttonPart.Name, -3) == "_P2" and not isOwner2 then
			return
		end
	end

	local btnPosition = buttonPart:IsA("Model") and (buttonPart.PrimaryPart and buttonPart.PrimaryPart.Position or buttonPart:GetPivot().Position) or buttonPart.Position
	if btnPosition and not isForced then
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root then
			local dist = (root.Position - btnPosition).Magnitude
			if dist > 35 then
				return
			end
		end
	end

	local playerData = _G.GetPlayerData(player) 
	if not playerData then
		return
	end
	
	local rebirthReq = buttonPart:GetAttribute("Rebirth") or 0
	local currentLife = playerData:Get("Life") or 0
	if currentLife < rebirthReq and not isForced then
		return 
	end

	local rawPrice = buttonPart:GetAttribute("Price") or 0
	local price = type(rawPrice) == "string" and Functions.ShortToLong(rawPrice) or tonumber(rawPrice) or 0

	local currencyAttr = buttonPart:GetAttribute("Currency")
	local currency = "Cash"
	if currencyAttr then
		local lowerCur = string.lower(tostring(currencyAttr))
		if lowerCur == "diamond" or lowerCur == "diamonds" then
			currency = "Diamonds"
		elseif lowerCur == "robux" then
			currency = "Robux"
		end
	end

	local rawObject = buttonPart:GetAttribute("Object")
	local objectName = rawObject and tostring(rawObject) or buttonPart.Name
	local baseObjectName = objectName
	local gpKey = buttonPart:GetAttribute("GamepassKey")

	if string.sub(objectName, -3) == "_P1" or string.sub(objectName, -3) == "_P2" then
		baseObjectName = string.sub(objectName, 1, -4)
	end

	local isPermanentItem = false
	if currency == "Diamonds" or currency == "Robux" then
		isPermanentItem = true
	end
	if IDs.Buttons and (IDs.Buttons[baseObjectName] or IDs.Buttons[objectName]) then
		isPermanentItem = true
	end

	local alreadyOwned = playerData.Stores.Permanent:Get({})[baseObjectName] or false

	if currency == "Robux" and not isForced and not alreadyOwned then
		local gpID = IDs.Gamepasses and gpKey and IDs.Gamepasses[gpKey]
		if gpID then
			MarketplaceService:PromptGamePassPurchase(player, gpID)
			return
		end

		local productID = (IDs.Buttons and IDs.Buttons[baseObjectName]) or (IDs.DevProducts and IDs.DevProducts[baseObjectName]) or buttonPart:GetAttribute("ProductId")
		if productID then
			MarketplaceService:PromptProductPurchase(player, productID)
			return
		end
		return
	end

	if alreadyOwned then
		price = 0
	end

	local depName = buttonPart:GetAttribute("Dependency")
	if not checkDependency(tycoon, depName, buttonPart.Name) then
		return
	end

	if currency ~= "Robux" and not isForced and not alreadyOwned then
		if currency == "Cash" then
			if playerData:Get("Cash") >= price then
				playerData:AddCash(-price)
			else
				purchaseEvent:FireClient(player, "Failed", "Cash", price - playerData:Get("Cash"))
				return
			end
		elseif currency == "Diamonds" then
			if playerData:Get("Diamonds") >= price then
				playerData:AddDiamond(-price) 
			else
				purchaseEvent:FireClient(player, "Failed", "Diamond", price - playerData:Get("Diamonds"))
				return
			end
		end
	end

	local serverTycoon = ServerTycoons:FindFirstChild(tycoon.Name)
	local serverBlueprintFolder = serverTycoon and serverTycoon:FindFirstChild("Blueprints")
	local purchasedFolder = tycoon:WaitForChild("PurchasedObjects")

	local targetObjectTemplate = serverBlueprintFolder and (serverBlueprintFolder:FindFirstChild(objectName) or serverBlueprintFolder:FindFirstChild(baseObjectName))

	if targetObjectTemplate then
		local newObject = targetObjectTemplate:Clone()
		newObject.Name = objectName 
		newObject.Parent = purchasedFolder
		newObject:SetAttribute("IsShared", isShared)
	else
		local virtualFlag = Instance.new("BoolValue")
		virtualFlag.Name = objectName
		virtualFlag.Parent = purchasedFolder
		virtualFlag:SetAttribute("IsShared", isShared)
	end

	if isPermanentItem then
		playerData:SetPermanentOwned(baseObjectName, true)
	end

	playerData:SaveTycoonButton(baseObjectName, isShared)

	if isShared then
		local partner = nil
		if isOwner1 and owner2 and owner2.Value then
			partner = owner2.Value
		elseif isOwner2 and owner1 and owner1.Value then
			partner = owner1.Value
		end

		if partner and partner:IsA("Player") then
			local partnerData = _G.GetPlayerData(partner)
			if partnerData then
				partnerData:SaveTycoonButton(baseObjectName, true)
			end
		end
	end

	buttonPart:Destroy()
	purchaseEvent:FireClient(player, "Success", currency, price, buttonPart:GetAttribute("Title") or buttonPart.Name)
	if type(_G.TrackQuest) == "function" then
		_G.TrackQuest(player, "BuyStuff")
	end

	ObjectUtils.UpdateButtons(tycoon, playerData)
end
purchaseEvent.OnServerEvent:Connect(onPurchase)

local function GrantRobuxItem(player, id, isGamepass)
	local tycoon = getPlayerTycoon(player)
	if not tycoon then
		return
	end
	local buttonsFolder = tycoon:FindFirstChild("Buttons")
	if not buttonsFolder then
		return
	end

	for _, button in pairs(buttonsFolder:GetChildren()) do
		local matched = false
		local btnName = button.Name
		local objAttr = button:GetAttribute("Object") or btnName
		local gpKey = button:GetAttribute("GamepassKey")

		if isGamepass then
			if gpKey and IDs.Gamepasses and IDs.Gamepasses[gpKey] == id then
				matched = true
			elseif IDs.Gamepasses and IDs.Gamepasses[btnName] == id then
				matched = true
			end
		else
			if IDs.DevProducts and (IDs.DevProducts[objAttr] == id or IDs.DevProducts[btnName] == id) then
				matched = true
			elseif IDs.Buttons and IDs.Buttons[objAttr] == id then
				matched = true 
			elseif button:GetAttribute("ProductId") == id then
				matched = true
			end
		end

		if matched then
			onPurchase(player, button, true) 
			return
		end
	end
end

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, wasPurchased)
	if wasPurchased then
		GrantRobuxItem(player, passId, true)
	end
end)

_G.GrantRobuxTycoonItem = function(player, id, isGamepass)
	GrantRobuxItem(player, id, isGamepass)
end

return PurchaseController