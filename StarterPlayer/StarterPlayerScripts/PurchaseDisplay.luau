local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local MarketplaceService = game:GetService("MarketplaceService")

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local PurchaseEvent = Remotes:WaitForChild("Purchase")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local IDs = require(Modules:WaitForChild("IDs"))

local player = Players.LocalPlayer
local displayTemplate = ReplicatedStorage:WaitForChild("Items"):WaitForChild("Display")

local success, Functions = pcall(function()
	return require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Functions"))
end)
if not success then
	Functions = nil
end

local INTERACT_DISTANCE = 10
local DISPLAY_DISTANCE = 150
local BUTTON_DISTANCE = 150
local tweenInfo = TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local activeDisplays = {} 
local activeButtonsList = {} 
local cachedTycoon = nil
local animationStates = {} 
local activeTweens = {}
local lastInputType = UserInputService:GetLastInputType()
local isMobileMode = (lastInputType == Enum.UserInputType.Touch)

UserInputService.LastInputTypeChanged:Connect(function(newInputType)
	lastInputType = newInputType
	if newInputType == Enum.UserInputType.Touch then
		isMobileMode = true
	elseif newInputType == Enum.UserInputType.Keyboard or newInputType == Enum.UserInputType.MouseButton1 then
		isMobileMode = false
	end
end)

local function getMyTycoon()
	if cachedTycoon and cachedTycoon.Parent then
		return cachedTycoon
	end
	cachedTycoon = nil 

	local tycoonsFolder = workspace:FindFirstChild("Tycoons")
	if not tycoonsFolder then
		return nil
	end

	for _, tycoon in pairs(tycoonsFolder:GetChildren()) do
		local owner1 = tycoon:FindFirstChild("Owner1")
		local owner2 = tycoon:FindFirstChild("Owner2")

		local isMine = false
		if owner1 and (owner1.Value == player or owner1.Value == player.Name) then
			isMine = true 
		end
		if owner2 and (owner2.Value == player or owner2.Value == player.Name) then
			isMine = true 
		end

		if isMine then
			cachedTycoon = tycoon
			return tycoon
		end
	end
	return nil
end

local function getInteractionPart(obj)
	if obj:IsA("BasePart") then
		return obj
	elseif obj:IsA("Model") then
		if obj.PrimaryPart then
			return obj.PrimaryPart
		end
		local childPart = obj:FindFirstChildWhichIsA("BasePart", true)
		if childPart then
			return childPart
		end
	end
	return nil
end

local function captureOriginalSizes(display)
	local frame = display:FindFirstChild("Frame")
	if not frame then
		return
	end

	for _, child in pairs(frame:GetChildren()) do
		if child:IsA("GuiObject") then
			if not child:GetAttribute("SizeCaptured") then
				child:SetAttribute("OriginalHeightScale", child.Size.Y.Scale)
				child:SetAttribute("OriginalHeightOffset", child.Size.Y.Offset)
				child:SetAttribute("SizeCaptured", true)
			end
		end
	end
end

local function setDisplayState(display, state, currency, isLockedByRebirth)
	local frame = display:FindFirstChild("Frame")
	if not frame then
		return
	end

	local titleUI = frame:FindFirstChild("Title")
	local permUI = frame:FindFirstChild("Permanent")
	local priceUI = frame:FindFirstChild("Price")
	local progressUI = frame:FindFirstChild("Progress")
	local buttonUI = frame:FindFirstChild("Button")

	local function animateEl(uiElement, shouldShow)
		if not uiElement then
			return
		end
		if activeTweens[uiElement] then
			activeTweens[uiElement]:Cancel()
			activeTweens[uiElement] = nil
		end

		local targetSize
		if shouldShow then
			uiElement.Visible = true 
			local origScale = uiElement:GetAttribute("OriginalHeightScale") or 0
			local origOffset = uiElement:GetAttribute("OriginalHeightOffset") or 0
			if uiElement.Name == "Button" and origScale == 0 then
				origScale = 0.3
			end

			if uiElement.Name == "Price" and origScale == 0 then
				origScale = 0.2
			end

			targetSize = UDim2.new(uiElement.Size.X.Scale, uiElement.Size.X.Offset, origScale, origOffset)

			local tween = TweenService:Create(uiElement, tweenInfo, {Size = targetSize})
			activeTweens[uiElement] = tween
			tween:Play()
		else
			targetSize = UDim2.new(uiElement.Size.X.Scale, uiElement.Size.X.Offset, 0, 0)
			local tween = TweenService:Create(uiElement, tweenInfo, {Size = targetSize})
			activeTweens[uiElement] = tween

			tween.Completed:Connect(function(playbackState)
				if playbackState == Enum.PlaybackState.Completed then
					uiElement.Visible = false 
				end
			end)

			tween:Play()
		end
	end

	local showPermanent = (currency ~= "Cash" and currency ~= nil) and not isLockedByRebirth

	if state == "Reset" or state == "Hidden" then
		return
	end
	if state == "Expanded" then
		animateEl(titleUI, true)
		animateEl(permUI, showPermanent)
		animateEl(priceUI, true)
		animateEl(progressUI, true)
		animateEl(buttonUI, not isLockedByRebirth)

		if buttonUI then
			local mobileFrame = buttonUI:FindFirstChild("Mobile")
			local pcFrame = buttonUI:FindFirstChild("PC")

			if isMobileMode then
				if mobileFrame then
					mobileFrame.Visible = true
				end

				if pcFrame then
					pcFrame.Visible = false
				end
			else
				if mobileFrame then
					mobileFrame.Visible = false
				end

				if pcFrame then
					pcFrame.Visible = true
				end
			end
		end
	else
		animateEl(titleUI, true)
		animateEl(progressUI, true)
		animateEl(permUI, false)
		animateEl(priceUI, false)
		animateEl(buttonUI, false) 
	end
