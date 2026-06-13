local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local TweenService = game:GetService("TweenService")

local Player = Players.LocalPlayer

-- [1] MODULES
local Modules = ReplicatedStorage:WaitForChild("Modules")
local IDs = require(Modules:WaitForChild("IDs"))
local Functions = require(Modules:WaitForChild("Functions"))
local Prices = require(Modules:WaitForChild("Prices"))

-- [2] UI REFERENCES
local ShopFrame = script.Parent
local ScreenGui = ShopFrame:FindFirstAncestorOfClass("ScreenGui")
local MenuControlEvent = ScreenGui:WaitForChild("MenuControlEvent", 5)
local CanvasGroup = ShopFrame:WaitForChild("CanvasGroup")
local Container = CanvasGroup:WaitForChild("Container")
local CloseButton = CanvasGroup:WaitForChild("Close")

local PromptsModule = nil
pcall(function()
	PromptsModule = require(ScreenGui:WaitForChild("UI"):WaitForChild("Prompts"))
end)

local FolderCurrency = Container:WaitForChild("Currency")
local FolderGamepasses = Container:WaitForChild("Gamepasses")
local FolderMisc = Container:WaitForChild("Misc")
local FolderSubscription = Container:WaitForChild("Subscription")

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local DiamondPurchaseRemote = Remotes:WaitForChild("DiamondPurchase")

local PlayerPasses = Player:WaitForChild("Passes") 
local PlayerPerms = Player:WaitForChild("Permanent", 10)

local function ShowPurchasePrompt(text)
	if type(_G.ShowNotif) == "function" then
		_G.ShowNotif(text)
	else
		warn("UI Global belum siap untuk menampilkan Notifikasi!")
	end
end

local function SetButtonOwned(button)
	if not button then
		return
	end
	button:SetAttribute("AlreadyOwned", true)
	button.Active, button.AutoButtonColor, button.BackgroundColor3 = false, false, Color3.fromRGB(80, 80, 80) 

	if button:FindFirstChild("UIGradient") then
		button.UIGradient.Enabled = false
	end

	local innerLabel = button:FindFirstChildOfClass("TextLabel")
	local labelTarget = innerLabel or button
	labelTarget.Text = "Owned"

	if button.Name == "DiamondBuy" then
		local icon = button:FindFirstChild("ImageLabel") or button:FindFirstChild("Image")
		if icon then
			icon.Visible = false
		end
	end
end

local function MonitorOwnership(targetName, btnRobux, btnDiamond, folderToWatch)
	if not folderToWatch then
		return
	end
	local function update(valObj)
		if valObj.Value == true then
			SetButtonOwned(btnRobux)
			SetButtonOwned(btnDiamond)
		end
	end

	local existingVal = folderToWatch:FindFirstChild(targetName)
	if not existingVal then
		for _, v in pairs(folderToWatch:GetChildren()) do
			if string.lower(v.Name) == string.lower(targetName) then
				existingVal = v
				break
			end
		end
	end

	if existingVal then
		update(existingVal)
		existingVal:GetPropertyChangedSignal("Value"):Connect(function()
			update(existingVal)
		end)
	else
		local connection
		connection = folderToWatch.ChildAdded:Connect(function(child)
			if string.lower(child.Name) == string.lower(targetName) then
				update(child)
				child:GetPropertyChangedSignal("Value"):Connect(function()
					update(child)
				end)
				connection:Disconnect()
			end
		end)
	end
end

local function PromptPurchase(purchaseType, id)
	if not id then
		return
	end
	if purchaseType == "Gamepass" then
		MarketplaceService:PromptGamePassPurchase(Player, id)
	elseif purchaseType == "Product" then
		MarketplaceService:PromptProductPurchase(Player, id)
	elseif purchaseType == "Subscription" then
		MarketplaceService:PromptSubscriptionPurchase(Player, id)
	end
end

local function UpdateCashPackDisplays()
	local s, m, l = Functions.getAmount(Player, "All")
	local function setVal(frameName, val)
		local f = FolderCurrency:FindFirstChild(frameName)
		if f and f:FindFirstChild("Value") then
			f.Value.Text = "$" .. Functions.Format(val)
		end
	end
	setVal("SmallCashPack", s)
	setVal("MediumCashPack", m)
	setVal("LargeCashPack", l)
end

