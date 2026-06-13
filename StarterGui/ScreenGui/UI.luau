local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")

local LocalPlayer = Players.LocalPlayer

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Functions = require(Modules:WaitForChild("Functions"))
local PromptsModule = require(script.Prompts)

local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local ScreenGui = script.Parent 
local MenuContainer = ScreenGui:WaitForChild("Menu")
local MenuCanvas = MenuContainer:WaitForChild("CanvasGroup")
local Prompt = ScreenGui:WaitForChild("Prompt")

local MenuFrames = {
	Shop = ScreenGui:WaitForChild("Shop"),
	Settings = ScreenGui:WaitForChild("Settings"),
	Rebirth = ScreenGui:WaitForChild("Rebirth"),
	Daily = ScreenGui:WaitForChild("Daily"),
	Upgrades = ScreenGui:WaitForChild("Upgrades"),
}

local MenuButtons = {
	Shop = MenuCanvas:WaitForChild("Shop"),
	Settings = MenuCanvas:WaitForChild("Settings"),
	Rebirth = MenuCanvas:WaitForChild("Rebirth"),
	Daily = MenuCanvas:WaitForChild("Daily"), 
}

local UIController = {
	OriginalSize = {},
	OriginalPosition = {},
	States = {},
	TweenOpen = TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
	TweenClose = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
}

function UIController.Init()
	for name, frame in pairs(MenuFrames) do
		UIController.OriginalSize[name] = frame.Size
		UIController.OriginalPosition[name] = frame.Position
		UIController.States[frame] = "Closed"

		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Position = UIController.OriginalPosition[name]
		frame.Visible = false

		local uiScale = frame:FindFirstChild("UIScale")
		if uiScale then
			uiScale.Scale = 0
			frame.Size = UIController.OriginalSize[name] 
		else
			frame.Size = UDim2.new(0, 0, 0, 0) 
		end
	end

	for name, btn in pairs(MenuButtons) do
		btn.MouseButton1Click:Connect(function()
			UIController.Toggle(name)
		end)
	end

	local GlobalClick = ReplicatedStorage:WaitForChild('Sounds'):WaitForChild('Other'):WaitForChild('Click')
	local function bindSound(parentFrame)
		for _, v in pairs(parentFrame:GetDescendants()) do
			if v:IsA("GuiButton") then
				v.MouseButton1Click:Connect(function()
					SoundService:PlayLocalSound(GlobalClick)
				end)
			end
		end
	end
	bindSound(MenuContainer)
	for _, frame in pairs(MenuFrames) do
		bindSound(frame)
	end
end

function UIController.Toggle(name)
	local target = MenuFrames[name]
	if not target then
		return
	end

	if UIController.States[target] == "Opening" then
		UIController.Close(target)
	else
		for fName, frame in pairs(MenuFrames) do
			if frame ~= target and UIController.States[frame] == "Opening" then
				UIController.Close(frame)
			end
		end
		UIController.Open(target, name)
	end
end

function UIController.Open(frame, name)
	UIController.States[frame] = "Opening"
	frame.Visible = true
	frame.Position = UIController.OriginalPosition[name]

	local uiScale = frame:FindFirstChild("UIScale")
	if uiScale then
		TweenService:Create(uiScale, UIController.TweenOpen, {Scale = 1}):Play()
	else
		TweenService:Create(frame, UIController.TweenOpen, {Size = UIController.OriginalSize[name]}):Play()
	end
end

function UIController.Close(frame)
	if UIController.States[frame] == "Closing" or UIController.States[frame] == "Closed" then
		return
	end
	UIController.States[frame] = "Closing"

	local uiScale = frame:FindFirstChild("UIScale")
	local tween = uiScale and TweenService:Create(uiScale, UIController.TweenClose, {Scale = 0}) 
		or TweenService:Create(frame, UIController.TweenClose, {Size = UDim2.new(0, 0, 0, 0)})

	tween:Play()
	tween.Completed:Connect(function()
		if UIController.States[frame] == "Closing" then
			UIController.States[frame] = "Closed"
			frame.Visible = false
		end
	end)
