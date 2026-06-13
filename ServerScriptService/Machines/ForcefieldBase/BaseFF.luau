local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ForcefieldBase = {}
ForcefieldBase.__index = ForcefieldBase

local CONFIG = {
	BaseHP = 500,
	HPPerUpgrade = 100,
	MaxUpgradeLevel = 20,

	CooldownTime = 30,
	RegenDelay = 5,
	RegenPerTick = 0.05,

	ColorFull = Color3.fromRGB(33, 84, 185),
	ColorLow = Color3.fromRGB(255, 0, 0),

	TextGreen = Color3.fromRGB(0, 255, 0),
	TextRed = Color3.fromRGB(255, 0, 0),
	TextBlue = Color3.fromRGB(0, 150, 255)
}

function ForcefieldBase.new(model)
	local self = setmetatable({}, ForcefieldBase)
	self.Model = model

	self.IsActive = true
	self.Connections = {}
	self.CooldownThread = nil
	self.RegenConnection = nil

	self.Monitor = model:WaitForChild("Monitor")
	self.PromptPart = self.Monitor:WaitForChild("Prompt")
	self.ColorPart = self.Monitor:WaitForChild("Colorpart")
	local guiPart = self.Monitor:WaitForChild("Gui")
	self.DynamicText = guiPart:WaitForChild("SurfaceGui"):WaitForChild("Dynamic")

	self.Prompt = self.PromptPart:FindFirstChildWhichIsA("ProximityPrompt") or Instance.new("ProximityPrompt", self.PromptPart)

	self.ShieldParts = {}
	for _, child in ipairs(model:GetChildren()) do
		if child:IsA("BasePart") and string.match(string.lower(child.Name), "forcefield") then
			table.insert(self.ShieldParts, child)
		end
	end

	self.State = "ACTIVE" -- "ACTIVE", "COOLDOWN", "DISABLED"
	self.CurrentMaxHP = 0
	self.CurrentHP = 0
	self.LastDamageTime = tick()
	self.IsResettingHealth = false

	self:_InitTycoon()
	if not self.Tycoon then
		return self
	end

	self:_SetupDummyHumanoid()
	self:_CalculatePotentialHP(true)
	self:_SetupPrompt()
	self:_StartRegenLoop()

	self:_UpdateStateVisuals()
	self:_UpdateHealthVisuals()

	local destroyConn
	destroyConn = self.Model.AncestryChanged:Connect(function(_, parent)
		if not parent or not self.Model:IsDescendantOf(workspace) then
			self:Cleanup()
		end
	end)
	table.insert(self.Connections, destroyConn)

	return self
end

function ForcefieldBase:_InitTycoon()
	-- Pencarian Tycoon O(1)
	local parentFolder = self.Model.Parent
	if not parentFolder or (parentFolder.Name ~= "PurchasedObjects" and parentFolder.Name ~= "Essentials") then
		return
	end
	self.Tycoon = parentFolder.Parent
end

function ForcefieldBase:_SetupDummyHumanoid()
	self.Humanoid = Instance.new("Humanoid")
	self.Humanoid.RequiresNeck = false 
	self.Humanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, false)

	self.Humanoid.MaxHealth = 100000 
	self.Humanoid.Health = 100000
	self.Humanoid.Name = "ShieldHumanoid"

	if #self.ShieldParts > 0 then
		self.ShieldParts[1].Name = "HumanoidRootPart"
	end

	self.Humanoid.Parent = self.Model

	-- Pantau damage senjata dari luar
	local humConn = self.Humanoid:GetPropertyChangedSignal("Health"):Connect(function()
		if self.IsResettingHealth or self.State ~= "ACTIVE" then
			return
		end

		local damage = 100000 - self.Humanoid.Health
		if damage > 0 then
			self:_TakeDamage(damage)

			self.IsResettingHealth = true
			self.Humanoid.Health = 100000
			self.IsResettingHealth = false
		end
	end)
	table.insert(self.Connections, humConn)

	self:_StartTouchListener()
end

function ForcefieldBase:_StartTouchListener()
	for _, part in ipairs(self.ShieldParts) do
		local touchConn = part.Touched:Connect(function(hit)
			if self.State ~= "ACTIVE" then
				return
			end

			local char = hit.Parent
			local hum = char:FindFirstChild("Humanoid")
			if not hum or hum.Health <= 0 then
				return
			end

			local player = Players:GetPlayerFromCharacter(char)
			if not player then
				return
			end

			-- Validasi Owner (O(1))
			local o1 = self.Tycoon:FindFirstChild("Owner1")
			local o2 = self.Tycoon:FindFirstChild("Owner2")
			if (o1 and o1.Value == player) or (o2 and o2.Value == player) then
				return
			end

			-- Kill pemain musuh
			hum:SetAttribute("KilledByWeapon", true)
			hum.Health = 0

			local victimData = _G.GetPlayerData(player)
			if victimData then
				victimData:AddDeaths(1)
			end
		end)
		table.insert(self.Connections, touchConn)
	end
