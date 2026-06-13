local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Debris = game:GetService("Debris")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")

local Player = Players.LocalPlayer
local Mouse = Player:GetMouse()
local Camera = workspace.CurrentCamera

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local GlobalEvent = Remotes:WaitForChild("Fire")
local NotificationsEvent = Remotes:WaitForChild("Notifications")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local FastCast = require(Modules:WaitForChild("FastCastRedux"))
local PartCache = require(Modules:WaitForChild("PartCache"))
local GunsModule = require(Modules:WaitForChild("Guns"))
local DynamicCrosshair = require(Modules:WaitForChild("DynamicCrosshair"))

local ItemsFolder = ReplicatedStorage:WaitForChild("Items")
local SoundFolderMain = ReplicatedStorage:WaitForChild("Sounds")
local SoundFolder = SoundFolderMain:WaitForChild("Gun")
local OtherSounds = SoundFolderMain:WaitForChild("Other")
local ReloadSoundFolder = SoundFolderMain:FindFirstChild("Reload")

local WeaponController = {
	Tool = nil,
	Data = nil,
	Connections = {},

	IsEquipped = false,
	IsFiring = false,
	IsScoping = false,
	IsHealing = false,
	IsDualActive = false,
	ReloadDebounce = false,
	LastShot = 0,

	Caster = FastCast.new(),
	CastBehavior = FastCast.newBehavior(),
	BulletCaches = {},
	CurrentBulletCache = nil,

	PlayerGui = Player:WaitForChild("PlayerGui"),
	Crosshair = nil,
	DualBtn = nil,
	HealTween = nil,
	HealTimer = nil,
	HealSound = nil,
	ReloadSound = nil,
	DualAnimTrack = nil
}

WeaponController.MainScreenGui = WeaponController.PlayerGui:WaitForChild("ScreenGui", 5)
WeaponController.MedkitFrame = WeaponController.MainScreenGui and WeaponController.MainScreenGui:WaitForChild("Medkit", 5)
if WeaponController.MedkitFrame then
	WeaponController.MedkitFrame.Visible = false
	local bar2 = WeaponController.MedkitFrame:FindFirstChild("Bar2")
	if bar2 then
		WeaponController.MedkitBarFill = bar2:FindFirstChild("Bar")
	end
end

function WeaponController:InitCaches()
	local bulletFolder = workspace:FindFirstChild("Bullets")
	if not bulletFolder then
		bulletFolder = Instance.new("Folder")
		bulletFolder.Name = "Bullets"
		bulletFolder.Parent = workspace
	end
end

function WeaponController:GetBulletCache(gunName)
	if self.BulletCaches[gunName] then
		return self.BulletCaches[gunName]
	end

	local bulletTemplate = ItemsFolder:FindFirstChild(gunName)
	if not bulletTemplate or not bulletTemplate:IsA("BasePart") then
		bulletTemplate = ItemsFolder:FindFirstChild("Bullet") 
	end

	if not bulletTemplate then
		return nil
	end

	local templateClone = bulletTemplate:Clone()
	templateClone.CastShadow = false
	templateClone.CanCollide = false

	self.BulletCaches[gunName] = PartCache.new(templateClone, 250, workspace:FindFirstChild("Bullets"))
	templateClone:Destroy()

	return self.BulletCaches[gunName]
end

function WeaponController:Equip(tool)
	local data = GunsModule[tool.Name]
	if not data then
		return
	end

	self:CleanUp()
	self.Tool = tool
	self.Data = data
	self.IsEquipped = true

	if UIS.TouchEnabled then
		tool.ManualActivationOnly = true
	end

	local leftGunModel = tool:FindFirstChild("LeftGun") or tool:FindFirstChild("LeftHandle", true)
	if leftGunModel then
		self:SetModelTransparency(leftGunModel, 1)
	end
	if tool:FindFirstChild("SafetyWeld") then
		tool.SafetyWeld.Enabled = true
	end

	self:UpdateDualVisuals(tool:GetAttribute("IsDualMode") or data.isDual)
	self:ToggleWeaponProjectile(true)

	if not (data.weaponType == "Heal" or data.heal) then
		self.CurrentBulletCache = self:GetBulletCache(tool.Name)
		if self.CurrentBulletCache then
			self.CastBehavior.CosmeticBulletProvider = self.CurrentBulletCache
		end

		self.CastBehavior.RaycastParams = RaycastParams.new()
		self.CastBehavior.RaycastParams.FilterType = Enum.RaycastFilterType.Exclude
		self.CastBehavior.RaycastParams.FilterDescendantsInstances = {
			Player.Character, tool, workspace:FindFirstChild("Bullets"), Camera, workspace:FindFirstChild("SpawnNeutral")
		}
		self:SetupCrosshair()
	end
	self:BindInputs()
