local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")

local Player = Players.LocalPlayer
local PlayerStats = Player:WaitForChild("leaderstats", 60) 
if not PlayerStats then
	return
end

local CashStat = PlayerStats:WaitForChild("Cash", 60)
local LifeStat = PlayerStats:WaitForChild("Life", 60)
if not CashStat or not LifeStat then
	return
end

local Modules = ReplicatedStorage:WaitForChild("Modules")
local IDs = require(Modules:WaitForChild("IDs"))
local Functions = require(Modules:WaitForChild("Functions"))
local RebirthsModule = require(Modules:WaitForChild("RebirthConfig"))

-- GUI REFERENCES
local RebirthFrame = script.Parent
local CloseButton = RebirthFrame:WaitForChild("Close")
local LblCost = RebirthFrame:WaitForChild("Cost")
local BtnRebirth = RebirthFrame:WaitForChild("Rebirth") 
local BtnSkip = RebirthFrame:WaitForChild("Skip")    
local NavFrame = RebirthFrame:WaitForChild("Navigation")
local BtnNav = NavFrame:IsA("GuiButton") and NavFrame or NavFrame:FindFirstChildWhichIsA("GuiButton")

-- GLOBAL CONTROLLERS
local ScreenGui = RebirthFrame:FindFirstAncestorOfClass("ScreenGui")
local MenuControlEvent = ScreenGui:WaitForChild("MenuControlEvent")
local NotificationEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Notifications")
local RebirthRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Rebirth")
local SKIP_PRODUCT_ID = IDs.DevProducts.SkipRebirth

local PromptsModule = nil
pcall(function()
	PromptsModule = require(ScreenGui:WaitForChild("UI"):WaitForChild("Prompts"))
end)

local function Notify(text)
	if type(_G.ShowNotif) == "function" then
		_G.ShowNotif(text)
	else
		warn("UI Global belum siap: " .. tostring(text))
	end
end

local function GetCostFromModule()
	local cleanLife = string.gsub(tostring(LifeStat.Value), "%D", "")
	local currentLife = tonumber(cleanLife) or 0
	return RebirthsModule.GetRebirthPrice and RebirthsModule.GetRebirthPrice(currentLife) or 0
end

local function UpdateUI()
	local cost = GetCostFromModule()
	local currentCash = tonumber(CashStat.Value) or Functions.ShortToLong(CashStat.Value) or 0

	LblCost.Text = "Cost: $" .. Functions.Format(cost)

	if currentCash >= cost then
		LblCost.TextColor3 = Color3.fromRGB(85, 255, 127)
		BtnRebirth.Active = true
		BtnRebirth.Text = "Rebirth" -- Kembalikan teks
	else
		LblCost.TextColor3 = Color3.fromRGB(255, 85, 85)
		BtnRebirth.Text = "Rebirth"
	end
end

local isProcessing = false

BtnRebirth.MouseButton1Click:Connect(function()
	if isProcessing then
		return
	end

	if not Functions.getOwnerTycoon(Player) then
		if PromptsModule and PromptsModule.claimFirst then
			Notify(PromptsModule.claimFirst())
		end
		return 
	end

	local cost = GetCostFromModule()
	local currentCash = tonumber(CashStat.Value) or Functions.ShortToLong(CashStat.Value) or 0

	if currentCash >= cost then
		isProcessing = true
		BtnRebirth.Text = "Rebirthing..."
		RebirthRemote:FireServer()

		task.delay(3, function()
			isProcessing = false
			UpdateUI()
		end)
	else
		if PromptsModule and PromptsModule.funds then
			Notify(PromptsModule.funds(Functions.Format(cost)))
		end
	end
end)

BtnSkip.MouseButton1Click:Connect(function()
	if not Functions.getOwnerTycoon(Player) then
		if PromptsModule and PromptsModule.claimFirst then
			Notify(PromptsModule.claimFirst())
		end
		return 
	end
	if SKIP_PRODUCT_ID then
		MarketplaceService:PromptProductPurchase(Player, SKIP_PRODUCT_ID)
	end
end)

if BtnNav then
	BtnNav.MouseButton1Click:Connect(function()
		MenuControlEvent:Fire("Open", "Upgrades")
	end)
end

CloseButton.MouseButton1Click:Connect(function()
	MenuControlEvent:Fire("Close", "Rebirth")
end)

RebirthRemote.OnClientEvent:Connect(function(newLife)
	isProcessing = false
	MenuControlEvent:Fire("Close", "Rebirth")

	local fmtLife = Functions.Ordinal(tonumber(newLife) or 0)
	if type(_G.ShowNotif) == "function" and PromptsModule then
		if PromptsModule.rebirth then
			_G.ShowNotif(PromptsModule.rebirth(fmtLife))
		end
		task.delay(1.0, function()
			if PromptsModule.rebirthPoints then
				_G.ShowNotif(PromptsModule.rebirthPoints(1))
			end
		end)
	end
end)

CashStat:GetPropertyChangedSignal("Value"):Connect(UpdateUI)
LifeStat:GetPropertyChangedSignal("Value"):Connect(UpdateUI)
RebirthFrame:GetPropertyChangedSignal("Visible"):Connect(function()
	if RebirthFrame.Visible then
		UpdateUI()
	end
end)
UpdateUI()