end


local MenuControlEvent = ScreenGui:FindFirstChild("MenuControlEvent")
if not MenuControlEvent then
	MenuControlEvent = Instance.new("BindableEvent")
	MenuControlEvent.Name = "MenuControlEvent"
	MenuControlEvent.Parent = ScreenGui
end

MenuControlEvent.Event:Connect(function(action, menuName)
	local target = MenuFrames[menuName]
	if not target then
		return
	end

	if action == "Toggle" then
		UIController.Toggle(menuName)
	elseif action == "Open" then
		for fName, frame in pairs(MenuFrames) do
			if frame ~= target and UIController.States[frame] == "Opening" then
				UIController.Close(frame)
			end
		end
		UIController.Open(target, menuName)
	elseif action == "Close" then
		UIController.Close(target)
	end
end)

local NotifManager = {
	StickyPrompts = {},
	Template = Prompt and Prompt:FindFirstChild("Template"),
	FadeTweenInfo = TweenInfo.new(1)
}

function NotifManager.CheckEmpty()
	local active = 0
	for _, child in pairs(Prompt:GetChildren()) do
		if child:IsA("GuiObject") and child.Visible and child.Name ~= "Template" then
			active += 1
		end
	end
	if active == 0 then
		Prompt.Visible = false
	end
end

function NotifManager.Show(text)
	_G.ShowNotif = NotifManager.Show
	if not Prompt or not NotifManager.Template or not text then
		return
	end

	Prompt.Visible = true
	if Prompt:IsA("CanvasGroup") then
		Prompt.GroupTransparency = 0
	end
	Prompt.ZIndex = 100

	local newItem = NotifManager.Template:Clone()
	newItem.Name = "Notification"
	newItem.Visible = true
	newItem.LayoutOrder = os.time()

	local targetText = newItem:FindFirstChildWhichIsA("TextLabel") or newItem
	targetText.TextTransparency = 0
	targetText.RichText = true
	targetText.Text = text

	if newItem ~= targetText then
		newItem.BackgroundTransparency = NotifManager.Template.BackgroundTransparency
	end
	newItem.Parent = Prompt

	task.delay(4.5, function()
		if not newItem.Parent then
			return
		end
		local tween = TweenService:Create(targetText, NotifManager.FadeTweenInfo, {TextTransparency = 1, TextStrokeTransparency = 1})
		if newItem ~= targetText then
			TweenService:Create(newItem, NotifManager.FadeTweenInfo, {BackgroundTransparency = 1}):Play()
		end

		tween:Play()
		tween.Completed:Connect(function()
			newItem:Destroy()
			NotifManager.CheckEmpty()
		end)
	end)
end

function NotifManager.ShowSticky(uniqueId, text, layoutOrder)
	if not Prompt or not NotifManager.Template or not text then
		return
	end

	local existingItem = NotifManager.StickyPrompts[uniqueId]
	if existingItem and existingItem.Parent then
		local targetText = existingItem:FindFirstChildWhichIsA("TextLabel") or existingItem
		targetText.Text = text
		return
	end

	Prompt.Visible = true
	local newItem = NotifManager.Template:Clone()
	newItem.Name = "Sticky_" .. uniqueId
	newItem.Visible = true
	newItem.LayoutOrder = layoutOrder or -1000 

	local targetText = newItem:FindFirstChildWhichIsA("TextLabel") or newItem
	targetText.TextTransparency = 0
	targetText.RichText = true
	targetText.Text = text

	if newItem ~= targetText then
		newItem.BackgroundTransparency = NotifManager.Template.BackgroundTransparency
	end
	newItem.Parent = Prompt
	NotifManager.StickyPrompts[uniqueId] = newItem
end