local function FetchAndSetRobuxPrice(buyButton, id, infoType)
	if not buyButton or not id then
		return
	end

	task.spawn(function()
		local success, info = pcall(function()
			return MarketplaceService:GetProductInfoAsync(id, infoType)
		end)

		if success and info and info.PriceInRobux then
			if buyButton:GetAttribute("AlreadyOwned") == true then
				return 
			end

			local formattedPrice = Functions.Format(info.PriceInRobux)

			-- Cari label harga
			local priceLabel = buyButton:FindFirstChild("Text") 
				or buyButton:FindFirstChild("PriceLabel") 
				or buyButton:FindFirstChild("Price") 
				or buyButton:FindFirstChild("Amount")
				or buyButton:FindFirstChildOfClass("TextLabel")

			-- Fungsi untuk menimpa angka tanpa merusak ikon
			local function updateLabelText(label)
				local origText = label.Text

				if string.match(origText, "%d") then
					label.Text = string.gsub(origText, "%d+[%d.,]*", function()
						return tostring(formattedPrice)
					end, 1)
				else
					label.Text = origText .. " " .. tostring(formattedPrice)
				end
			end

			-- Terapkan pembaruan
			if priceLabel and priceLabel:IsA("TextLabel") then
				updateLabelText(priceLabel)
			elseif buyButton:IsA("TextButton") then
				updateLabelText(buyButton)
			end
		end
	end)
end

local function UpdateDiamondLabelSafe(priceLabel, formattedPrice)
	local origText = priceLabel.Text
	if string.match(origText, "%d") then
		priceLabel.Text = string.gsub(origText, "%d+[%d.,]*", function()
			return tostring(formattedPrice)
		end, 1)
	else
		priceLabel.Text = origText .. " " .. tostring(formattedPrice)
	end
end

local function SetupGamepasses()
	for _, frame in pairs(FolderGamepasses:GetChildren()) do
		if frame:IsA("Frame") then
			local buyBtnRobux = frame:FindFirstChild("Buy")
			local buyBtnDiamond = frame:FindFirstChild("DiamondBuy")
			local gpId = IDs.Gamepasses[frame.Name]
			local diamondPrice = Prices[frame.Name]

			if not gpId then
				for key, id in pairs(IDs.Gamepasses) do
					if string.lower(key) == string.lower(frame.Name) then
						gpId = id
						break
					end
				end
			end

			if buyBtnRobux and gpId then
				FetchAndSetRobuxPrice(buyBtnRobux, gpId, Enum.InfoType.GamePass)
				buyBtnRobux.MouseButton1Click:Connect(function()
					if not buyBtnRobux:GetAttribute("AlreadyOwned") then
						PromptPurchase("Gamepass", gpId)
					end
				end)
			end

			if buyBtnDiamond and diamondPrice then
				local priceLabel = buyBtnDiamond:FindFirstChild("Text") or buyBtnDiamond:FindFirstChild("PriceLabel") or buyBtnDiamond:FindFirstChildOfClass("TextLabel")
				if priceLabel then
					UpdateDiamondLabelSafe(priceLabel, Functions.Format(diamondPrice))
				end
				buyBtnDiamond.MouseButton1Click:Connect(function()
					DiamondPurchaseRemote:FireServer("Gamepass", frame.Name)
				end)
				buyBtnDiamond.Visible = true
			elseif buyBtnDiamond then
				buyBtnDiamond.Visible = false
			end

			MonitorOwnership(frame.Name, buyBtnRobux, buyBtnDiamond, PlayerPasses)
		end
	end
end

local function SetupSubscription()
	task.spawn(function()
		for _, frame in pairs(FolderSubscription:GetChildren()) do
			if frame:IsA("Frame") then
				local buyBtn = frame:FindFirstChild("Buy")
				local subId = IDs.Subscriptions and IDs.Subscriptions[frame.Name]
				if not subId and IDs.Subscriptions then
					for key, id in pairs(IDs.Subscriptions) do
						if string.lower(key) == string.lower(frame.Name) then
							subId = id
							break
						end
					end
				end

				if buyBtn and subId then
					task.spawn(function()
						local success, info = pcall(function()
							return MarketplaceService:GetSubscriptionProductInfoAsync(subId)
						end)

						if success and info then
							if buyBtn:GetAttribute("AlreadyOwned") == true then return end

							-- API Subscription mengembalikan PriceInRobux atau DisplayPrice (lokal)
							local finalPrice = info.PriceInRobux
							if not finalPrice and info.DisplayPrice then
								finalPrice = string.match(info.DisplayPrice, "%d+[%d.,]*")
							end

							if finalPrice then
								local formattedPrice = finalPrice
								if tonumber(finalPrice) then
									formattedPrice = Functions.Format(tonumber(finalPrice))
								end

								local priceLabel = buyBtn:FindFirstChild("Text") 
									or buyBtn:FindFirstChild("PriceLabel") 
									or buyBtn:FindFirstChild("Price") 
									or buyBtn:FindFirstChild("Amount")
									or buyBtn:FindFirstChildOfClass("TextLabel")

								local function updateLabelText(label)
									local origText = label.Text
									if string.match(origText, "%d") then
										label.Text = string.gsub(origText, "%d+[%d.,]*", function()
											return tostring(formattedPrice)
										end, 1)
									else
										label.Text = origText .. " " .. tostring(formattedPrice)
									end
								end

								if priceLabel and priceLabel:IsA("TextLabel") then
									updateLabelText(priceLabel)
								elseif buyBtn:IsA("TextButton") then
									updateLabelText(buyBtn)
								end
							end
						end
					end)

					buyBtn.MouseButton1Click:Connect(function()
						PromptPurchase("Subscription", subId)
					end)
					MonitorOwnership(frame.Name, buyBtn, nil, PlayerPasses)
				end
			end
		end
	end)