end

function WeaponController:Fire()
	if not self.IsEquipped or not self.Tool or not self.Data then
		return
	end

	if self.Data.weaponType == "Throw" or self.Data.weaponType == "Trap" or self.Data.weaponType == "Grenade" then
		return
	end

	if Player.Character:GetAttribute("Stunned") or self.Tool:GetAttribute("Reloading") then
		return
	end

	local ammoVal = 0
	local isRealDual = self.Tool:GetAttribute("IsDualMode") or self.Data.isDual
	if isRealDual and self.Tool:FindFirstChild("dual_ammo") then
		ammoVal = self.Tool.dual_ammo.Value
	elseif self.Tool:FindFirstChild("Ammo") then
		ammoVal = self.Tool.Ammo.Value
	end

	if ammoVal <= 0 and not (self.Data.weaponType == "Heal" or self.Data.heal) then
		if self.IsDualActive and self.Data.canDual and not self.Data.isDual then
			self.Tool.MouseEvent:FireServer("ToggleDual") 
		else
			self:StartReload()
		end
		return 
	end

	if not (self.Data.weaponType == "Heal" or self.Data.heal) then
		if tick() - self.LastShot < (1 / self.Data.speed) then
			return
		end
		self.LastShot = tick()
	end

	if self.Data.weaponType == "Heal" or self.Data.heal then
		self:ProcessHeal()
		return
	end

	self:ProcessFastCast()
end

