local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local IDs = require(Modules:WaitForChild("IDs"))
local Functions = require(Modules:WaitForChild("Functions"))
local Prices = require(Modules:WaitForChild("Prices"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local DiamondPurchaseRemote = Remotes:WaitForChild("DiamondPurchase")
local PurchaseEvent = Remotes:WaitForChild("Purchase") 

local ServerEvents = ServerStorage:WaitForChild("BindEvent")
local TriggerRainEvent = ServerEvents:WaitForChild("Airdrop")
local TriggerSkipRebirth = ServerEvents:WaitForChild("SkipRebirth")
local TriggerResetStats = ServerEvents:WaitForChild("ResetStats")
local TriggerRefreshQuest = ServerEvents:WaitForChild("RefreshQuest")
local TriggerSkipDaily = ServerEvents:WaitForChild("SkipDaily")
local TriggerInstantClaimDailyPlayTime = ServerEvents:WaitForChild("InstantPlayTime")
local TriggerNuke = ServerEvents:WaitForChild("Nuke")

local processedReceipts = {}

local function getProductInfo(productId)
	if IDs.DevProducts then
		for name, id in pairs(IDs.DevProducts) do
			if id == productId then
				return name, "Consumable"
			end
		end
	end

	if IDs.Buttons then
		for name, id in pairs(IDs.Buttons) do
			if id == productId then
				return name, "PermanentButton"
			end
		end
	end

	return nil, nil
end

local function getGamepassName(passId)
	if IDs.Gamepasses then
		for name, id in pairs(IDs.Gamepasses) do
			if id == passId then
				return name
			end
		end
	end
	return nil
end

-- DevProduct
MarketplaceService.ProcessReceipt = function(receiptInfo)
	if processedReceipts[receiptInfo.PurchaseId] then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local playerData = _G.GetPlayerData(player)
	if not playerData then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local productId = receiptInfo.ProductId
	local productName, category = getProductInfo(productId)

	if productName then
		if category == "PermanentButton" then
			local buttonData = playerData.PermFolder:FindFirstChild(productName)
			if not (buttonData and buttonData.Value == true) then
				playerData:SetPermanentOwned(productName, true)
			end

			if type(_G.GrantRobuxTycoonItem) == "function" then
				_G.GrantRobuxTycoonItem(player, productId, false)
			end

			processedReceipts[receiptInfo.PurchaseId] = true
			return Enum.ProductPurchaseDecision.PurchaseGranted

		elseif category == "Consumable" then
			local smallCash, medCash, largeCash = Functions.getAmount(player, "All")

			if productName == "SmallCashPack" then
				playerData:AddCash(smallCash)
				processedReceipts[receiptInfo.PurchaseId] = true
				return Enum.ProductPurchaseDecision.PurchaseGranted

			elseif productName == "MediumCashPack" then
				playerData:AddCash(medCash)
				processedReceipts[receiptInfo.PurchaseId] = true
				return Enum.ProductPurchaseDecision.PurchaseGranted

			elseif productName == "LargeCashPack" then
				playerData:AddCash(largeCash)
				processedReceipts[receiptInfo.PurchaseId] = true
				return Enum.ProductPurchaseDecision.PurchaseGranted

			elseif productName == "SmallDiamondPack" then
				playerData:AddDiamond(250)
				processedReceipts[receiptInfo.PurchaseId] = true
				return Enum.ProductPurchaseDecision.PurchaseGranted

			elseif productName == "MediumDiamondPack" then
				playerData:AddDiamond(750)
				processedReceipts[receiptInfo.PurchaseId] = true
				return Enum.ProductPurchaseDecision.PurchaseGranted

			elseif productName == "LargeDiamondPack" then
				playerData:AddDiamond(3000)
				processedReceipts[receiptInfo.PurchaseId] = true
				return Enum.ProductPurchaseDecision.PurchaseGranted

			elseif productName == "Airdrop" then
				TriggerRainEvent:Fire(player.Name)	
				processedReceipts[receiptInfo.PurchaseId] = true
				return Enum.ProductPurchaseDecision.PurchaseGranted

			elseif productName == "RefreshQuest" then
				TriggerRefreshQuest:Fire(player)
				processedReceipts[receiptInfo.PurchaseId] = true
				return Enum.ProductPurchaseDecision.PurchaseGranted
			elseif productName == "SkipDailyLogin" then
				TriggerSkipDaily:Fire(player)
				processedReceipts[receiptInfo.PurchaseId] = true
				return Enum.ProductPurchaseDecision.PurchaseGranted

			elseif productName == "SkipRebirth" then
				local myTycoon = Functions.getOwnerTycoon(player)
				if not myTycoon then
					return Enum.ProductPurchaseDecision.NotProcessedYet
				end

				TriggerSkipRebirth:Fire(player)
				processedReceipts[receiptInfo.PurchaseId] = true
				return Enum.ProductPurchaseDecision.PurchaseGranted

			elseif productName == "ResetUpgrade" then
				TriggerResetStats:Fire(player)
				processedReceipts[receiptInfo.PurchaseId] = true
				return Enum.ProductPurchaseDecision.PurchaseGranted

			elseif productName == "InstantClaimDailyPlaytime" then
				TriggerInstantClaimDailyPlayTime:Fire(player)
				processedReceipts[receiptInfo.PurchaseId] = true
				return Enum.ProductPurchaseDecision.PurchaseGranted

			elseif productName == "Nuke" then
				TriggerNuke:Fire(player)
				processedReceipts[receiptInfo.PurchaseId] = true
				return Enum.ProductPurchaseDecision.PurchaseGranted
			end
		end
	end
	return Enum.ProductPurchaseDecision.NotProcessedYet 
end

-- 2. HANDLER GAMEPASS & SUBSCRIPTION (SAAT GAME DIMULAI)
local function onGamepassFinished(player, passId, wasPurchased)
	if wasPurchased then
		local passName = getGamepassName(passId)
		if passName then
			local playerData = _G.GetPlayerData(player)
			if playerData then
				playerData:SetPassOwned(passName, true)
			end
		end
	end
end

MarketplaceService.PromptGamePassPurchaseFinished:Connect(onGamepassFinished)

MarketplaceService.PromptSubscriptionPurchaseFinished:Connect(function(player, subscriptionId, wasPurchased)
	if wasPurchased then
		local subName = nil
		if IDs.Subscriptions then
			for name, id in pairs(IDs.Subscriptions) do
				if id == subscriptionId then
					subName = name
					break
				end
			end
		end

		if subName then
			local playerData = _G.GetPlayerData(player)
			if playerData then
				playerData:SetPassOwned(subName, true)
			end
		end
	end
end)

local function onPlayerAdded(player)
	task.wait(2) 
	if not IDs then
		return
	end

	-- Pengecekan Gamepass
	if IDs.Gamepasses then
		for name, id in pairs(IDs.Gamepasses) do
			local success, hasPass = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, id)
			end)

			if success and hasPass then
				local data = _G.GetPlayerData(player)
				if data then
					data:SetPassOwned(name, true)
				end
			end
		end
	end

	-- Pengecekan Subscription (X3_Cash dari modul IDs 2P)
	if IDs.Subscriptions and IDs.Subscriptions.X3_Cash then
		local subId = IDs.Subscriptions.X3_Cash
		local success, result = pcall(function()
			return MarketplaceService:GetUserSubscriptionStatusAsync(player, subId)
		end)

		if success and result and result.IsSubscribed then
			local data = _G.GetPlayerData(player)
			if data then
				data:SetPassOwned("X3_Cash", true)
			end
		end
	end