end

local function SetupDevProducts(folder)
	for _, frame in pairs(folder:GetChildren()) do
		if frame:IsA("Frame") then
			local buyBtnRobux, buyBtnDiamond = frame:FindFirstChild("Buy"), frame:FindFirstChild("DiamondBuy")
			local prodId = IDs.DevProducts[frame.Name]
			if not prodId then
				for key, id in pairs(IDs.DevProducts) do
					if string.lower(key) == string.lower(frame.Name) then
						prodId = id
						break
					end
				end
			end

			if buyBtnRobux and prodId then
				FetchAndSetRobuxPrice(buyBtnRobux, prodId, Enum.InfoType.Product)
				buyBtnRobux.MouseButton1Click:Connect(function()
					PromptPurchase("Product", prodId)
				end)
			end

			local diamondPrice = Prices[frame.Name]
			if not diamondPrice then
				for key, price in pairs(Prices) do
					if string.lower(string.gsub(key, " ", "")) == string.lower(string.gsub(frame.Name, " ", "")) then
						diamondPrice = price
						break
					end
				end
			end

			if buyBtnDiamond and diamondPrice then
				local priceLabel = buyBtnDiamond:FindFirstChild("PriceLabel") or buyBtnDiamond:FindFirstChild("TextLabel") or buyBtnDiamond:FindFirstChild("Name")
				if priceLabel then
					UpdateDiamondLabelSafe(priceLabel, Functions.Format(diamondPrice))
				end
				buyBtnDiamond.MouseButton1Click:Connect(function()
					DiamondPurchaseRemote:FireServer("Product", frame.Name)
				end)
				buyBtnDiamond.Visible = true
			elseif buyBtnDiamond then
				buyBtnDiamond.Visible = false
			end

			MonitorOwnership(frame.Name, buyBtnRobux, buyBtnDiamond, PlayerPerms)
		end
	end
end

SetupDevProducts(FolderCurrency)
SetupDevProducts(FolderMisc)
SetupGamepasses()
SetupSubscription()

CloseButton.MouseButton1Click:Connect(function()
	if MenuControlEvent then
		MenuControlEvent:Fire("Close", "Shop")
	else
		ShopFrame.Visible = false
	end
end)

ShopFrame:GetPropertyChangedSignal("Visible"):Connect(function()
	if ShopFrame.Visible then
		UpdateCashPackDisplays()
		task.spawn(function()
			while ShopFrame.Visible do
				task.wait(1)
				UpdateCashPackDisplays()
			end
		end)
	end
end)

UpdateCashPackDisplays()

MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId, productId, isPurchased)
	if userId ~= Player.UserId or not isPurchased then
		return
	end

	local sCash, mCash, lCash = Functions.getAmount(Player, "All")
	local detectedType, amountGot = nil, 0

	if IDs.DevProducts then
		if productId == IDs.DevProducts.SmallCashPack then
			detectedType, amountGot = "Cash", sCash
		elseif productId == IDs.DevProducts.MediumCashPack then
			detectedType, amountGot = "Cash", mCash
		elseif productId == IDs.DevProducts.LargeCashPack then
			detectedType, amountGot = "Cash", lCash
		elseif productId == IDs.DevProducts.SmallDiamondPack then
			detectedType, amountGot = "Diamond", 250
		elseif productId == IDs.DevProducts.MediumDiamondPack then
			detectedType, amountGot = "Diamond", 750
		elseif productId == IDs.DevProducts.LargeDiamondPack then
			detectedType, amountGot = "Diamond", 3000
		end
	end

	if detectedType and PromptsModule then
		local fmtAmount = Functions.Format(amountGot)
		local msg = (detectedType == "Cash" and PromptsModule.collection) and PromptsModule.collection(fmtAmount) 
			or (detectedType == "Diamond" and PromptsModule.collectionDiamond) and PromptsModule.collectionDiamond(fmtAmount) or ""
		if msg ~= "" then
			ShowPurchasePrompt(msg)
		end
	end
end)