function WeaponController:ProcessFastCast()
	local fireSources = {}
	local modelsToHide = {}

	if self.Tool.Name == "DualKnife" or (self.IsDualActive and not self.Data.simultaneous) then
		local side = self.Tool:GetAttribute("FireSide") or "Right"
		if side == "Right" then
			table.insert(fireSources, self.Tool:FindFirstChild("GunFirePoint", true) or self.Tool.Handle)
			self.Tool:SetAttribute("FireSide", "Left")

			local knife1 = self.Tool:FindFirstChild("Knife1", true)
			if knife1 then
				table.insert(modelsToHide, knife1)
			end
		else
			local leftH = self.Tool:FindFirstChild("LeftHandle", true)
			table.insert(fireSources, leftH and (leftH:FindFirstChild("LeftGunFirePoint", true) or leftH) or self.Tool.Handle)
			self.Tool:SetAttribute("FireSide", "Right")

			local knife2 = self.Tool:FindFirstChild("Knife2", true)
			if knife2 then
				table.insert(modelsToHide, knife2)
			end
		end
	elseif self.IsDualActive and self.Data.simultaneous then
		table.insert(fireSources, self.Tool:FindFirstChild("GunFirePoint", true) or self.Tool.Handle)

		local leftH = self.Tool:FindFirstChild("LeftHandle", true)
		if leftH then
			table.insert(fireSources, leftH:FindFirstChild("LeftGunFirePoint", true) or leftH)
		end

		local knife1 = self.Tool:FindFirstChild("Knife1", true)
		if knife1 then
			table.insert(modelsToHide, knife1)
		end

		local knife2 = self.Tool:FindFirstChild("Knife2", true)
		if knife2 then
			table.insert(modelsToHide, knife2)
		end
	else
		table.insert(fireSources, self.Tool:FindFirstChild("GunFirePoint", true) or self.Tool.Handle)

		local projNames = {"Rocket", "Knife1", "Knife2", "Arrow"}
		for _, name in ipairs(projNames) do
			local proj = self.Tool:FindFirstChild(name, true)
			if proj then
				table.insert(modelsToHide, proj)
			end
		end
	end

	local soundTemp = SoundFolder:FindFirstChild(self.Tool.Name)
	if soundTemp then
		self:PlaySoundLocal(soundTemp)
	end

	local targetPosition = Vector3.zero
	local rayParams = self.CastBehavior.RaycastParams

	if UIS.MouseBehavior == Enum.MouseBehavior.LockCenter or UIS.TouchEnabled then
		local viewportCenter = Camera.ViewportSize / 2
		local unitRay = Camera:ViewportPointToRay(viewportCenter.X, viewportCenter.Y)
		local rayResult = workspace:Raycast(unitRay.Origin, unitRay.Direction * 5000, rayParams)
		targetPosition = rayResult and rayResult.Position or (unitRay.Origin + unitRay.Direction * 5000)
	else
		local mouseRay = Mouse.UnitRay
		local rayResult = workspace:Raycast(mouseRay.Origin, mouseRay.Direction * 5000, rayParams)
		targetPosition = rayResult and rayResult.Position or (mouseRay.Origin + mouseRay.Direction * 5000)
	end

	local serverOrigin = Player.Character.HumanoidRootPart.Position + Vector3.new(0, 1.4, 0)
	local serverDir = (targetPosition - serverOrigin).Unit 
	local seed = os.clock()
	local rng = Random.new(seed) 

	self.CastBehavior.Acceleration = self.Data.acceleration or Vector3.zero
	self.CastBehavior.MaxDistance = self.Data.distance or 1000

	for i, firePoint in ipairs(fireSources) do
		local origin = firePoint:IsA("Attachment") and firePoint.WorldPosition or firePoint.Position
		local visualDir = (targetPosition - origin).Unit

		self.Tool.MouseEvent:FireServer("Fire", origin, serverDir, seed + (i - 1)) 

		for j = 1, (self.Data.bullets_per_shoot or 1) do
			if self.Crosshair and (self.Data.weaponType ~= "Sniper" or not self.IsScoping) then
				self.Crosshair:Raycast()
			end

			local spreadAmt = self.Data.spread or 0
			if self.IsScoping then
				spreadAmt = (self.Data.weaponType == "Sniper") and 0 or (spreadAmt / 2)
			end

			local spreadOffset = spreadAmt > 0 and Vector3.new(
				rng:NextNumber(-spreadAmt, spreadAmt)/1000, 
				rng:NextNumber(-spreadAmt, spreadAmt)/1000, 
				rng:NextNumber(-spreadAmt, spreadAmt)/1000
			) or Vector3.zero

			local finalDirection = (visualDir + spreadOffset).Unit
			local activeCast = self.Caster:Fire(origin, finalDirection, self.Data.bullet_speed, self.CastBehavior)

			if activeCast then
				activeCast.UserData.BulletCache = self.CurrentBulletCache 
				activeCast.UserData.GunTool = self.Tool
				activeCast.UserData.GunData = self.Data

				local bullet = activeCast.RayInfo.CosmeticBulletObject
				if bullet then
					bullet.LocalTransparencyModifier = 0
					if Player.TeamColor and self.Data.weaponType ~= "Snowball" then
						bullet.Color = Player.TeamColor.Color
						bullet.Material = Enum.Material.Neon
					end
				end
			end

			if self.Crosshair and not (self.IsScoping and self.Data.weaponType == "Sniper") then
				self.Crosshair:Shove()
			end
		end
	end

	for _, model in ipairs(modelsToHide) do
		self:SetModelTransparency(model, 1)
	end

	local ammoObj = self.Tool:FindFirstChild("Ammo")
	local dualAmmoObj = self.Tool:FindFirstChild("dual_ammo")
	local isDual = self.Tool:GetAttribute("IsDualMode")
	local currentAmmo = (isDual and dualAmmoObj) and dualAmmoObj.Value or (ammoObj and ammoObj.Value or 1)
	local shotsFired = (isDual and self.Data.simultaneous) and 2 or 1

	if currentAmmo - shotsFired <= 0 then
		self:ToggleWeaponProjectile(false)
	end

	task.delay((1 / self.Data.speed) * 0.8, function()
		if self.IsEquipped and self.Tool then
			local ammo = self.Tool:FindFirstChild("Ammo")
			local dualAmmo = self.Tool:FindFirstChild("dual_ammo")
			local cAmmo = (self.Tool:GetAttribute("IsDualMode") and dualAmmo) and dualAmmo.Value or (ammo and ammo.Value or 1)

			if cAmmo > 0 then
				for _, model in ipairs(modelsToHide) do
					self:SetModelTransparency(model, 0)
				end
			end
		end
	end)
end

-- UTILITIES
function WeaponController:ToggleWeaponProjectile(isVisible)
	if not self.Tool then
		return
	end
	
	local projNames = {"Rocket", "Knife1", "Knife2", "Arrow"}
	for _, name in ipairs(projNames) do
		local model = self.Tool:FindFirstChild(name, true)
		if model then
			self:SetModelTransparency(model, isVisible and 0 or 1)
		end
	end
end

-- FASTCAST EVENTS (VISUAL BULLETS)
WeaponController.Caster.CastTerminating:Connect(function(cast)
	local correctCache = cast.UserData.BulletCache 
	if cast.RayInfo.CosmeticBulletObject and correctCache then
		correctCache:ReturnPart(cast.RayInfo.CosmeticBulletObject)
	end
end)

WeaponController.Caster.LengthChanged:Connect(function(cast, lastPos, rayDir, dist, _, bullet)
	if bullet then
		bullet.CFrame = CFrame.lookAt(lastPos + (rayDir * dist), lastPos + (rayDir * (dist + 1)))
	end
end)