function NotifManager.RemoveSticky(uniqueId)
	local item = NotifManager.StickyPrompts[uniqueId]
	if item then
		local targetText = item:FindFirstChildWhichIsA("TextLabel") or item
		local tween = TweenService:Create(targetText, TweenInfo.new(0.5), {TextTransparency = 1, TextStrokeTransparency = 1})
		if item ~= targetText then
			TweenService:Create(item, TweenInfo.new(0.5), {BackgroundTransparency = 1}):Play()
		end

		tween:Play()
		tween.Completed:Connect(function()
			item:Destroy()
			NotifManager.StickyPrompts[uniqueId] = nil
			NotifManager.CheckEmpty()
		end)
	end
end

local NetworkEvents = {
	Purchase = Remotes:WaitForChild("Purchase"),
	Collect = Remotes:WaitForChild("Collector"),
	Announce = Remotes:WaitForChild("Airdrop"),
	NotifEvent = Remotes:WaitForChild("Notifications"),
	KillFeed = Remotes:WaitForChild("Fire"),
	Flag = Remotes:WaitForChild("Flag"),
	Booster = Remotes:WaitForChild("Booster"),
	Nuke = Remotes:WaitForChild("Nuke"),
	AntiCheat = Remotes:FindFirstChild("AC")
}

NetworkEvents.Purchase.OnClientEvent:Connect(function(status, currencyType, amount, btnName)
	local fmtAmount = Functions.Format(amount)
	if status == "Failed" then
		if currencyType == "Cash" and PromptsModule.funds then
			NotifManager.Show(PromptsModule.funds(fmtAmount))
		elseif string.find(currencyType, "Diamond") and PromptsModule.diamondFunds then
			NotifManager.Show(PromptsModule.diamondFunds(fmtAmount))
		end
	elseif status == "Success" then
		local finalPrice = (amount == 0) and "FREE" or fmtAmount
		local msg = (currencyType == "Robux") and PromptsModule.purchaseRobux(btnName, finalPrice) 
			or (string.find(currencyType, "Diamond") and PromptsModule.purchaseDiamond(btnName, finalPrice)) 
			or PromptsModule.purchase(btnName, finalPrice)
		if msg then
			NotifManager.Show(msg)
		end
	end
end)

NetworkEvents.Collect.OnClientEvent:Connect(function(amount)
	if PromptsModule.collection then
		NotifManager.Show(PromptsModule.collection(Functions.Format(amount)))
	end
end)

NetworkEvents.Announce.OnClientEvent:Connect(function(arg1, arg2)
	local msg = nil
	if arg1 == "RainStart" and PromptsModule.RainStart then
		msg = PromptsModule.RainStart(arg2)
	elseif arg1 == "Claimed" and PromptsModule.airdropClaimed then
		msg = PromptsModule.airdropClaimed(arg2)
	elseif arg1 == "DiamondCollected" and PromptsModule.collectionDiamond then
		msg = PromptsModule.collectionDiamond(Functions.Format(arg2))
	elseif arg1 == "DiamondSpawn" and PromptsModule.diamondSpawn then
		msg = PromptsModule.diamondSpawn()
	elseif not arg1 and PromptsModule.airdropSpawn then
		msg = PromptsModule.airdropSpawn()
	elseif PromptsModule.collectionDiamond then
		msg = PromptsModule.collectionDiamond(arg1)
	end

	if msg then
		NotifManager.Show(msg)
	end
end)

NetworkEvents.NotifEvent.Event:Connect(function(category, arg1, arg2)
	local msg = nil
	if category == "CollectionDiamond" and PromptsModule.collectionDiamond then
		msg = PromptsModule.collectionDiamond(Functions.Format(arg1))
	elseif category == "Upgrade" and PromptsModule.Upgrade and PromptsModule.Upgrade[arg1] then
		msg = PromptsModule.Upgrade[arg1](arg2)
	elseif category == "Rebirth" and PromptsModule.rebirth then
		msg = PromptsModule.rebirth(arg1)
	elseif category == "RebirthPoints" and PromptsModule.rebirthPoints then
		msg = PromptsModule.rebirthPoints(arg1)
	elseif category == "WeaponBroke" and PromptsModule.weaponBroke then
		msg = PromptsModule.weaponBroke(arg1)
	elseif category == "LoadoutEquipped" and PromptsModule.loadoutEquipped then
		msg = PromptsModule.loadoutEquipped()
	elseif category == "LoadoutReset" and PromptsModule.loadoutReset then
		msg = PromptsModule.loadoutReset()
	elseif category == "SlotUnlocked" and PromptsModule.loadoutSlotUnlocked then
		msg = PromptsModule.loadoutSlotUnlocked(arg1)
	end

	if msg then
		NotifManager.Show(msg)
	end
end)