end

function ForcefieldBase:_GetPlayerUpgradeLevel(player)
	if not player then
		return 0
	end
	local playerData = _G.GetPlayerData(player)
	if playerData and playerData.Stores and playerData.Stores.ForcefieldUpgrade then
		return playerData.Stores.ForcefieldUpgrade:Get(0)
	end
	return 0
end

function ForcefieldBase:_CalculatePotentialHP(applyToMax)
	if not self.Tycoon then
		return
	end

	local o1 = self.Tycoon:FindFirstChild("Owner1")
	local o2 = self.Tycoon:FindFirstChild("Owner2")

	local hp1, hp2 = 0, 0

	if o1 and o1.Value then
		local lvl = math.clamp(self:_GetPlayerUpgradeLevel(o1.Value), 0, CONFIG.MaxUpgradeLevel)
		hp1 = CONFIG.BaseHP + (lvl * CONFIG.HPPerUpgrade)
	end

	if o2 and o2.Value then
		local lvl = math.clamp(self:_GetPlayerUpgradeLevel(o2.Value), 0, CONFIG.MaxUpgradeLevel)
		hp2 = CONFIG.BaseHP + (lvl * CONFIG.HPPerUpgrade)
	end

	local potentialMax = hp1 + hp2
	if potentialMax == 0 then
		potentialMax = CONFIG.BaseHP
	end

	if applyToMax or potentialMax > self.CurrentMaxHP then
		self.CurrentMaxHP = potentialMax
		if applyToMax then
			self.CurrentHP = self.CurrentMaxHP
		end
	end

	return potentialMax
end

function ForcefieldBase:_TakeDamage(amount)
	local maxHP = tonumber(self.CurrentMaxHP) or CONFIG.BaseHP
	local currentHP = tonumber(self.CurrentHP) or 0

	self.CurrentHP = math.clamp(currentHP - amount, 0, maxHP)
	self.Model:SetAttribute("CurrentHP", self.CurrentHP)
	self.LastDamageTime = tick()

	if self.CurrentHP <= 0 then
		self:_BreakShield()
	else
		self:_UpdateHealthVisuals()
	end
end

-- ==========================================================
-- 🎨 VISUAL OPTIMIZATION (Pisahkan Fisik & Warna)
-- ==========================================================
-- Hanya dipanggil SAAT STATUS BERUBAH (Hancur / Menyala) - Mencegah Lag Rendering
function ForcefieldBase:_UpdateStateVisuals()
	if self.State == "ACTIVE" then
		self.Prompt.ActionText = "Upgrade"
		self.Prompt.ObjectText = "100 Diamonds"
		self.Prompt.Enabled = true

		for _, part in ipairs(self.ShieldParts) do
			part.Transparency = 0.7
			part.CanCollide = false
			part.CanQuery = true
			part.CanTouch = true 
		end
	else
		self.DynamicText.Text = (self.State == "DISABLED") and "DISABLED" or self.DynamicText.Text
		self.DynamicText.TextColor3 = (self.State == "DISABLED") and CONFIG.TextRed or CONFIG.TextBlue

		self.Prompt.ActionText = "Reactivate"
		self.Prompt.ObjectText = "Forcefield Terminal"
		self.Prompt.Enabled = (self.State == "DISABLED")

		for _, part in ipairs(self.ShieldParts) do
			part.Transparency = 1
			part.CanCollide = false
			part.CanQuery = false 
			part.CanTouch = false 
		end
	end
end

function ForcefieldBase:_UpdateHealthVisuals()
	if self.State ~= "ACTIVE" then
		return
	end

	self.DynamicText.Text = math.floor(self.CurrentHP) .. " HP"
	self.DynamicText.TextColor3 = CONFIG.TextGreen

	local healthPercent = self.CurrentHP / self.CurrentMaxHP
	local targetColor = CONFIG.ColorLow:Lerp(CONFIG.ColorFull, healthPercent)

	for _, part in ipairs(self.ShieldParts) do
		part.Color = targetColor
	end
