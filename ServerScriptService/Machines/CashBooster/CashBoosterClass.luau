local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Players = game:GetService("Players")

local CashBooster = {}
CashBooster.__index = CashBooster

local BOOSTER_DURATION = 180
local BOOSTER_COST = 20

local CONFIG = {
	ColorActive = Color3.fromRGB(0, 255, 0),
	ColorInactive = Color3.fromRGB(255, 0, 0),
}

function CashBooster.new(model)
	local self = setmetatable({}, CashBooster)
	self.Model = model

	-- Flags & Storage
	self.OwnerPlayer = nil
	self.IsActive = false
	self.Connections = {}
	self.TimerThread = nil

	-- Visual Elements
	self.Monitor = model:WaitForChild("Monitor")
	local guiPart = self.Monitor:WaitForChild("Gui")
	self.DynamicText = guiPart:WaitForChild("SurfaceGui"):WaitForChild("Dynamic")

	self.PromptPart = self.Monitor:WaitForChild("Prompt")
	self.Prompt = self.PromptPart:FindFirstChildWhichIsA("ProximityPrompt") or Instance.new("ProximityPrompt", self.PromptPart)

	self.ColorPart = self.Monitor:WaitForChild("Colorpart")
	if self.ColorPart then
		self.ColorPart.Color = CONFIG.ColorActive
	end

	self.Tesla = model:WaitForChild("Tesla")
	self.Ball = self.Tesla:WaitForChild("Ball")
	self.Bolt = self.Ball:WaitForChild("Bolt") 

	self:_InitOwner()
	self:_SetupPrompt()
	self:_StartTimerLoop()

	self.Prompt.Enabled = true
	self:_UpdateVisuals()

	local destroyConn
	destroyConn = self.Model.AncestryChanged:Connect(function(_, parent)
		if not parent or not self.Model:IsDescendantOf(workspace) then
			self:Cleanup()
		end
	end)
	table.insert(self.Connections, destroyConn)

	return self
end

function CashBooster:_InitOwner()
	local purchasedFolder = self.Model.Parent
	if not purchasedFolder or purchasedFolder.Name ~= "PurchasedObjects" then
		return
	end

	local tycoon = purchasedFolder.Parent
	if not tycoon then
		return
	end
	self.Tycoon = tycoon

	local slot = (string.sub(self.Model.Name, -2) == "P2") and 2 or 1
	local ownerVal = tycoon:FindFirstChild("Owner" .. slot) or tycoon:WaitForChild("Owner" .. slot, 10)

	if ownerVal then
		self.OwnerPlayer = ownerVal.Value

		local ownerConn = ownerVal:GetPropertyChangedSignal("Value"):Connect(function()
			self.OwnerPlayer = ownerVal.Value
			self:_UpdateVisuals()
		end)
		table.insert(self.Connections, ownerConn)
	end
end

local function FormatTime(seconds)
	local h = math.floor(seconds / 3600)
	local m = math.floor((seconds % 3600) / 60)
	local s = seconds % 60
	return string.format("%02d:%02d:%02d", h, m, s)
end

function CashBooster:_UpdateVisuals()
	if not self.OwnerPlayer then
		self.DynamicText.Text = "DISABLED"
		self.DynamicText.TextColor3 = CONFIG.ColorInactive
		self.Prompt.ActionText = "Activate"
		self.Prompt.ObjectText = BOOSTER_COST .. " Diamonds"
		self.Bolt.Enabled = false
		self.IsActive = false
		return
	end

	local playerData = _G.GetPlayerData(self.OwnerPlayer)
	if not playerData then
		return
	end

	local timeLeft = playerData:Get("BoosterTime") or 0

	if timeLeft > 0 then
		self.IsActive = true
		self.DynamicText.Text = FormatTime(timeLeft)
		self.DynamicText.TextColor3 = CONFIG.ColorActive

		self.Prompt.ActionText = "Add Duration"
		self.Prompt.ObjectText = BOOSTER_COST .. " Diamonds"
		self.Bolt.Enabled = true
	else
		self.IsActive = false
		self.DynamicText.Text = "DISABLED"
		self.DynamicText.TextColor3 = CONFIG.ColorInactive

		self.Prompt.ActionText = "Activate"
		self.Prompt.ObjectText = BOOSTER_COST .. " Diamonds"
		self.Bolt.Enabled = false
	end
end

function CashBooster:_StartTimerLoop()
	-- Simpan thread agar bisa dibunuh dengan paksa saat mesin dihancurkan
	self.TimerThread = task.spawn(function()
		while true do
			task.wait(1)

			if self.OwnerPlayer then
				local playerData = _G.GetPlayerData(self.OwnerPlayer)
				if playerData then
					local timeLeft = playerData:Get("BoosterTime") or 0

					if timeLeft > 0 then
						timeLeft -= 1
						playerData.Stores.BoosterTime:Set(timeLeft)

						if timeLeft == 0 then
							local Remotes = game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
							if Remotes and Remotes:FindFirstChild("Booster") then
								Remotes.Booster:FireClient(self.OwnerPlayer, "Expired")
							end
						end
						self:_UpdateVisuals()
					end
				end
			end
		end
	end)
end

function CashBooster:_SetupPrompt()
	self.Prompt.HoldDuration = 0.15

	local promptConn = self.Prompt.Triggered:Connect(function(player)
		if player ~= self.OwnerPlayer then
			return
		end

		if self.ColorPart then
			self.ColorPart.Color = CONFIG.ColorInactive
			task.delay(0.15, function()
				if self.ColorPart then
					self.ColorPart.Color = CONFIG.ColorActive
				end
			end)
		end

		local playerData = _G.GetPlayerData(player)
		if not playerData then
			return
		end

		local currentDiamonds = playerData:Get("Diamonds") or 0

		if currentDiamonds >= BOOSTER_COST then
			playerData:AddDiamond(-BOOSTER_COST)
			playerData.Stores.BoosterTime:Increment(BOOSTER_DURATION)

			if Remotes and Remotes:FindFirstChild("Booster") then
				Remotes.Booster:FireClient(player, "Bought")
			end

			self:_UpdateVisuals()
		else
			if Remotes and Remotes:FindFirstChild("Purchase") then
				Remotes.Purchase:FireClient(player, "Failed", "Diamond", BOOSTER_COST - currentDiamonds)
			end
		end
	end)

	table.insert(self.Connections, promptConn)
end

function CashBooster:Cleanup()
	-- 1. Bunuh Looping Timer secara paksa
	if self.TimerThread then
		task.cancel(self.TimerThread)
		self.TimerThread = nil
	end

	-- 2. Putuskan semua event connections
	for _, conn in ipairs(self.Connections) do
		if conn and typeof(conn) == "RBXScriptConnection" and conn.Connected then
			conn:Disconnect()
		end
	end
	table.clear(self.Connections)
end

return CashBooster