NetworkEvents.KillFeed.OnClientEvent:Connect(function(action, arg1, arg2)
	if action == "KillNotif" then
		if PromptsModule.kill then
			NotifManager.Show(PromptsModule.kill(arg1))
		end
		local reward = tonumber(arg2)
		if reward and reward > 0 and PromptsModule.collection then
			NotifManager.Show(PromptsModule.collection(Functions.Format(reward)))
		end
	elseif action == "DeathNotif" and PromptsModule.death then
		NotifManager.Show(PromptsModule.death(arg1))
	elseif action == "NukeSummary" and PromptsModule.nukeSummary then
		NotifManager.ShowSticky("NukeSummaryPrompt", PromptsModule.nukeSummary(arg1, arg2), -9999)
		task.delay(8, function()
			NotifManager.RemoveSticky("NukeSummaryPrompt")
		end)
	elseif action == "CodeRedeem" and PromptsModule.claimedCode then
		NotifManager.Show(PromptsModule.claimedCode(arg1))
	elseif action == "CodeError" then
		local msg = (arg1 == "Invalid Code" and PromptsModule.invalidCode and PromptsModule.invalidCode()) 
			or (arg1 == "Code Expired" and PromptsModule.expiredCode and PromptsModule.expiredCode()) 
			or (arg1 == "Already Redeemed" and PromptsModule.usedCode and PromptsModule.usedCode()) 
			or "<font color=\"#ff0000\">" .. tostring(arg1) .. "</font>"
		NotifManager.Show(msg)
	end
end)

local myFlags = {}
local function updateFlagDisplay()
	local count, totalBonus, lastFlagName = 0, 0, ""
	for name, bonus in pairs(myFlags) do
		count += 1
		totalBonus += bonus
		lastFlagName = name
	end
	if count == 0 then
		NotifManager.RemoveSticky("FlagStatusMaster")
	elseif count == 1 and PromptsModule.flagStatus then
		NotifManager.ShowSticky("FlagStatusMaster", PromptsModule.flagStatus("Single", lastFlagName, totalBonus), -100)
	elseif PromptsModule.flagStatus then
		NotifManager.ShowSticky("FlagStatusMaster", PromptsModule.flagStatus("All", nil, totalBonus), -100)
	end
end

NetworkEvents.Flag.OnClientEvent:Connect(function(action, flagName, arg1, arg2)
	if action == "Captured" then
		if PromptsModule.flagCaptured then
			NotifManager.Show(PromptsModule.flagCaptured(flagName, arg2.Color:ToHex(), arg1))
		end
		myFlags[flagName] = (arg2 == LocalPlayer.TeamColor) and 30 or nil
		updateFlagDisplay()

	elseif action == "Lost" or action == "Neutral" then
		if myFlags[flagName] then
			myFlags[flagName] = nil
			updateFlagDisplay()
			if PromptsModule.flagLost then
				NotifManager.Show(PromptsModule.flagLost(flagName))
			end
		end
	elseif action == "ClaimFirst" then
		if PromptsModule.claimFirst then
			NotifManager.Show(PromptsModule.claimFirst())
		end
	end
end)

NetworkEvents.Booster.OnClientEvent:Connect(function(action)
	if action == "Bought" and PromptsModule.booster then
		NotifManager.Show(PromptsModule.booster())
	elseif action == "Expired" and PromptsModule.boosterExpired then
		NotifManager.Show(PromptsModule.boosterExpired())
	end
end)