end

function ForcefieldBase:_BreakShield()
	self.State = "COOLDOWN"
	self.Model:SetAttribute("State", self.State)
	self.Prompt.Enabled = false
	self:_UpdateStateVisuals()

	-- Simpan Thread agar bisa dibunuh saat Rebirth
	self.CooldownThread = task.spawn(function()
		for i = CONFIG.CooldownTime, 1, -1 do
			if not self.IsActive then
				return
			end
			self.DynamicText.Text = "COOLDOWN: " .. i .. "s"
			self.DynamicText.TextColor3 = CONFIG.TextBlue 
			task.wait(1)
		end

		if not self.IsActive then
			return
		end
		self.State = "DISABLED"
		self.Model:SetAttribute("State", self.State)
		self:_UpdateStateVisuals()
	end)
end

function ForcefieldBase:_SetupPrompt()
	self.Prompt.HoldDuration = 1
	self.ColorPart.Color = Color3.fromRGB(0, 255, 0)

	local promptConn = self.Prompt.Triggered:Connect(function(player)
		local o1 = self.Tycoon:FindFirstChild("Owner1")
		local o2 = self.Tycoon:FindFirstChild("Owner2")
		if not ((o1 and o1.Value == player) or (o2 and o2.Value == player)) then
			return
		end

		self.ColorPart.Color = Color3.fromRGB(255, 0, 0)
		task.delay(0.5, function()
			if self.ColorPart then
				self.ColorPart.Color = Color3.fromRGB(0, 255, 0)
			end
		end)

		local playerData = _G.GetPlayerData(player)
		if not playerData then
			return
		end

		if self.State == "DISABLED" then
			self.State = "ACTIVE"
			self:_CalculatePotentialHP(true)
			self.Model:SetAttribute("State", self.State)
			self:_UpdateStateVisuals()
			self:_UpdateHealthVisuals()

		elseif self.State == "ACTIVE" then
			local currentLevel = playerData.Stores.ForcefieldUpgrade and playerData.Stores.ForcefieldUpgrade:Get(0) or 0
			local remotesFolder = ReplicatedStorage:FindFirstChild("Remotes")
			local purchaseRemote = remotesFolder and remotesFolder:FindFirstChild("Purchase")

			if currentLevel >= CONFIG.MaxUpgradeLevel then
				if purchaseRemote then
					purchaseRemote:FireClient(player, "MaxLevel", "Forcefield")
				end
				return
			end

			local cost = 100
			local currentDiamonds = playerData:Get("Diamonds")

			if currentDiamonds >= cost then
				playerData:AddDiamond(-cost)
				if playerData.Stores.ForcefieldUpgrade then
					playerData.Stores.ForcefieldUpgrade:Increment(1)
				end
				self:_CalculatePotentialHP(true)
				self:_UpdateHealthVisuals()
			else
				if purchaseRemote then
					purchaseRemote:FireClient(player, "Failed", "Diamond", cost - currentDiamonds)
				end
			end
		end
	end)
	table.insert(self.Connections, promptConn)
end

function ForcefieldBase:_StartRegenLoop()
	self.RegenConnection = RunService.Heartbeat:Connect(function(dt)
		local maxHP = tonumber(self.CurrentMaxHP) or CONFIG.BaseHP
		local currentHP = tonumber(self.CurrentHP) or 0

		if not self.IsActive or self.State ~= "ACTIVE" or currentHP >= maxHP or currentHP <= 0 then
			return
		end

		if tick() - self.LastDamageTime >= CONFIG.RegenDelay then
			local regenAmount = (maxHP * CONFIG.RegenPerTick) * dt
			self.CurrentHP = math.clamp(currentHP + regenAmount, 0, maxHP)

			self.Model:SetAttribute("CurrentHP", self.CurrentHP)
			self:_UpdateHealthVisuals()
		end
	end)
end

function ForcefieldBase:Cleanup()
	if not self.IsActive then
		return
	end
	self.IsActive = false

	if self.CooldownThread then
		task.cancel(self.CooldownThread)
		self.CooldownThread = nil
	end

	if self.RegenConnection then
		self.RegenConnection:Disconnect()
		self.RegenConnection = nil
	end

	for _, conn in ipairs(self.Connections) do
		if conn and typeof(conn) == "RBXScriptConnection" and conn.Connected then
			conn:Disconnect()
		end
	end
	table.clear(self.Connections)

	self.ShieldParts = nil
	self.Tycoon = nil
	self.Humanoid = nil
end

return ForcefieldBase