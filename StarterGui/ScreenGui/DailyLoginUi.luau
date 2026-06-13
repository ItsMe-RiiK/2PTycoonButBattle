local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")

local LocalPlayer = Players.LocalPlayer
local FrameLogin = script.Parent 

-- [1] MODULES & REMOTE
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local DailyRemote = Remotes:WaitForChild("Daily") 
local NotificationEvent = Remotes:WaitForChild("Notifications")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Functions = require(Modules:WaitForChild("Functions"))
local IDsData = require(Modules:WaitForChild("IDs")) 
local DailyRewardsData = require(Modules:WaitForChild("DailyRewards"))

local SKIP_PRODUCT_ID = IDsData.DevProducts.SkipDailyLogin

-- [2] UI REFERENCES
local LoginItems = FrameLogin:WaitForChild("Items")
local LoginTimerLabel = FrameLogin:WaitForChild("TimerLabel")
local CloseButton = FrameLogin:FindFirstChild("Close") 

-- [3] VARIABLES
local currentStreak = 1
local nextClaimTime = 0
local claimedToday = false
local isVIP = false 
local isDataLoaded = false 

-- [4] FUNGSI UPDATE VISUAL KARTU
local function UpdateDayCard(dayIndex, status, baseReward)
	local dayFrame = LoginItems:FindFirstChild("Day"..dayIndex)
	if not dayFrame then
		return
	end

	local frameContent = dayFrame:FindFirstChild("Frame")
	local lblAmount = frameContent and frameContent:FindFirstChild("Amount")

	local btnClaimed = dayFrame:FindFirstChild("Claimed")
	local btnLocked = dayFrame:FindFirstChild("Locked")
	local groupClaim = dayFrame:FindFirstChild("Claim")
	local groupSkip = dayFrame:FindFirstChild("Skip")

	if btnClaimed then
		btnClaimed.Visible = (status == "Claimed")
	end
	if btnLocked then
		btnLocked.Visible = (status == "Locked")
	end

	if groupClaim then
		groupClaim.Visible = (status == "Ready")
		local realBtn = groupClaim:FindFirstChild("Button")
		if realBtn and status == "Ready" then
			if not realBtn:GetAttribute("Connected") then
				realBtn:SetAttribute("Connected", true)
				realBtn.MouseButton1Click:Connect(function()
					DailyRemote:FireServer("Claim")
				end)
			end
		end
	end

	if groupSkip then
		groupSkip.Visible = (status == "Skip")
		local realBtn = groupSkip:FindFirstChild("Button")
		if realBtn and status == "Skip" then
			if not realBtn:GetAttribute("Connected") then
				realBtn:SetAttribute("Connected", true)
				realBtn.MouseButton1Click:Connect(function()
					MarketplaceService:PromptProductPurchase(LocalPlayer, SKIP_PRODUCT_ID)
				end)
			end
		end
	end

	if lblAmount then
		local finalVal = isVIP and math.floor(baseReward * 1.5) or baseReward
		lblAmount.TextColor3 = isVIP and Color3.fromRGB(255, 215, 0) or Color3.fromRGB(255, 255, 255)
		lblAmount.Text = Functions.Format(finalVal)
	end
end

local function RefreshUI()
	local timeLeft = nextClaimTime - os.time()
	local isReady = timeLeft <= 0

	local activeDayIndex = math.clamp(currentStreak, 1, 7)

	for i = 1, 7 do
		local status = "Locked"
		local rewardData = DailyRewardsData.Login["Day"..i] or 0

		if i < activeDayIndex then
			status = "Claimed"

		elseif i == activeDayIndex then
			if claimedToday then
				status = "Skip"
			else
				status = isReady and "Ready" or "Skip"
			end

		else
			status = "Locked"
		end

		if currentStreak == 1 and claimedToday and i == 1 then
			status = "Skip"
		elseif currentStreak == 1 and claimedToday and i > 1 then
			status = "Locked"
		end

		UpdateDayCard(i, status, rewardData)
	end

	if isReady and not claimedToday then
		LoginTimerLabel.Text = "REWARD READY!"
		LoginTimerLabel.TextColor3 = Color3.new(0, 1, 0)
	else
		if timeLeft > 0 then
			local h = math.floor(timeLeft / 3600)
			local m = math.floor((timeLeft % 3600) / 60)
			local s = timeLeft % 60
			LoginTimerLabel.Text = string.format("NEXT REWARD: %02d:%02d:%02d", h, m, s)
			LoginTimerLabel.TextColor3 = Color3.new(1, 1, 1)
		else
			LoginTimerLabel.Text = isDataLoaded and "REFRESH UI!" or "LOADING..."
		end
	end
end

local ScreenGui = FrameLogin:FindFirstAncestorOfClass("ScreenGui")
local MenuControlEvent = ScreenGui and ScreenGui:FindFirstChild("MenuControlEvent")

if CloseButton then
	CloseButton.MouseButton1Click:Connect(function()
		if MenuControlEvent then
			MenuControlEvent:Fire("Close", "Daily")
		else
			FrameLogin.Parent.Visible = false
		end
	end)
end

FrameLogin:GetPropertyChangedSignal("Visible"):Connect(function()
	if FrameLogin.Visible then
		RefreshUI()
		DailyRemote:FireServer("RequestData")
	end
end)

task.spawn(function()
	while task.wait(1) do
		if FrameLogin.Visible then
			RefreshUI()
		end
	end
end)

DailyRemote.OnClientEvent:Connect(function(action, data)
	if action == "Sync" and data then
		local wasClaimed = claimedToday
		local wasLoaded = isDataLoaded

		currentStreak = data.Streak or 1
		nextClaimTime = data.NextClaimTime or (os.time() + 86400)
		claimedToday = data.ClaimedToday or false
		isVIP = data.IsVIP or false 
		isDataLoaded = true

		if wasLoaded and not wasClaimed and claimedToday then
			local claimedDayIndex = currentStreak - 1
			if claimedDayIndex < 1 then
				claimedDayIndex = 7
			end
			local rewardBase = DailyRewardsData.Login["Day"..claimedDayIndex] or 0
			local finalReward = isVIP and math.floor(rewardBase * 1.5) or rewardBase
			NotificationEvent:Fire("CollectionDiamond", finalReward)
		end

		RefreshUI()
	end
end)

DailyRemote:FireServer("RequestData")