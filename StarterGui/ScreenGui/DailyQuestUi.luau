local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local MarketplaceService = game:GetService("MarketplaceService")

local LocalPlayer = Players.LocalPlayer
local QuestFrame = script.Parent 

local Content = QuestFrame:WaitForChild("Content") 
local TimeStamp = QuestFrame:WaitForChild("TimeStamp") 
local CloseButton = QuestFrame:FindFirstChild("Close")
local RefreshButton = QuestFrame:WaitForChild("Refresh") 

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local DailyRemote = Remotes:WaitForChild("Daily")
local NotificationEvent = Remotes:WaitForChild("Notifications")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Functions = require(Modules:WaitForChild("Functions"))
local IDsData = require(Modules:WaitForChild("IDs")) 
local DailyRewardsModule = require(Modules:WaitForChild("DailyRewards")) 

local REFRESH_PRODUCT_ID = IDsData.DevProducts.RefreshQuest 

local activeQuests = {} 
local nextResetTime = 0
local isVIP = false
local isDataLoaded = false 

local function UpdateQuestSlot(slotIndex, questKey, questProgress)
	local slotName = "Quest" .. slotIndex 
	local slotFrame = Content:FindFirstChild(slotName)

	if not slotFrame then
		return
	end

	local infoFrame = slotFrame:FindFirstChild("Frame") or slotFrame:FindFirstChild("frame")
	if not infoFrame then
		return
	end

	local progressGroup = infoFrame:FindFirstChild("Progress") 

	local config = questKey and DailyRewardsModule.Quest[questKey] or nil
	local current = 0
	local target = 100
	local descText = "Loading..."
	local rewardAmount = 0
	local hasData = false

	if config then
		hasData = true
		current = questProgress or 0
		target = config.amount or 100
		descText = config.desc or "No Desc"
		rewardAmount = config.reward or 0
	else
		current = 0
		target = 100
		descText = isDataLoaded and "No Active Quest" or "Fetching Data..."
	end

	local lblDesc = infoFrame:FindFirstChild("desc") or infoFrame:FindFirstChild("Desc")
	local lblReward = infoFrame:FindFirstChild("textLabel") or infoFrame:FindFirstChild("TextLabel")

	if lblDesc then
		lblDesc.Text = descText
		lblDesc.TextColor3 = Color3.fromRGB(255, 255, 255) 
	end

	if lblReward then
		local finalReward = rewardAmount
		if isVIP then
			finalReward = math.floor(rewardAmount * 1.5) 
			lblReward.TextColor3 = Color3.fromRGB(255, 215, 0)
		else
			lblReward.TextColor3 = Color3.fromRGB(255, 255, 255) 
		end
		lblReward.Text = hasData and Functions.Format(finalReward) or "-"
	end

	local progressBar = nil
	local lblAmount = nil

	if progressGroup then
		progressBar = progressGroup:FindFirstChild("Bar")
		lblAmount = progressGroup:FindFirstChild("amount")
	end

	local percent = current / target
	if percent < 0 then
		percent = 0
	end
	if percent > 1 then
		percent = 1
	end

	if lblAmount then
		lblAmount.Text = tostring(current) .. " / " .. tostring(target)
		if current >= target and hasData then
			lblAmount.TextColor3 = Color3.fromRGB(85, 255, 127) 
		else
			lblAmount.TextColor3 = Color3.fromRGB(255, 255, 255)
		end
	end

	if progressBar then
		if percent <= 0 or (not hasData) then
			progressBar.Visible = false
			progressBar.Size = UDim2.new(0, 0, 1, 0)
		else
			progressBar.Visible = true
			local targetSize = UDim2.new(percent, 0, 1, 0)
			local tweenInfo = TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			TweenService:Create(progressBar, tweenInfo, {Size = targetSize}):Play()

			if percent >= 1 then
				progressBar.BackgroundColor3 = Color3.fromRGB(85, 255, 127) 
			else
				progressBar.BackgroundColor3 = Color3.fromRGB(255, 170, 0) 
			end
		end
	end
end

local function RefreshAllQuests()
	local sortedKeys = {}
	for key, _ in pairs(activeQuests) do
		table.insert(sortedKeys, key)
	end
	table.sort(sortedKeys)

	for i = 1, 3 do
		local key = sortedKeys[i]
		if key then
			local data = activeQuests[key]
			UpdateQuestSlot(i, key, data.Progress)
		else
			UpdateQuestSlot(i, nil, 0)
		end
	end
end

task.spawn(function()
	while true do
		task.wait(1)
		if QuestFrame.Visible then
			local timeLeft = nextResetTime - os.time()
			if timeLeft < 0 then
				timeLeft = 0
			end

			local h = math.floor(timeLeft / 3600)
			local m = math.floor((timeLeft % 3600) / 60)
			local s = timeLeft % 60
			TimeStamp.Text = string.format("QUESTS RESET IN: %02d:%02d:%02d", h, m, s)
		end
	end
end)

QuestFrame:GetPropertyChangedSignal("Visible"):Connect(function()
	if QuestFrame.Visible then
		RefreshAllQuests()
		DailyRemote:FireServer("RequestQuestData")
	end
end)

local ScreenGui = QuestFrame:FindFirstAncestorOfClass("ScreenGui")
local MenuControlEvent = ScreenGui and ScreenGui:FindFirstChild("MenuControlEvent")

if CloseButton then
	CloseButton.MouseButton1Click:Connect(function()
		if MenuControlEvent then
			MenuControlEvent:Fire("Close", "Daily")
		else
			local CanvasGroupDaily = QuestFrame.Parent
			CanvasGroupDaily.Visible = false
		end
	end)
end

if RefreshButton then
	RefreshButton.MouseButton1Click:Connect(function()
		MarketplaceService:PromptProductPurchase(LocalPlayer, REFRESH_PRODUCT_ID)
	end)
end

DailyRemote.OnClientEvent:Connect(function(action, arg1, arg2)
	if action == "SyncQuestData" then
		local data = arg1
		if data then
			activeQuests = data.ActiveQuests or {}
			nextResetTime = data.NextReset or (os.time() + 86400)
			isVIP = data.IsVIP or false
			isDataLoaded = true 
			RefreshAllQuests()
		end

	elseif action == "UpdateQuestProgress" then
		local questKey = arg1
		local newProgress = arg2
		if activeQuests[questKey] then
			activeQuests[questKey].Progress = newProgress
			RefreshAllQuests()
		end

	elseif action == "QuestClaimed" then
		local rewardAmount = arg1
		NotificationEvent:Fire("CollectionDiamond", rewardAmount)
	end
end)

DailyRemote:FireServer("RequestQuestData")