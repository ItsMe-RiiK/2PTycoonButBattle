local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService") 

local LaserDoor = {}
LaserDoor.__index = LaserDoor

local CONFIG = {
	DangerColor = Color3.fromRGB(255, 0, 0),   
	SafeColor   = Color3.fromRGB(0, 255, 0),   
	HoldDuration = 1,
	AnimSpeed = 0.85,
	AnimDelay = 0.85,
}

function LaserDoor.new(model)
	local self = setmetatable({}, LaserDoor)
	self.Model = model

	self.IsAlive = true
	self.IsLaserOn = true
	self.IsAnimating = false 
	self.Connections = {}
	self.Tweens = {}
	self.AnimationThread = nil
	self.Lasers = {}
	self.OriginalSizes = {}

	self.SwitchPart = model:WaitForChild("Switch", 5)

	if not self:_InitTycoon() then
		return self
	end

	self:_FindLasers()
	self:_StartTouchListener()

	if self.SwitchPart then
		self:_SetupPrompt()
	end
	self:_PlayIntroAnimation()
	
	local destroyConn
	destroyConn = self.Model.AncestryChanged:Connect(function(_, parent)
		if not parent or not self.Model:IsDescendantOf(workspace) then
			self:Cleanup()
		end
	end)
	table.insert(self.Connections, destroyConn)

	return self
end

function LaserDoor:_InitTycoon()
	local purchasedFolder = self.Model.Parent
	if not purchasedFolder or purchasedFolder.Name ~= "PurchasedObjects" then
		return false
	end

	local tycoon = purchasedFolder.Parent
	if not tycoon then
		return false
	end
	self.Tycoon = tycoon

	self.Slot = (string.sub(self.Model.Name, -2) == "P2") and 2 or 1
	self.OwnerVal = self.Tycoon:WaitForChild("Owner" .. self.Slot, 5)

	return true
end

function LaserDoor:_FindLasers()
	for _, child in ipairs(self.Model:GetChildren()) do
		if string.match(child.Name, "^Laser") and child:IsA("BasePart") then
			table.insert(self.Lasers, child)
			self.OriginalSizes[child] = child.Size
			child.Anchored = true
			child.CanCollide = false 
		end
	end

	-- Urutkan berdasarkan angka (Laser1, Laser2, dst)
	table.sort(self.Lasers, function(a, b)
		local numA = tonumber(string.match(a.Name, "%d+")) or 0
		local numB = tonumber(string.match(b.Name, "%d+")) or 0
		return numA < numB
	end)
end

function LaserDoor:_PlayIntroAnimation()
	self.IsAnimating = true 
	if self.Prompt then
		self.Prompt.Enabled = true
	end

	-- Simpan thread agar bisa dibunuh paksa saat Rebirth
	self.AnimationThread = task.spawn(function()
		for _, laser in ipairs(self.Lasers) do
			laser.Transparency = 0
			laser.Material = Enum.Material.Neon
			laser.Color = CONFIG.DangerColor
			laser.Size = Vector3.new(0, laser.Size.Y, laser.Size.Z)
			laser.CanTouch = false 
		end

		for _, laser in ipairs(self.Lasers) do
			if not self.IsAlive then
				return
			end

			local targetSize = self.OriginalSizes[laser]
			local tweenInfo = TweenInfo.new(CONFIG.AnimSpeed, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
			local tween = TweenService:Create(laser, tweenInfo, {Size = targetSize})

			table.insert(self.Tweens, tween)
			tween:Play()

			task.delay(CONFIG.AnimSpeed / 2, function()
				if self.IsAlive and laser and laser.Parent and self.IsLaserOn then
					laser.CanTouch = true
				end
			end)
			task.wait(CONFIG.AnimDelay)
		end
		self.IsAnimating = false
		self:_UpdateState()
	end)
end

function LaserDoor:_SetupPrompt()
	local prompt = self.SwitchPart:FindFirstChildOfClass("ProximityPrompt") or Instance.new("ProximityPrompt", self.SwitchPart)

	prompt.ObjectText = "Laser Door On"
	prompt.ActionText = "Disable"
	prompt.HoldDuration = CONFIG.HoldDuration
	prompt.MaxActivationDistance = 5
	prompt.RequiresLineOfSight = false
	prompt.Enabled = true
	self.Prompt = prompt

	local promptConn = prompt.Triggered:Connect(function(player)
		-- HANYA PEMILIK ASLI yang bisa mematikan/menyalakan pintunya sendiri [cite: 72, 73]
		if self.OwnerVal and self.OwnerVal.Value == player then
			self.IsLaserOn = not self.IsLaserOn
			self:_UpdateState()
		end
	end)
	table.insert(self.Connections, promptConn)
end

function LaserDoor:_UpdateState()
	if self.IsAnimating or not self.IsAlive then
		return
	end

	for _, laser in ipairs(self.Lasers) do
		laser.Material = Enum.Material.Neon
		if self.OriginalSizes[laser] then
			laser.Size = self.OriginalSizes[laser]
		end

		if self.IsLaserOn then
			laser.Color = CONFIG.DangerColor
			laser.Transparency = 0.2 
			laser.CanTouch = true 
		else
			laser.Color = CONFIG.SafeColor
			laser.Transparency = 0.8 
			laser.CanTouch = false 
		end
	end

	if self.Prompt then
		self.Prompt.ActionText = self.IsLaserOn and "Disable" or "Enable"
		self.Prompt.ObjectText = self.IsLaserOn and "Laser Door On" or "Laser Door Off"
	end
end

function LaserDoor:_StartTouchListener()
	for _, laser in ipairs(self.Lasers) do
		local touchConn = laser.Touched:Connect(function(hit)
			if not self.IsLaserOn or not self.IsAlive then
				return
			end
			self:_ProcessHit(hit)
		end)
		table.insert(self.Connections, touchConn)
	end
end

function LaserDoor:_ProcessHit(hit)
	local char = hit.Parent
	local humanoid = char:FindFirstChild("Humanoid")

	if humanoid and humanoid.Health > 0 then
		local player = Players:GetPlayerFromCharacter(char)

		if player and self.Tycoon then
			local o1 = self.Tycoon:FindFirstChild("Owner1")
			local o2 = self.Tycoon:FindFirstChild("Owner2")

			if (o1 and o1.Value == player) or (o2 and o2.Value == player) then
				return 
			end
		end

		-- Kill Musuh!
		humanoid:SetAttribute("KilledByWeapon", true)
		humanoid.Health = 0

		if player and _G.GetPlayerData then
			local victimData = _G.GetPlayerData(player)
			if victimData then
				victimData:AddDeaths(1)
			end
		end
	end
end

function LaserDoor:Cleanup()
	if not self.IsAlive then
		return
	end
	self.IsAlive = false

	-- 1. Bunuh Animasi yang sedang berjalan
	if self.AnimationThread then
		task.cancel(self.AnimationThread)
		self.AnimationThread = nil
	end

	-- 2. Hentikan semua Tweens
	for _, tween in ipairs(self.Tweens) do
		if tween then
			tween:Cancel()
		end
	end
	table.clear(self.Tweens)

	-- 3. Putuskan Event (Touched, Prompt)
	for _, conn in ipairs(self.Connections) do
		if conn and typeof(conn) == "RBXScriptConnection" and conn.Connected then
			conn:Disconnect()
		end
	end
	table.clear(self.Connections)

	self.Lasers = nil
	self.OriginalSizes = nil
	self.Tycoon = nil
end

return LaserDoor