end

local function formatPrice(amount, currency)
	if amount == 0 then
		return "FREE"
	end

	if Functions and currency == "Cash" and amount >= 1000 then
		return Functions.Format(amount)
	end
	return tostring(amount)
end

local function getPlayerRebirths()
	local leaderstats = player:FindFirstChild("leaderstats")
	if leaderstats and leaderstats:FindFirstChild("Life") then
		local cleanLife = string.gsub(tostring(leaderstats.Life.Value), "%D", "")
		return tonumber(cleanLife) or 0 
	end
	return 0
end

local function getCurrencyAmount(currency)
	if currency == "Cash" then
		if player:FindFirstChild("leaderstats") and player.leaderstats:FindFirstChild("Cash") then
			local stringVal = tostring(player.leaderstats.Cash.Value)

			stringVal = string.gsub(stringVal, "[$,]", "")

			if Functions and Functions.ShortToLong then
				return Functions.ShortToLong(stringVal)
			else
				return tonumber(stringVal) or 0
			end
		end
	elseif currency == "Diamond" or currency == "Diamonds" then
		if player:FindFirstChild("Diamonds") then
			return player.Diamonds.Value
		end
	end
	return 0
end

local function updateInfoPanel(frame, dataHolder) 
	local priceFrame = frame:FindFirstChild("Price")
	if not priceFrame then
		return
	end

	local currency = dataHolder:GetAttribute("Currency") or "Cash"
	local rawPrice = dataHolder:GetAttribute("Price") or 0
	local priceVal = 0
	if Functions and Functions.ShortToLong then
		priceVal = Functions.ShortToLong(rawPrice)
	else
		priceVal = tonumber(rawPrice) or 0
	end

	local isOwned = false

	-- Cek Gamepass
	local gpKey = dataHolder:GetAttribute("GamepassKey")
	if gpKey then
		local passesFolder = player:FindFirstChild("Passes")
		if passesFolder and passesFolder:FindFirstChild(gpKey) and passesFolder[gpKey].Value == true then
			isOwned = true
		end
	end

	-- Cek Permanent Items
	local rawObject = dataHolder:GetAttribute("Object")
	if rawObject then
		local objectName = tostring(rawObject) 
		local baseObjectName = objectName

		if string.sub(objectName, -3) == "_P1" or string.sub(objectName, -3) == "_P2" then
			baseObjectName = string.sub(objectName, 1, -4)
		end

		local permFolder = player:FindFirstChild("Permanent")
		if permFolder and (permFolder:FindFirstChild(objectName) or permFolder:FindFirstChild(baseObjectName)) then
			isOwned = true
		end
	end

	if dataHolder:GetAttribute("InstantlyBought") == true then
		isOwned = true
	end

	-- Rebirth Logic
	local rebirthReq = dataHolder:GetAttribute("Rebirth") or 0
	local currentRebirths = getPlayerRebirths()
	local isLocked = (currentRebirths < rebirthReq)

	-- Reset Visibility Template
	for _, child in pairs(priceFrame:GetChildren()) do
		if child:IsA("Frame") then
			child.Visible = false
		end
	end

	if isLocked then
		if priceFrame:FindFirstChild("RebirthTemplate") then
			priceFrame.RebirthTemplate.Visible = true
			local lbl = priceFrame.RebirthTemplate:FindFirstChild("TextLabel")
			if lbl then
				lbl.Text = "Life " .. tostring(rebirthReq) .. " required"
				lbl.TextColor3 = Color3.fromRGB(255, 80, 80)
			end
		end
	else
		local currentMoney = getCurrencyAmount(currency)
		local canAfford = (currentMoney >= priceVal)
		local textToShow = ""
		local textColor = Color3.new(1, 1, 1)

		if isOwned then
			priceVal = 0
			textToShow = "FREE"
			textColor = Color3.fromRGB(255, 215, 0)
		else
			textToShow = formatPrice(priceVal, currency)

			if currency == "Cash" then
				if not canAfford then
					textColor = Color3.fromRGB(255, 0, 0)
				else
					textColor = Color3.fromRGB(0, 255, 0)
				end
			elseif currency == "Diamond" or currency == "Diamonds" then
				if not canAfford then
					textColor = Color3.fromRGB(255, 0, 0)
				else
					textColor = Color3.fromRGB(0, 170, 255)
				end
			elseif currency == "Robux" then
				textColor = Color3.fromRGB(255, 215, 0)
			end
		end

		local targetTemplate = nil
		if currency == "Cash" then
			targetTemplate = priceFrame:FindFirstChild("MoneyTemplate")
		elseif (currency == "Diamond" or currency == "Diamonds") then
			targetTemplate = priceFrame:FindFirstChild("DiamondTemplate")
		elseif currency == "Robux" then
			targetTemplate = priceFrame:FindFirstChild("RobuxTemplate")
		end

		if targetTemplate then
			targetTemplate.Visible = true
			local lbl = targetTemplate:FindFirstChild("TextLabel")
			if lbl then
				if currency == "Cash" and not isOwned then
					lbl.Text = "$ " .. textToShow
				else
					lbl.Text = textToShow
				end
				lbl.TextColor3 = textColor
			end
		end
	end

	-- PROGRESS BAR "SMART"
	local progress = frame:FindFirstChild("Progress")
	if progress and progress:FindFirstChild("Frame") then
		local bar = progress.Frame
		local targetRatio = 0

		if isLocked then
			targetRatio = 0
		elseif isOwned then
			targetRatio = 1 
			bar.BackgroundColor3 = Color3.fromRGB(255, 215, 0)
		else
			local currentMoney = getCurrencyAmount(currency)
			local currentDiamond = getCurrencyAmount("Diamond")
			if currency == "Robux" then
				targetRatio = 1 
				bar.BackgroundColor3 = Color3.fromRGB(255, 215, 0)
			elseif currency == "Diamond" or currency == "Diamonds" then
				targetRatio =  (priceVal > 0) and math.clamp(currentDiamond / priceVal, 0, 1) or 1
				bar.BackgroundColor3 = Color3.fromRGB(0, 170, 255)
			else
				targetRatio = (priceVal > 0) and math.clamp(currentMoney / priceVal, 0, 1) or 1

				if targetRatio < 1 then
					bar.BackgroundColor3 = Color3.fromRGB(0, 255, 0)
				end
			end
		end

		local tweenInfoBar = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(bar, tweenInfoBar, {Size = UDim2.new(targetRatio, 0, 1, 0)}):Play()
	end

	return isLocked
