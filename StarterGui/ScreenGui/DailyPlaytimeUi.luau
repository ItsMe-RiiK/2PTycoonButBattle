local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")

local Player = Players.LocalPlayer

local Frame = script.Parent
local Content = Frame:WaitForChild("Content")
local ClaimAllBtn = Frame:WaitForChild("Claim All")
local InstantBtn = Frame:WaitForChild("InstantClaim")
local CloseBtn = Frame:WaitForChild("Close")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local DailyRewards = require(Modules:WaitForChild("DailyRewards"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local DailyEvent = Remotes:WaitForChild("Daily") 
local Productsmodule = require(Modules:WaitForChild("IDs"))
local NotificationEvent = Remotes:WaitForChild("Notifications")
local FramePlaytime = script.Parent.Parent

local joinTime = os.time()
local savedPlaytime = 0 
local claimedSlots = {}
local isInstantUnlocked = false
local isVIP = false
local isTimerRunning = false
local INSTANT_PRODUCT_ID = Productsmodule.DevProducts and Productsmodule.DevProducts.InstantClaimDailyPlaytime

local function FormatTime(seconds)
	if not seconds or seconds <= 0 then
		return "00:00"
	end
	local m = math.floor(seconds / 60)
	local s = seconds % 60
	return string.format("%02d:%02d", m, s)
end

local function FindObject(parent1, parent2, name)
	local obj = parent1:FindFirstChild(name)
	if not obj and parent2 then
		obj = parent2:FindFirstChild(name)
	end
	return obj
end

local function UpdateUI()
	local timePlayed = (os.time() - joinTime) + savedPlaytime 

	for i, config in ipairs(DailyRewards.Playtime) do
		local itemFrame = Content:FindFirstChild(tostring(i))
		if itemFrame then
			local innerFrame = itemFrame:FindFirstChild("Frame")
			if innerFrame then
				local btnClaimed = FindObject(innerFrame, itemFrame, "Claimed")
				local btnLocked  = FindObject(innerFrame, itemFrame, "Locked")
				local groupClaim = FindObject(innerFrame, itemFrame, "Claim")
				local timerLbl   = FindObject(innerFrame, itemFrame, "TimeStamp")
				local rewardLbl  = FindObject(innerFrame, itemFrame, "Amount")

				if rewardLbl then
					local amt = isVIP and math.round(config.Reward * 1.5) or config.Reward
					rewardLbl.Text = tostring(amt)
					rewardLbl.TextColor3 = isVIP and Color3.fromRGB(255, 215, 0) or Color3.fromRGB(255, 255, 255)
				end

				local isClaimed = claimedSlots[tostring(i)]
				if isClaimed then
					if btnClaimed then
						btnClaimed.Visible = true
					end
					if btnLocked then
						btnLocked.Visible = false
					end
					if groupClaim then
						groupClaim.Visible = false
					end
					if timerLbl then
						timerLbl.Text = "Completed"
					end
				else
					local timeLeft = config.Seconds - timePlayed
					local isReady = isInstantUnlocked or (timeLeft <= 0)

					if isReady then
						if btnClaimed then
							btnClaimed.Visible = false
						end
						if btnLocked then
							btnLocked.Visible = false
						end
						if groupClaim then
							groupClaim.Visible = true
						end
						if timerLbl then
							timerLbl.Text = "Ready!"
						end
					else
						if btnClaimed then
							btnClaimed.Visible = false
						end
						if btnLocked then
							btnLocked.Visible = true
						end
						if groupClaim then
							groupClaim.Visible = false
						end
						if timerLbl then
							timerLbl.Text = FormatTime(timeLeft)
						end
					end
				end
			end
		end
	end
end

local function StartTimer()
	if isTimerRunning then
		return
	end
	isTimerRunning = true
	UpdateUI()

	task.spawn(function()
		while isTimerRunning do
			task.wait(1)
			if FramePlaytime.Visible then
				UpdateUI()
			end
		end
	end)
end

local function StopTimer()
	isTimerRunning = false
end

-- Menyambungkan Tombol Klaim di masing-masing Slot
for i, config in ipairs(DailyRewards.Playtime) do
	local itemFrame = Content:FindFirstChild(tostring(i))
	if itemFrame then
		local innerFrame = itemFrame:FindFirstChild("Frame")
		if innerFrame then
			local claimGroup = FindObject(innerFrame, itemFrame, "Claim")
			if claimGroup then
				local realButton = claimGroup:FindFirstChild("Button")
				if realButton then
					realButton.MouseButton1Click:Connect(function()
						if claimGroup.Visible then
							DailyEvent:FireServer("ClaimPlaytime", i)
						end
					end)
				end
			end
		end
	end
end

DailyEvent.OnClientEvent:Connect(function(action, data)
	if action == "SyncPlaytime" and data then
		joinTime = data.JoinTime
		savedPlaytime = data.SavedTime or 0
		claimedSlots = data.ClaimedData or {}
		isInstantUnlocked = data.IsInstant
		isVIP = data.IsVIP or false 

		UpdateUI()
		StartTimer()

	elseif action == "PlaytimeClaimSuccess" then
		local index = tonumber(data)
		if index then
			claimedSlots[tostring(index)] = true
			local config = DailyRewards.Playtime[index]
			if config and NotificationEvent then
				local rewardAmount = isVIP and math.round(config.Reward * 1.5) or config.Reward
				NotificationEvent:Fire("CollectionDiamond", rewardAmount)
			end
		end
		UpdateUI()

	elseif action == "PlaytimeClaimAllSuccess" then
		if data and NotificationEvent then
			NotificationEvent:Fire("CollectionDiamond", data)
		end

	elseif action == "InstantPlaytimeUnlocked" then
		isInstantUnlocked = true
		UpdateUI()
	end
end)

local ScreenGui = FramePlaytime:FindFirstAncestorOfClass("ScreenGui")
local MenuControlEvent = ScreenGui and ScreenGui:FindFirstChild("MenuControlEvent")

if CloseBtn then
	CloseBtn.MouseButton1Click:Connect(function()
		if MenuControlEvent then
			MenuControlEvent:Fire("Close", "Daily")
		else
			FramePlaytime.Visible = false
		end
		StopTimer()
	end)
end

FramePlaytime:GetPropertyChangedSignal("Visible"):Connect(function()
	if FramePlaytime.Visible then
		DailyEvent:FireServer("RequestPlaytimeData")
	else
		StopTimer()
	end
end)

ClaimAllBtn.MouseButton1Click:Connect(function()
	DailyEvent:FireServer("ClaimAllPlaytime")
end)

InstantBtn.MouseButton1Click:Connect(function()
	if INSTANT_PRODUCT_ID then
		MarketplaceService:PromptProductPurchase(Player, INSTANT_PRODUCT_ID)
	end
end)