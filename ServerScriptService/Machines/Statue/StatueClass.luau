local TweenService = game:GetService("TweenService")

local Statue = {}
Statue.__index = Statue

function Statue.new(model)
	local self = setmetatable({}, Statue)
	self.Model = model

	self.IsActive = true
	self.Connections = {}
	self.Tweens = {}
	self.AnimationProxy = nil

	local purchasedFolder = self.Model.Parent
	if not purchasedFolder or purchasedFolder.Name ~= "PurchasedObjects" then
		return self
	end

	local tycoon = purchasedFolder.Parent
	if not tycoon then
		return self
	end
	self.Tycoon = tycoon

	self.Slot = (string.sub(self.Model.Name, -2) == "P2") and 2 or 1
	self.OwnerVal = self.Tycoon:WaitForChild("Owner" .. self.Slot, 5)

	local destroyConn
	destroyConn = self.Model.AncestryChanged:Connect(function(_, parent)
		if not parent or not self.Model:IsDescendantOf(workspace) then
			self:Cleanup()
		end
	end)
	table.insert(self.Connections, destroyConn)

	task.spawn(function()
		self:_Init()
	end)

	return self
end

function Statue:_Init()
	if not self.IsActive then
		return
	end

	local player = self.OwnerVal and self.OwnerVal.Value
	if not player then
		return
	end

	local charReady = false
	local attempts = 0

	while self.IsActive and player.Parent and attempts < 20 do
		if player.Character and player:HasAppearanceLoaded() then
			charReady = true
			break
		end
		attempts += 1
		task.wait(0.5)
	end

	if not self.IsActive then
		return
	end

	if charReady then
		task.wait(0.5) 
		if self.IsActive then
			self:_ApplyAppearance(player)
		end
	else
		warn("⚠️ Statue: Gagal memuat penampilan karakter untuk " .. player.Name .. ". Menggunakan Dummy default.")
	end

	if self.IsActive then
		self:_PlaySpawnAnimation()
	end
end

function Statue:_ApplyAppearance(player)
	local character = player.Character
	if not character or not character.Parent then
		return false
	end

	local dummy = self.Model:FindFirstChild("Rig")
	if not dummy then
		return false
	end

	-- Duplikasi Karakter Pemain
	local originalArchivable = character.Archivable
	character.Archivable = true
	local clone = character:Clone()
	character.Archivable = originalArchivable

	if clone then
		clone.Name = "Rig"

		local targetScale = dummy:GetScale()
		clone:ScaleTo(targetScale)

		local dummyCFrame, dummySize = dummy:GetBoundingBox()
		local dummyBottomY = dummyCFrame.Position.Y - (dummySize.Y / 2)

		clone:PivotTo(dummy:GetPivot())

		local cloneCFrame, cloneSize = clone:GetBoundingBox()
		local cloneBottomY = cloneCFrame.Position.Y - (cloneSize.Y / 2)

		local yOffset = dummyBottomY - cloneBottomY
		clone:PivotTo(clone:GetPivot() + Vector3.new(0, yOffset, 0))

		for _, child in ipairs(clone:GetDescendants()) do
			if child:IsA("ForceField") or child:IsA("Script") or child:IsA("LocalScript") then
				child:Destroy()
			elseif child:IsA("BasePart") then
				child.Anchored = true
				child.CanCollide = true
				child.CollisionGroup = "Default"
			elseif child:IsA("Humanoid") then
				child.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
				child.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
				child.MaxHealth = math.huge
				child.Health = math.huge
				child.Name = "StatueHumanoid"
			end
		end

		clone.Parent = self.Model
		dummy:Destroy()
		return true
	end

	return false
end

function Statue:_PlaySpawnAnimation()
	if not self.Model.PrimaryPart then
		local base = self.Model:FindFirstChild("Base")
		if base then
			self.Model.PrimaryPart = base
		else
			warn("❌ Model patung harus memiliki PrimaryPart (Set ke bagian Base/Alasnya)")
			return
		end
	end

	local startScale = 0.01
	self.Model:ScaleTo(startScale)

	self.AnimationProxy = Instance.new("NumberValue")
	self.AnimationProxy.Value = startScale

	local proxyConn = self.AnimationProxy.Changed:Connect(function(value)
		if self.IsActive and self.Model and self.Model.Parent then
			self.Model:ScaleTo(value)
		end
	end)
	table.insert(self.Connections, proxyConn)

	local tweenInfo = TweenInfo.new(1.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	local tween = TweenService:Create(self.AnimationProxy, tweenInfo, {Value = 1})
	table.insert(self.Tweens, tween)

	local completeConn
	completeConn = tween.Completed:Connect(function()
		if proxyConn then
			proxyConn:Disconnect()
		end
		if completeConn then
			completeConn:Disconnect()
		end
		if self.AnimationProxy then
			self.AnimationProxy:Destroy()
		end
	end)

	tween:Play()
end

function Statue:Cleanup()
	if not self.IsActive then
		return
	end
	self.IsActive = false

	for _, tween in ipairs(self.Tweens) do
		if tween then
			tween:Cancel()
		end
	end
	table.clear(self.Tweens)

	if self.AnimationProxy then
		self.AnimationProxy:Destroy()
		self.AnimationProxy = nil
	end

	for _, conn in ipairs(self.Connections) do
		if conn and typeof(conn) == "RBXScriptConnection" and conn.Connected then
			conn:Disconnect()
		end
	end
	table.clear(self.Connections)

	self.Tycoon = nil
end

return Statue