end

local DisplayStateChanged = Instance.new("BindableEvent")
DisplayStateChanged.Event:Connect(function(buttonPart, display, state, currency, isLocked)
	local frame = display:FindFirstChild("Frame")
	if not frame then
		return
	end

	if state == "Hidden" then
		for _, child in pairs(frame:GetChildren()) do
			if child:IsA("GuiObject") then
				child.Size = UDim2.new(child.Size.X.Scale, child.Size.X.Offset, 0, 0)
				child.Visible = false
			end
		end
		return
	end
	setDisplayState(display, state, currency, isLocked)
end)

task.spawn(function()
	while task.wait(0.1) do
		local myTycoon = getMyTycoon()
		if not myTycoon then
			continue
		end

		local char = player.Character
		if not char then
			continue
		end

		local rootPart = char:FindFirstChild("HumanoidRootPart")
		if not rootPart then
			continue
		end

		local buttonsFolder = myTycoon:FindFirstChild("Buttons")
		if not buttonsFolder then
			continue
		end

		table.clear(activeButtonsList)

		local closestButtonData, closestButtonPart = nil, nil
		local shortestDist = INTERACT_DISTANCE

		for _, child in pairs(buttonsFolder:GetChildren()) do
			local dataHolder = child 
			local buttonPart = getInteractionPart(child)

			if buttonPart then
				local btnName = child.Name
				local isShared = child:GetAttribute("IsShared")
				local owner1Val = myTycoon:FindFirstChild("Owner1")
				local owner2Val = myTycoon:FindFirstChild("Owner2")
				local isOwner1 = (owner1Val and owner1Val.Value == player)
				local isOwner2 = (owner2Val and owner2Val.Value == player)

				local canSee = false
				if isShared then
					canSee = true
				elseif string.sub(btnName, -3) == "_P1" then
					canSee = isOwner1
				elseif string.sub(btnName, -3) == "_P2" then
					canSee = isOwner2
				else
					canSee = true
				end

				if not canSee then
					local disp = activeDisplays[buttonPart]
					if disp then
						disp.Enabled = false
					end
					continue
				end

				activeButtonsList[buttonPart] = true 
				local dist = (buttonPart.Position - rootPart.Position).Magnitude

				if dist <= INTERACT_DISTANCE and dist < shortestDist then
					shortestDist = dist
					closestButtonData = dataHolder
					closestButtonPart = buttonPart
				end
			end
		end

		for _, child in pairs(buttonsFolder:GetChildren()) do
			local buttonPart = getInteractionPart(child)
			if buttonPart and activeButtonsList[buttonPart] then
				local dataHolder = child
				local dist = (buttonPart.Position - rootPart.Position).Magnitude

				local display = activeDisplays[buttonPart]
				if not display then
					display = displayTemplate:Clone()
					captureOriginalSizes(display) 
					display.Parent = player:WaitForChild("PlayerGui")
					display.Adornee = buttonPart
					display.ResetOnSpawn = false
					display.AlwaysOnTop = false

					local frame = display:WaitForChild("Frame")
					local actionButton = frame:FindFirstChild("Button")

					if actionButton and actionButton:IsA("TextButton") then
						actionButton.Active = true 
						actionButton.Activated:Connect(function()
							if player.Character and player.Character:FindFirstChild("HumanoidRootPart") then
								local d = (buttonPart.Position - player.Character.HumanoidRootPart.Position).Magnitude

								local rebirthReq = dataHolder:GetAttribute("Rebirth") or 0
								if getPlayerRebirths() < rebirthReq then
									return
								end

								if d <= INTERACT_DISTANCE then
									PurchaseEvent:FireServer(dataHolder)
								end
							end
						end)
					end

					if frame:FindFirstChild("Title") then
						frame.Title.Text = dataHolder:GetAttribute("Title") or "Item"
					end
					setDisplayState(display, "Collapsed", dataHolder:GetAttribute("Currency"), false)
					activeDisplays[buttonPart] = display
				end

				local currency = dataHolder:GetAttribute("Currency") or "Cash"
				buttonPart.CanCollide = false
				local frame = display:FindFirstChild("Frame")
				local isLockedByRebirth = false
				if frame then
					isLockedByRebirth = updateInfoPanel(frame, dataHolder)
				end

				local desiredState = "Hidden"
				if buttonPart == closestButtonPart then
					desiredState = "Expanded"
				elseif dist <= DISPLAY_DISTANCE then
					desiredState = "Collapsed"
				elseif dist <= BUTTON_DISTANCE then
					desiredState = "Reset"
				end

				local needsIconUpdate = false
				if desiredState == "Expanded" and frame:FindFirstChild("Button") then
					local btn = frame.Button
					local mob = btn:FindFirstChild("Mobile")
					local pc = btn:FindFirstChild("PC")
					if isMobileMode and mob and not mob.Visible then
						needsIconUpdate = true
					end

					if not isMobileMode and pc and not pc.Visible then
						needsIconUpdate = true
					end
				end

				if desiredState == "Hidden" then
					buttonPart.Transparency = 1
					display.Enabled = false
					animationStates[buttonPart] = "Hidden"
				else
					buttonPart.Transparency = (desiredState == "Reset") and 0.5 or 1
					display.Enabled = true

					if animationStates[buttonPart] ~= desiredState or needsIconUpdate then
						animationStates[buttonPart] = desiredState
						DisplayStateChanged:Fire(buttonPart, display, desiredState, currency, isLockedByRebirth)
					end
				end
			end
		end

		for btnPart, disp in pairs(activeDisplays) do
			if not activeButtonsList[btnPart] then
				disp:Destroy()
				activeDisplays[btnPart] = nil
				animationStates[btnPart] = nil 
			end
		end
	end
end)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end
	if input.KeyCode == Enum.KeyCode.E then
		local myTycoon = getMyTycoon()
		if not myTycoon then
			return
		end

		local char = player.Character
		if not char then
			return
		end
		local root = char:FindFirstChild("HumanoidRootPart")

		local closestDist = INTERACT_DISTANCE
		local closestDataHolder = nil 

		for _, child in pairs(myTycoon.Buttons:GetChildren()) do
			local buttonPart = getInteractionPart(child)
			if buttonPart and activeButtonsList[buttonPart] then
				local dist = (buttonPart.Position - root.Position).Magnitude
				if dist <= INTERACT_DISTANCE and dist < closestDist then
					closestDist = dist
					closestDataHolder = child 
				end
			end
		end
		if closestDataHolder then
			local rebirthReq = closestDataHolder:GetAttribute("Rebirth") or 0
			if getPlayerRebirths() >= rebirthReq then
				PurchaseEvent:FireServer(closestDataHolder)
			end
		end
	end
end)