NetworkEvents.Nuke.OnClientEvent:Connect(function(buyerName, duration)
	task.spawn(function()
		for i = duration, 1, -1 do
			if PromptsModule.nukeIncoming then
				NotifManager.ShowSticky("NukeCountdown", PromptsModule.nukeIncoming(buyerName, i), -9999)
			end
			if i <= 10 then
				local sound = Instance.new("Sound", workspace)
				sound.SoundId, sound.Volume = "rbxassetid://72402419717980", 1
				sound:Play()
				Debris:AddItem(sound, 1)
			end
			task.wait(1)
		end
		NotifManager.RemoveSticky("NukeCountdown")
		local boomSound = Instance.new("Sound", workspace)
		boomSound.SoundId, boomSound.Volume = "rbxassetid://4418405082", 1
		boomSound:Play()
		Debris:AddItem(boomSound, 5)
		local flash = Instance.new("Frame", ScreenGui)
		flash.Size, flash.BackgroundColor3, flash.BackgroundTransparency, flash.ZIndex = UDim2.new(1,0,1,0), Color3.new(1,1,1), 0, 999
		TweenService:Create(flash, TweenInfo.new(1.5), {BackgroundTransparency = 1}):Play()
		Debris:AddItem(flash, 1.5)
	end)
end)

if NetworkEvents.AntiCheat then
	local currentPunishTick = 0
	NetworkEvents.AntiCheat.OnClientEvent:Connect(function(duration)
		currentPunishTick += 1
		local thisTick = currentPunishTick
		task.spawn(function()
			for i = duration, 1, -1 do
				if thisTick ~= currentPunishTick then
					return
				end
				if PromptsModule.antiCheat then
					NotifManager.ShowSticky("AntiCheatFreeze", PromptsModule.antiCheat(i), 9999)
				end
				task.wait(1)
			end
			if thisTick == currentPunishTick then
				NotifManager.RemoveSticky("AntiCheatFreeze")
			end
		end)
	end)
	LocalPlayer.CharacterAdded:Connect(function()
		currentPunishTick += 1
		NotifManager.RemoveSticky("AntiCheatFreeze")
	end)
end

local function setupTycoonListener(tycoon)
	if not tycoon:IsA("Model") and not tycoon:IsA("Folder") then
		return
	end

	task.spawn(function()
		local bFolder = tycoon:WaitForChild("Buttons", 10)
		local owner1Val = tycoon:WaitForChild("Owner1", 10)
		local owner2Val = tycoon:WaitForChild("Owner2", 10)
		if not bFolder then
			return
		end

		local function SetButtonVisibility(buttonModel, isVisible)
			for _, desc in pairs(buttonModel:GetChildren()) do
				if desc:IsA("BasePart") then
					desc.Transparency = isVisible and 0 or 1
					desc.CanCollide = false
					desc.CanQuery = false
					desc.CanTouch = isVisible
				end
			end
		end

		local function UpdateVisibilityForButton(button)
			if not button:IsA("Model") and not button:IsA("BasePart") then
				return
			end
			local isOwner1 = (owner1Val and owner1Val.Value == LocalPlayer)
			local isOwner2 = (owner2Val and owner2Val.Value == LocalPlayer)

			local btnName = button.Name
			local isShared = button:GetAttribute("IsShared")
			local isVisible = false

			if isShared then
				isVisible = (isOwner1 or isOwner2)
			elseif string.sub(btnName, -3) == "_P1" then
				isVisible = isOwner1
			elseif string.sub(btnName, -3) == "_P2" then
				isVisible = isOwner2
			else
				isVisible = (isOwner1 or isOwner2)
			end

			SetButtonVisibility(button, isVisible)
		end

		local function UpdateAllButtons()
			for _, button in pairs(bFolder:GetChildren()) do
				UpdateVisibilityForButton(button)
			end
		end

		bFolder.ChildAdded:Connect(function(child)
			task.defer(function()
				UpdateVisibilityForButton(child)
			end)
		end)

		if owner1Val then
			owner1Val:GetPropertyChangedSignal("Value"):Connect(UpdateAllButtons)
		end
		if owner2Val then
			owner2Val:GetPropertyChangedSignal("Value"):Connect(UpdateAllButtons)
		end
		UpdateAllButtons()
	end)