WeaponController.Caster.RayHit:Connect(function(cast, result)
	local hitPart = result.Instance
	local castTool = cast.UserData.GunTool
	local castData = cast.UserData.GunData

	if not hitPart or hitPart:IsDescendantOf(Player.Character) or (castTool and hitPart:IsDescendantOf(castTool)) then
		return
	end

	if castTool and castData and castData.explosive then
		local mouseEvent = castTool:FindFirstChild("MouseEvent")
		if mouseEvent then
			mouseEvent:FireServer("Hit", result.Position, true, hitPart)
		end
	end
end)

function WeaponController:PlaySoundLocal(soundTemplate)
	if not soundTemplate then
		return
	end
	local sound = soundTemplate:Clone()
	sound.Parent = SoundService
	sound:Play()

	local duration = sound.TimeLength
	if duration <= 0 then
		duration = 2
	end
	Debris:AddItem(sound, duration + 0.1)
end

function WeaponController:PlaySound3D(soundName, position, shooterPlayer)
	local soundTemp = SoundFolder:FindFirstChild(soundName)
	if not soundTemp then
		return
	end

	local sound = soundTemp:Clone()
	local attachedPart = nil
	if shooterPlayer and shooterPlayer.Character then
		attachedPart = shooterPlayer.Character:FindFirstChild("HumanoidRootPart") or shooterPlayer.Character:FindFirstChild("Head")
	end

	if attachedPart then
		sound.Parent = attachedPart
	else
		local att = Instance.new("Attachment")
		att.WorldPosition = position
		att.Parent = workspace.Terrain
		sound.Parent = att
		Debris:AddItem(att, 3)
	end

	sound.RollOffMaxDistance = 1000
	sound.RollOffMinDistance = 15
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.Volume = 2
	sound:Play()

	local duration = sound.TimeLength
	if duration <= 0 then
		duration = 2
	end
	Debris:AddItem(sound, duration + 0.1)
end

function WeaponController:SetModelTransparency(model, transparency)
	if not model then
		return
	end

	if model:IsA("BasePart") or model:IsA("Texture") or model:IsA("Decal") or model:IsA("MeshPart") then
		model.Transparency = transparency
	end
	for _, v in pairs(model:GetDescendants()) do
		if v:IsA("BasePart") or v:IsA("Texture") or v:IsA("Decal") or v:IsA("MeshPart") then
			v.Transparency = transparency
		end
	end
end

function WeaponController:SetupCrosshair()
	local currentCrosshairGui = self.PlayerGui:FindFirstChild("Crosshair")
	if not currentCrosshairGui then
		currentCrosshairGui = Instance.new("ScreenGui")
		currentCrosshairGui.Name = "Crosshair"
		currentCrosshairGui.ResetOnSpawn = false
		currentCrosshairGui.Parent = self.PlayerGui
	end

	currentCrosshairGui.Enabled = true
	UIS.MouseIconEnabled = false 
	local minSize = self.Data.crosshair_default or 10
	local maxSize = self.Data.crosshair_set or (minSize + 20)
	local spreadRange = math.max(maxSize - minSize, 0)

	self.Crosshair = DynamicCrosshair.New(currentCrosshairGui, minSize, maxSize, spreadRange/0.1, spreadRange, true)
	self.Crosshair:Enable()
	self.Crosshair:Set(minSize)
end

function WeaponController:ToggleScope(active)
	if not self.Data or self.Data.weaponType == "Heal" then
		return
	end

	self.IsScoping = active
	local currentScopeGui = self.PlayerGui:FindFirstChild("Scope")

	if active then
		Player.CameraMinZoomDistance = 0.5
		Player.CameraMaxZoomDistance = 0.5
		if self.Data.weaponType == "Sniper" then
			if currentScopeGui then
				currentScopeGui.Enabled = true 
				for _, uiElement in pairs(currentScopeGui:GetChildren()) do
					if uiElement:IsA("GuiObject") then
						uiElement.Visible = true
					end
				end
			end
			if self.Crosshair then
				self.Crosshair:Disable()
			end
			UIS.MouseIconEnabled = false
			TweenService:Create(Camera, TweenInfo.new(0.2), {FieldOfView = self.Data.scope_fov or 15}):Play()
			UIS.MouseDeltaSensitivity = 0.2
		else
			if self.Crosshair then
				self.Crosshair:Set((self.Data.crosshair_default or 10) / 2)
			end
			TweenService:Create(Camera, TweenInfo.new(0.25),{FieldOfView = self.Data.scope_fov or 50}):Play()
		end

		for _, part in pairs(self.Tool:GetDescendants()) do
			if part:IsA("BasePart") and part.Transparency < 1 then
				part.LocalTransparencyModifier = 1
			end
		end
	else
		Player.CameraMinZoomDistance = 0.5
		Player.CameraMaxZoomDistance = 128
		if currentScopeGui then
			currentScopeGui.Enabled = false
		end
		UIS.MouseDeltaSensitivity = 1
		UIS.MouseIconEnabled = true 
		if self.Crosshair then
			self.Crosshair:Enable()
			self.Crosshair:Set(self.Data.crosshair_default or 10)
		end
		TweenService:Create(Camera, TweenInfo.new(0.25), {FieldOfView = 70}):Play()
		if self.Tool then
			for _, part in pairs(self.Tool:GetDescendants()) do
				if part:IsA("BasePart") then
					part.LocalTransparencyModifier = 0
				end
			end
		end
	end