end
Players.PlayerAdded:Connect(onPlayerAdded)

-- 3. DIAMOND PURCHASE (object)
local function getRealItemName(requestName)
	if Prices[requestName] then
		return requestName
	end
	local cleanRequest = string.lower(string.gsub(requestName, " ", ""))
	for key, _ in pairs(Prices) do
		local cleanKey = string.lower(string.gsub(key, " ", ""))
		if cleanKey == cleanRequest then
			return key 
		end
	end
	return nil
end

DiamondPurchaseRemote.OnServerEvent:Connect(function(player, category, itemName)
	local playerData = _G.GetPlayerData(player)
	if not playerData then
		return
	end

	local realName = getRealItemName(itemName)
	if not realName then
		return
	end

	local price = Prices[realName]
	if not price then
		return
	end

	local currentDiamonds = playerData:Get("Diamonds")

	if currentDiamonds >= price then
		local isPermanent = false
		if IDs.Buttons and IDs.Buttons[realName] then
			isPermanent = true
		end
		if IDs.DiamondButtons and IDs.DiamondButtons[realName] then
			isPermanent = true
		end

		if category == "Gamepass" then
			local passFolder = player:FindFirstChild("Passes")
			if passFolder and passFolder:FindFirstChild(realName) and passFolder[realName].Value == true then
				return -- Batal (Sudah Punya)
			end

			playerData:AddDiamond(-price)
			playerData:SetPassOwned(realName, true)

			local ToolsFolder = ServerStorage:FindFirstChild("Tools")
			if ToolsFolder then
				local toolTemplate = ToolsFolder:FindFirstChild(realName)
				if toolTemplate and toolTemplate:IsA("Tool") then
					local starterGear = player:FindFirstChild("StarterGear")
					if starterGear and not starterGear:FindFirstChild(realName) then
						toolTemplate:Clone().Parent = starterGear
					end
					local backpack = player:FindFirstChild("Backpack")
					if backpack and not backpack:FindFirstChild(realName) then
						toolTemplate:Clone().Parent = backpack
					end
				end
			end
		elseif isPermanent then
			local permFolder = player:FindFirstChild("Permanent")
			if permFolder and permFolder:FindFirstChild(realName) and permFolder[realName].Value == true then
				return -- Batal (Sudah Punya)
			end

			playerData:AddDiamond(-price)
			playerData:SetPermanentOwned(realName, true)

		elseif category == "Product" then
			playerData:AddDiamond(-price)
			if realName == "Nuke" then
				TriggerNuke:Fire(player)
			elseif realName == "Airdrop" or realName == "AirdropRain" then
				TriggerRainEvent:Fire(player.Name)
			end
		end
	else
		local missing = price - currentDiamonds
		PurchaseEvent:FireClient(player, "Failed", "Diamond", missing)
	end
end)