end

local tycoons = workspace:WaitForChild("Tycoons")
for _, ty in pairs(tycoons:GetChildren()) do
	setupTycoonListener(ty)
end
tycoons.ChildAdded:Connect(setupTycoonListener)

local function attachForcefieldRadar(forcefieldModel)
	local tycoon = forcefieldModel.Parent
	while tycoon and tycoon.Name ~= "Tycoons" and tycoon.Parent do
		if tycoon:FindFirstChild("Owner1") or tycoon:FindFirstChild("Owner2") then
			break
		end
		tycoon = tycoon.Parent
	end
	if not tycoon then
		return
	end

	local lastHP = forcefieldModel:GetAttribute("CurrentHP") or 9999
	local lastNotifTime = 0
	local function isMyTycoon()
		local o1, o2 = tycoon:FindFirstChild("Owner1"), tycoon:FindFirstChild("Owner2")
		return (o1 and o1.Value == LocalPlayer) or (o2 and o2.Value == LocalPlayer)
	end

	forcefieldModel:GetAttributeChangedSignal("CurrentHP"):Connect(function()
		if not isMyTycoon() then
			return
		end
		local currentHP = forcefieldModel:GetAttribute("CurrentHP")
		if currentHP < lastHP and currentHP > 0 and (tick() - lastNotifTime > 5) then
			lastNotifTime = tick()
			if PromptsModule.baseAttack then
				NotifManager.Show(PromptsModule.baseAttack())
			end
		end
		lastHP = currentHP
	end)

	forcefieldModel:GetAttributeChangedSignal("State"):Connect(function()
		if not isMyTycoon() and forcefieldModel:GetAttribute("State") == "COOLDOWN" and PromptsModule.baseDown then
			NotifManager.Show(PromptsModule.baseDown())
		end
	end)
end
for _, ff in ipairs(CollectionService:GetTagged("Forcefield")) do
	attachForcefieldRadar(ff)
end
CollectionService:GetInstanceAddedSignal("Forcefield"):Connect(attachForcefieldRadar)

local function bindStat(name, parent, label)
	task.spawn(function()
		local obj = parent:WaitForChild(name, 10)
		if not obj then
			return
		end
		local function upd()
			label.Text = (name == "Cash" and "$" or "") .. Functions.Format(obj.Value)
		end
		upd()
		obj:GetPropertyChangedSignal("Value"):Connect(upd)
	end)
end

local Balance = ScreenGui:WaitForChild("Balance", 5)
local Diamonds = ScreenGui:WaitForChild("Diamonds", 5)

if Balance and Balance:FindFirstChild("TextLabel") then
	bindStat("Cash", LocalPlayer:WaitForChild("leaderstats"), Balance.TextLabel)
	local btn = Balance:FindFirstChild("Button")
	if btn then
		btn.MouseButton1Click:Connect(function()
			UIController.Toggle("Shop")
		end)
	end
end

if Diamonds and Diamonds:FindFirstChild("TextLabel") then
	bindStat("Diamonds", LocalPlayer, Diamonds.TextLabel)
	local btn = Diamonds:FindFirstChild("Button")
	if btn then
		btn.MouseButton1Click:Connect(function()
			UIController.Toggle("Shop")
		end)
	end
end

task.spawn(function()
	local groupId = 580137230
	local Show = 30
	local Pause = 300

	while true do
		local success, isInGroup = pcall(function()
			return LocalPlayer:IsInGroup(groupId)
		end)

		if success and isInGroup then
			break 
		end

		if success and not isInGroup and PromptsModule.groupInvite then
			NotifManager.ShowSticky("GroupInvite", PromptsModule.groupInvite(10), -60)
			task.wait(Show)
			NotifManager.RemoveSticky("GroupInvite")
			task.wait(Pause)
		else
			task.wait(5)
		end
	end
end)

UIController.Init()