end

function WeaponController:SetupMobileButton(show)
	if not UIS.TouchEnabled then
		return
	end
	if show then
		if not self.DualBtn then
			local screen = self.PlayerGui:FindFirstChild("TouchGui") or Instance.new("ScreenGui", self.PlayerGui)
			screen.Name = "TouchGui"
			screen.ResetOnSpawn = false
			self.DualBtn = Instance.new("TextButton")
			self.DualBtn.Name = "DualModeBtn"
			self.DualBtn.Parent = screen
			self.DualBtn.Size = UDim2.new(0, 40, 0, 40)
			self.DualBtn.Position = UDim2.new(1, -60, 0.5, -40) 
			self.DualBtn.BackgroundColor3 = Color3.fromRGB(255, 50, 50)
			self.DualBtn.Text = "DUAL"
			self.DualBtn.TextScaled = true
			self.DualBtn.TextColor3 = Color3.new(1,1,1)
			self.DualBtn.Font = Enum.Font.FredokaOne

			local uiCorner = Instance.new("UICorner", self.DualBtn)
			uiCorner.CornerRadius = UDim.new(1,0)

			self.DualBtn.MouseButton1Click:Connect(function()
				if self.Tool then
					self.Tool.MouseEvent:FireServer("ToggleDual")
				end
			end)
		end
		self.DualBtn.Visible = true
	else
		if self.DualBtn then
			self.DualBtn.Visible = false
		end
	end
end

function WeaponController:UpdateDualVisuals(active)
	if not self.Tool then
		return
	end
	self.IsDualActive = active

	local leftGunModel = self.Tool:FindFirstChild("LeftGun") or self.Tool:FindFirstChild("LeftHandle", true)
	if leftGunModel then
		self:SetModelTransparency(leftGunModel, active and 0 or 1)
	end

	if self.Data.canDual and not self.Data.isDual and not self.Tool:GetAttribute("DualDepleted") then
		self:SetupMobileButton(true)
		if self.DualBtn then
			if active then
				self.DualBtn.Text = "SINGLE"
				self.DualBtn.BackgroundColor3 = Color3.fromRGB(100, 100, 100)
			else
				self.DualBtn.Text = "DUAL"
				self.DualBtn.BackgroundColor3 = Color3.fromRGB(255, 50, 50)
			end
		end
	else
		self:SetupMobileButton(false) 
	end

	if active then
		local animObject = self.Tool:FindFirstChild("DualAnim", true) 
		if not animObject and self.Data.dualAnim then
			animObject = Instance.new("Animation")
			animObject.AnimationId = self.Data.dualAnim
		end
		if animObject then
			if self.DualAnimTrack then
				self.DualAnimTrack:Stop()
			end

			local hum = Player.Character:FindFirstChild("Humanoid")
			local animator = hum and hum:FindFirstChild("Animator")
			if animator then
				self.DualAnimTrack = animator:LoadAnimation(animObject)
			elseif hum then
				self.DualAnimTrack = hum:LoadAnimation(animObject)
			end

			if self.DualAnimTrack then
				self.DualAnimTrack.Priority = Enum.AnimationPriority.Action
				self.DualAnimTrack:Play()
			end
		end
	else
		if self.DualAnimTrack then
			self.DualAnimTrack:Stop()
			self.DualAnimTrack = nil
		end
	end
end

