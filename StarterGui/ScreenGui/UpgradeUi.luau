local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local TweenService = game:GetService("TweenService")

local Player = Players.LocalPlayer
local UpgradesData = Player:WaitForChild("Upgrades") 
local PointsVal = UpgradesData:WaitForChild("Points", 60)
if not PointsVal then
	return
end

local Modules = ReplicatedStorage:WaitForChild("Modules")
local UpgradesConfig = require(Modules:WaitForChild("UpgradeConfig"))
local IDs = require(Modules:WaitForChild("IDs"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local UpgradeRemote = Remotes:WaitForChild("UpgradeStat") 
local NotificationEvent = Remotes:WaitForChild("Notifications")

local UpgradesFrame = script.Parent
local Container = UpgradesFrame:WaitForChild("Upgrade") 
local Navigation = UpgradesFrame:WaitForChild("Navigation")
local PointsLabel = UpgradesFrame:WaitForChild("Points")
local CloseButton = UpgradesFrame:WaitForChild("Close")

local BtnRebirth = Navigation:WaitForChild("Rebirth")
local BtnReset = Navigation:WaitForChild("Reset")

local ScreenGui = UpgradesFrame:FindFirstAncestorOfClass("ScreenGui")
local MenuControlEvent = ScreenGui:WaitForChild("MenuControlEvent", 5)

local function GetMaxLevel(config)
	return config and (config.MaxLevel or config.Max or config.max or config.Levels) or 20
end

local function SetButtonState(button, state)
	if state == "CAN_BUY" then
		button.Active, button.Text, button.BackgroundColor3, button.AutoButtonColor = true, "", Color3.fromRGB(85, 255, 127), true
	elseif state == "NO_POINTS" then
		button.Active, button.Text, button.BackgroundColor3, button.AutoButtonColor = false, "", Color3.fromRGB(163, 162, 165), false
	elseif state == "MAX" then
		button.Active, button.Text, button.BackgroundColor3, button.AutoButtonColor = false, "", Color3.fromRGB(40, 40, 40), false
	end
end

local function UpdateOneItem(itemFrame)
	local config = UpgradesConfig[itemFrame.Name]
	local dataObj = UpgradesData:FindFirstChild(itemFrame.Name)
	if not config or not dataObj then
		return
	end

	local currentLevel, maxLevel = dataObj.Value, GetMaxLevel(config)
	local progressGroup = itemFrame:FindFirstChild("Progress")

	if progressGroup and progressGroup:FindFirstChild("Bar") then
		local percent = math.clamp(currentLevel / maxLevel, 0, 1)
		TweenService:Create(progressGroup.Bar, TweenInfo.new(0.3, Enum.EasingStyle.Quad), {Size = UDim2.new(percent, 0, 1, 0)}):Play()
	end

	local btnUpgrade = itemFrame:FindFirstChild("Upgrade")
	if btnUpgrade then
		if currentLevel >= maxLevel then
			SetButtonState(btnUpgrade, "MAX")
		else
			SetButtonState(btnUpgrade, PointsVal.Value > 0 and "CAN_BUY" or "NO_POINTS")
		end
	end
end

local function UpdateAllUI()
	if PointsVal then
		PointsLabel.Text = "Points: " .. tostring(PointsVal.Value)
	end
	if Container then
		for _, item in pairs(Container:GetChildren()) do
			if item:IsA("Frame") then
				UpdateOneItem(item)
			end
		end
	end
end

for _, itemFrame in pairs(Container:GetChildren()) do
	if itemFrame:IsA("Frame") and UpgradesConfig[itemFrame.Name] then
		local btnUpgrade = itemFrame:WaitForChild("Upgrade")

		btnUpgrade.MouseButton1Click:Connect(function()
			local dataObj = UpgradesData:FindFirstChild(itemFrame.Name)
			if dataObj and PointsVal.Value > 0 and dataObj.Value < GetMaxLevel(UpgradesConfig[itemFrame.Name]) then
				UpgradeRemote:FireServer(itemFrame.Name)
			end
		end)

		local dataObj = UpgradesData:FindFirstChild(itemFrame.Name)
		if dataObj then
			local lastLevel = dataObj.Value
			UpdateOneItem(itemFrame)
			dataObj:GetPropertyChangedSignal("Value"):Connect(function()
				UpdateOneItem(itemFrame)
				if dataObj.Value > lastLevel then
					local config = UpgradesConfig[itemFrame.Name]
					NotificationEvent:Fire("Upgrade", itemFrame.Name, config and (config.amount or config.Increment) or 1)
				end
				lastLevel = dataObj.Value
			end)
		end
	end
end

if PointsVal then
	PointsVal:GetPropertyChangedSignal("Value"):Connect(UpdateAllUI)
end

BtnRebirth.MouseButton1Click:Connect(function()
	if MenuControlEvent then
		MenuControlEvent:Fire("Open", "Rebirth")
	end
end)
CloseButton.MouseButton1Click:Connect(function()
	if MenuControlEvent then
		MenuControlEvent:Fire("Close", "Upgrades")
	end
end)

BtnReset.MouseButton1Click:Connect(function()
	if IDs.DevProducts and IDs.DevProducts.ResetUpgrade then
		MarketplaceService:PromptProductPurchase(Player, IDs.DevProducts.ResetUpgrade)
	end
end)

UpgradesFrame:GetPropertyChangedSignal("Visible"):Connect(function()
	if UpgradesFrame.Visible then
		UpdateAllUI()
	end
end)
UpdateAllUI()