-- SUPPORT MECHANICS (Reload & Heal)
function WeaponController:StartReload()
	if not self.Tool or self.ReloadDebounce then
		return
	end

	if self.IsDualActive and self.Data.canDual and not self.Data.isDual then
		return
	end

	if self.Tool:GetAttribute("Reloading") or self.Data.weaponType == "Trap" or self.Data.weaponType == "Throw" then
		return
	end

	local isDual = self.Tool:GetAttribute("IsDualMode")
	local maxAmmo = isDual and (self.Tool:GetAttribute("MaxDualAmmo") or self.Data.dual_ammo) or (self.Tool:GetAttribute("MaxAmmo") or self.Data.ammo)
	local targetAmmoObj = isDual and self.Tool:FindFirstChild("dual_ammo") or self.Tool:FindFirstChild("Ammo")

	if targetAmmoObj and targetAmmoObj.Value >= maxAmmo then
		return
	end

	local tAmmoObj = self.Tool:FindFirstChild("totalAmmo")
	if tAmmoObj and tAmmoObj.Value <= 0 then
		return
	end

	if self.IsHealing then
		return
	end

	self.ReloadDebounce = true
	if self.IsScoping then
		self:ToggleScope(false)
	end

	if not (self.Data.weaponType == "Heal" or self.Data.heal) then
		local customReload = ReloadSoundFolder and ReloadSoundFolder:FindFirstChild(self.Tool.Name)
		local soundTemplate = customReload or OtherSounds:WaitForChild("Reload")
		if soundTemplate then
			if self.ReloadSound then
				self.ReloadSound:Stop()
				self.ReloadSound:Destroy()
			end
			self.ReloadSound = soundTemplate:Clone()
			self.ReloadSound.Parent = SoundService
			self.ReloadSound:Play()
			task.delay(self.ReloadSound.TimeLength, function()
				if self.ReloadSound then
					self.ReloadSound:Destroy()
					self.ReloadSound = nil
				end
			end)
		end
	end

	self.Tool.Reload:FireServer()
	task.delay(1, function()
		self.ReloadDebounce = false
	end)
end

function WeaponController:ProcessHeal()
	if self.IsHealing then
		return
	end

	local currentAmmo = self.Tool:FindFirstChild("Ammo")
	if not currentAmmo or currentAmmo.Value <= 0 then
		return
	end

	self.IsHealing = true
	local myHum = Player.Character and Player.Character:FindFirstChild("Humanoid")
	local animObj = self.Tool:FindFirstChild("HealAnim")
	if animObj and myHum and not self.DualAnimTrack then
		self.DualAnimTrack = myHum:LoadAnimation(animObj)
	end
	if self.DualAnimTrack then
		self.DualAnimTrack:Play()
	end

	local soundTemplate = SoundFolder:FindFirstChild("Medkit") 
	if soundTemplate then
		self.HealSound = soundTemplate:Clone()
		self.HealSound.Parent = SoundService
		self.HealSound.Looped = true
		self.HealSound:Play()
	end

	self.Tool.MouseEvent:FireServer("StartHeal")

	if self.MedkitFrame and self.MedkitBarFill then
		self.MedkitFrame.Visible = true
		self.MedkitBarFill.Size = UDim2.new(0, 0, 1, 0)
		self.HealTween = TweenService:Create(
			self.MedkitBarFill, TweenInfo.new(self.Data.speed or 3, Enum.EasingStyle.Linear), {Size = UDim2.new(1, 0, 1, 0)}
		)
		self.HealTween:Play()
	end

	self.HealTimer = task.delay(self.Data.speed or 3, function()
		self.HealTimer = nil 
		if self.IsHealing and self.IsEquipped and self.Tool.Parent == Player.Character then
			self.Tool.MouseEvent:FireServer("CompleteHeal")
			self:CancelHeal()
			if currentAmmo.Value - 1 <= 0 then
				self:StartReload()
			end
		else
			self:CancelHeal()
			self.Tool.MouseEvent:FireServer("CancelHeal")
		end
	end)
end

function WeaponController:CancelHeal()
	if self.IsHealing and self.Tool then
		self.Tool.MouseEvent:FireServer("CancelHeal")
	end

	self.IsHealing = false
	if self.HealTimer then
		task.cancel(self.HealTimer)
		self.HealTimer = nil
	end

	if self.DualAnimTrack then
		self.DualAnimTrack:Stop()
		self.DualAnimTrack = nil
	end

	if self.HealTween then
		self.HealTween:Cancel()
	end

	if self.MedkitBarFill then
		self.MedkitBarFill.Size = UDim2.new(0,0,1,0)
	end

	if self.MedkitFrame then
		self.MedkitFrame.Visible = false
	end

	if self.HealSound then
		self.HealSound:Stop()
		self.HealSound:Destroy()
		self.HealSound = nil
	end
end

-- ==========================================
-- INPUTS BINDING
-- ==========================================
function WeaponController:BindInputs()
	table.insert(self.Connections, Mouse.Button1Down:Connect(function()
		if UIS.TouchEnabled then
			return
		end
		if self.Data.weaponType == "Grenade" or self.Data.weaponType == "Trap" or self.Data.weaponType == "Throw" then
			return
		end

		self.IsFiring = true 
		if self.Data.auto then
			task.spawn(function()
				while self.IsFiring and self.IsEquipped and self.Tool do
					if self.Tool:GetAttribute("Reloading") then
						self.IsFiring = false
						break
					end
					self:Fire()
					task.wait(1 / self.Data.speed)
				end
			end)
		else
			self:Fire()
		end
	end))

	table.insert(self.Connections, Mouse.Button1Up:Connect(function()
		if UIS.TouchEnabled then
			return
		end
		self.IsFiring = false 
	end))

	table.insert(self.Connections, UIS.InputBegan:Connect(function(input, gpe)
		if gpe then
			return
		end

		if input.KeyCode == Enum.KeyCode.R then
			self:StartReload()
		elseif input.KeyCode == Enum.KeyCode.Q then
			if self.Data.scope then
				self:ToggleScope(not self.IsScoping)
			end
		elseif input.KeyCode == Enum.KeyCode.B then
			if self.Data.canDual and not self.Data.isDual and not self.Tool:GetAttribute("DualDepleted") then
				self.Tool.MouseEvent:FireServer("ToggleDual")
			end
		end
	end))

	table.insert(self.Connections, self.Tool:GetAttributeChangedSignal("IsDualMode"):Connect(function()
		self:UpdateDualVisuals(self.Tool:GetAttribute("IsDualMode"))
	end))

	table.insert(self.Connections, self.Tool:GetAttributeChangedSignal("MobileReload"):Connect(function()
		if self.Tool:GetAttribute("MobileReload") then
			self:StartReload()
			task.wait(0.1)
			self.Tool:SetAttribute("MobileReload", false)
		end
	end))

	table.insert(self.Connections, self.Tool:GetAttributeChangedSignal("MobileAim"):Connect(function()
		self:ToggleScope(self.Tool:GetAttribute("MobileAim"))
	end))

	table.insert(self.Connections, self.Tool:GetAttributeChangedSignal("MobileFiring"):Connect(function()
		local isPressed = self.Tool:GetAttribute("MobileFiring")
		if self.Data.weaponType == "Throw" or self.Data.weaponType == "Trap" or self.Data.weaponType == "Grenade" then
			if isPressed then
				self.Tool:Activate()
			else
				self.Tool:Deactivate()
			end
			return
		end

		if isPressed then
			self.IsFiring = true
			if self.Data.auto then
				task.spawn(function()
					while self.IsFiring and self.Tool:GetAttribute("MobileFiring") and self.Tool do
						if self.Tool:GetAttribute("Reloading") then
							self.IsFiring = false
							break
						end
						self:Fire()
						task.wait(1 / self.Data.speed)
					end
				end)
			else
				self:Fire()
			end
		else
			self.IsFiring = false 
		end
	end))

	local function checkWeaponBroke()
		local tAmmo = self.Tool:FindFirstChild("totalAmmo")
		if tAmmo and tAmmo.Value <= 0 then
			local sAmmo = self.Tool:FindFirstChild("Ammo")
			local dAmmo = self.Tool:FindFirstChild("dual_ammo")
			local sEmpty = not sAmmo or sAmmo.Value <= 0
			local dEmpty = not dAmmo or dAmmo.Value <= 0

			if sEmpty and dEmpty then
				NotificationsEvent:Fire("WeaponBroke", self.Tool.Name)
				if self.Tool:FindFirstChild("MouseEvent") then
					self.Tool.MouseEvent:FireServer("DestroyWeapon")
				end
			end
		end
	end

	if self.Tool:FindFirstChild("Ammo") then
		table.insert(self.Connections, self.Tool.Ammo.Changed:Connect(function(v)
			if not self.Tool:GetAttribute("IsDualMode") then
				if v <= 0 and self.IsEquipped then
					local tAmmo = self.Tool:FindFirstChild("totalAmmo")
					if tAmmo and tAmmo.Value <= 0 then
						checkWeaponBroke()
					else
						self:StartReload()
					end
					self:ToggleWeaponProjectile(false) 
				elseif v > 0 then
					if self.ReloadSound then
						self.ReloadSound:Stop()
					end
					self:ToggleWeaponProjectile(true)
				end
			end
		end))
	end

	local dualAmmo = self.Tool:FindFirstChild("dual_ammo")
	if dualAmmo then
		table.insert(self.Connections, dualAmmo.Changed:Connect(function(v)
			if self.IsEquipped and self.Tool:GetAttribute("IsDualMode") then
				if v <= 0 then
					local tAmmo = self.Tool:FindFirstChild("totalAmmo")
					if tAmmo and tAmmo.Value <= 0 then
						checkWeaponBroke()
					end
					self.Tool.MouseEvent:FireServer("ToggleDual")
					self:ToggleWeaponProjectile(false) 
				elseif v > 0 then
					self:ToggleWeaponProjectile(true)
				end
			end
		end))
	end
end

-- REMOTE EVENTS
GlobalEvent.OnClientEvent:Connect(function(action, arg1, arg2, arg3, arg4)
	if action == "HitMarker" then
		WeaponController:PlaySoundLocal(arg1 and OtherSounds:WaitForChild("Kill") or OtherSounds:WaitForChild("Hitmarker"))
		if WeaponController.Crosshair then
			WeaponController.Crosshair:Hitmarker(arg1)
		end

	elseif action == "ReplicateBullet" then
		local shooterPlayer, origin, direction, gunName = arg1, arg2, arg3, arg4
		if shooterPlayer == Player or gunName == "AirCannon" then
			return
		end

		local enemyGunData = GunsModule[gunName]
		if not enemyGunData then
			return
		end

		WeaponController:PlaySound3D(gunName, origin, shooterPlayer)
		local enemyCache = WeaponController:GetBulletCache(gunName)
		if not enemyCache then
			return
		end

		local repBehavior = FastCast.newBehavior()
		repBehavior.CosmeticBulletProvider = enemyCache
		repBehavior.Acceleration = enemyGunData.acceleration or Vector3.zero
		repBehavior.MaxDistance = enemyGunData.distance or 1000
		repBehavior.RaycastParams = RaycastParams.new()
		repBehavior.RaycastParams.FilterType = Enum.RaycastFilterType.Exclude
		repBehavior.RaycastParams.FilterDescendantsInstances = {
			Player.Character,
			workspace:FindFirstChild("Bullets"),
			workspace:FindFirstChild("SpawnNeutral"),
		}

		local repCast = WeaponController.Caster:Fire(origin, direction, enemyGunData.bullet_speed or 1000, repBehavior)
		if repCast then
			repCast.UserData.BulletCache = enemyCache

			local bullet = repCast.RayInfo.CosmeticBulletObject
			if bullet then
				bullet.LocalTransparencyModifier = 0
				if shooterPlayer and shooterPlayer.TeamColor and enemyGunData.weaponType ~= "Snowball" then
					bullet.Color = shooterPlayer.TeamColor.Color
					bullet.Material = Enum.Material.Neon
				end
			end
		end

	elseif action == "ReplicateReload" then
		local reloaderPlayer, gunName = arg1, arg2
		if reloaderPlayer == Player then
			return
		end
		local rootPart = reloaderPlayer.Character and reloaderPlayer.Character:FindFirstChild("HumanoidRootPart")
		if not rootPart then
			return
		end

		local customReload = ReloadSoundFolder and ReloadSoundFolder:FindFirstChild(gunName)
		local soundTemp = customReload or OtherSounds:WaitForChild("Reload")

		if soundTemp then
			local sound = soundTemp:Clone()
			sound.Parent = rootPart
			sound.RollOffMaxDistance = 150
			sound.RollOffMinDistance = 15
			sound.RollOffMode = Enum.RollOffMode.InverseTapered
			sound:Play()

			local duration = sound.TimeLength
			if duration <= 0 then
				duration = 2
			end
			Debris:AddItem(sound, duration + 0.1)
		end
	end
end)

-- CLEANUP
function WeaponController:CleanUp()
	for _, conn in pairs(self.Connections) do
		conn:Disconnect()
	end

	self.Connections = {}
	self.IsEquipped = false
	self.IsFiring = false

	self:CancelHeal()
	self:ToggleScope(false)
	self:SetupMobileButton(false)

	if self.ReloadSound then
		self.ReloadSound:Stop()
		self.ReloadSound:Destroy()
		self.ReloadSound = nil
	end

	if self.DualAnimTrack then
		self.DualAnimTrack:Stop()
		self.DualAnimTrack = nil
	end

	self.Tool = nil
	self.Data = nil
	self.CurrentBulletCache = nil

	if self.Crosshair then
		pcall(function()
			self.Crosshair:Destroy()
		end)
		self.Crosshair = nil
	end

	local currentCrosshairGui = self.PlayerGui:FindFirstChild("Crosshair")
	if currentCrosshairGui then
		currentCrosshairGui.Enabled = false
	end
	UIS.MouseIconEnabled = true
end

function WeaponController:SetupCharacter(char)
	char.ChildAdded:Connect(function(child)
		if child:IsA("Tool") then
			self:Equip(child)
		end
	end)
	char.ChildRemoved:Connect(function(child)
		if child == self.Tool then
			self:CleanUp()
		end
	end)

	local humanoid = char:WaitForChild("Humanoid", 5)
	if humanoid then
		humanoid.Died:Connect(function()
			self:CleanUp()
		end)
	end
end

WeaponController:InitCaches()

if Player.Character then
	WeaponController:SetupCharacter(Player.Character)
	local currentTool = Player.Character:FindFirstChildOfClass("Tool")
	if currentTool then
		WeaponController:Equip(currentTool)
	end
end

Player.CharacterAdded:Connect(function(char)
	WeaponController:CleanUp()
	WeaponController:SetupCharacter(char)
end)

UIS.InputEnded:Connect(function(input, gpe)
	if gpe then
		return
	end

	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		if WeaponController.IsHealing then
			WeaponController:CancelHeal()
		end
	end
end)