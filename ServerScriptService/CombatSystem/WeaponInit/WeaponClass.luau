local WeaponClass = {}
WeaponClass.__index = WeaponClass

local Players = game:GetService("Players")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local ServerScriptService = game:GetService("ServerScriptService")

local Folder = ServerScriptService:WaitForChild("CombatSystem")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GunsModule = require(Modules:WaitForChild("Guns"))
local CombatUtils = require(Folder:WaitForChild("CombatUtils"))

local GlobalEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Fire") 
local ItemsFolder = ReplicatedStorage:WaitForChild("Items")
local OtherSounds = ReplicatedStorage:WaitForChild("Sounds"):WaitForChild("Other")
local ExplosionTemplate = OtherSounds:FindFirstChild("Explosion")

function WeaponClass.new(tool, player)
	local self = setmetatable({}, WeaponClass)

	self.Tool = tool
	self.Player = player
	self.Data = GunsModule[tool.Name]

	self.LastFireTime = 0
	self.ValidatedShots = {}
	self.HealStartTime = nil
	self.Connections = {}

	if not self.Data then
		return nil
	end

	self:InitAmmo()
	self:SetupEvents()

	return self
end

function WeaponClass:InitAmmo()
	local baseAmmo = self.Data.ammo
	if not baseAmmo then
		return
	end

	local function updateAmmoCapacity()
		local ammoLevel = 0
		local upgradesFolder = self.Player:FindFirstChild("Upgrades")

		if upgradesFolder and upgradesFolder:FindFirstChild("Ammo") then
			ammoLevel = upgradesFolder.Ammo.Value
		elseif _G.GetPlayerData then
			local pData = _G.GetPlayerData(self.Player)
			if pData and pData.Upgrades and pData.Upgrades.Ammo then
				ammoLevel = pData.Upgrades.Ammo
			end
		end

		local maxAmmo = baseAmmo

		if baseAmmo > 1 and ammoLevel > 0 then
			local bonus = math.ceil(baseAmmo * (0.05 * ammoLevel))
			maxAmmo = baseAmmo + bonus
		end

		self.Tool:SetAttribute("MaxAmmo", maxAmmo)

		if self.Tool:FindFirstChild("Ammo") then
			local current = self.Tool.Ammo.Value
			if current == 0 or current == baseAmmo or current > maxAmmo then
				self.Tool.Ammo.Value = maxAmmo 
			end
		end

		if self.Data.dual_ammo then
			local d = self.Tool:FindFirstChild("dual_ammo") or Instance.new("IntValue", self.Tool)
			d.Name = "dual_ammo"

			local maxDual = self.Data.dual_ammo

			if type(maxDual) == "number" then
				if maxDual > 1 and ammoLevel > 0 then
					local dualBonus = math.ceil(maxDual * (0.05 * ammoLevel))
					maxDual = maxDual + dualBonus
				end
			else
				maxDual = maxAmmo * 2
			end

			self.Tool:SetAttribute("MaxDualAmmo", maxDual)
			if d.Value == 0 or d.Value > maxDual then
				d.Value = maxDual
			end
		end
	end

	updateAmmoCapacity()

	if self.Data.totalAmmo and not self.Tool:FindFirstChild("totalAmmo") then
		local t = Instance.new("IntValue", self.Tool)
		t.Name = "totalAmmo"
		t.Value = self.Data.totalAmmo
	end

	local upgradesFolder = self.Player:FindFirstChild("Upgrades")
	if upgradesFolder and upgradesFolder:FindFirstChild("Ammo") then
		local ammoConn = upgradesFolder.Ammo.Changed:Connect(function()
			updateAmmoCapacity()
		end)
		table.insert(self.Connections, ammoConn)
	end
end

function WeaponClass:SetupEvents()
	local mouseEvent = self.Tool:WaitForChild("MouseEvent", 5)
	if not mouseEvent then
		return
	end

	local eventConn = mouseEvent.OnServerEvent:Connect(function(clientPlr, action, arg1, arg2, arg3)
		if clientPlr ~= self.Player then
			return
		end
		local char = self.Player.Character
		if not char then
			return
		end

		if action == "Hit" then
			self:ProcessHit(arg1, arg3)
			return
		end

		if self.Tool.Parent ~= char then
			return
		end
		local hum = char:FindFirstChild("Humanoid")
		if not hum or hum.Health <= 0 then
			return
		end

		if action == "Fire" then
			self:Fire(arg1, arg2, arg3)
		elseif action == "Reload" then
			self:Reload()
		elseif action == "ToggleDual" then
			self:ToggleDual()
		elseif action == "StartHeal" then
			self:StartHeal()
		elseif action == "CompleteHeal" then
			self:CompleteHeal(hum)
		elseif action == "CancelHeal" then
			self.HealStartTime = nil
		elseif action == "DestroyWeapon" then
			self:DestroyWeaponLogic()
		end
	end)
	table.insert(self.Connections, eventConn)

	local reloadEvent = self.Tool:FindFirstChild("Reload")
	if reloadEvent and reloadEvent:IsA("RemoteEvent") then
		local rConn = reloadEvent.OnServerEvent:Connect(function(plr)
			if plr == self.Player then
				self:Reload()
			end
		end)
		table.insert(self.Connections, rConn)
	end
	
	table.insert(self.Connections, self.Tool:GetAttributeChangedSignal("IsDualMode"):Connect(function()
		self:UpdateDualVisuals(self.Tool:GetAttribute("IsDualMode"))
	end))

	table.insert(self.Connections, self.Tool.Equipped:Connect(function()
		local isDual = self.Tool:GetAttribute("IsDualMode")
		if type(isDual) ~= "boolean" then
			isDual = self.Data.isDual
		end

		task.wait(0.05)
		if self.Tool.Parent == self.Player.Character then
			self:UpdateDualVisuals(isDual)
		end
	end))

	table.insert(self.Connections, self.Tool.Unequipped:Connect(function()
		self:UpdateDualVisuals(false)

		local char = self.Player.Character
		local leftArm = char and (char:FindFirstChild("Left Arm") or char:FindFirstChild("LeftHand"))
		if leftArm and leftArm:FindFirstChild("LeftGrip") then
			leftArm.LeftGrip:Destroy()
		end
	end))
end

-- LOGIKA MENEMBAK & HIT
function WeaponClass:Fire(arg1, aimDir, seed)
	if self.Tool:GetAttribute("Reloading") then
		return
	end

	local fireRate = self.Data.speed or 1
	local fireInterval = 1 / fireRate
	local now = os.clock()

	if (now - self.LastFireTime) < (fireInterval - 0.05) then
		return
	end

	local isDualActive = self.Tool:GetAttribute("IsDualMode") or self.Data.isDual
	local ammoContainer = isDualActive and self.Tool:FindFirstChild("dual_ammo") or self.Tool:FindFirstChild("Ammo")
	local shotsFired = (isDualActive and self.Data.simultaneous) and 2 or 1

	if ammoContainer then
		if ammoContainer.Value < shotsFired then
			if isDualActive and self.Tool:FindFirstChild("dual_ammo") then
				self.Tool:SetAttribute("IsDualMode", false)
				self.Tool:SetAttribute("DualDepleted", true) 
			end
			return 
		end
		ammoContainer.Value -= shotsFired
	else
		return
	end

	self.LastFireTime = now

	if typeof(aimDir) ~= "Vector3" then
		aimDir = self.Player.Character:FindFirstChild("Head") and self.Player.Character.Head.CFrame.LookVector or Vector3.new(0,0,0)
	end

	if self.Data.explosive then
		for i = #self.ValidatedShots, 1, -1 do
			if now - self.ValidatedShots[i].Time > (self.Data.lifetime or 10) + 2 then
				table.remove(self.ValidatedShots, i)
			end
		end

		table.insert(self.ValidatedShots, {
			Time = now,
			Origin = self.Player.Character.PrimaryPart.Position
		})
	end

	local isProj = self.Data.weaponType == "Throw" or self.Data.weaponType == "Trap" or self.Data.weaponType == "Grenade"
	if not isProj then
		GlobalEvent:FireAllClients("ReplicateBullet", self.Player, arg1, aimDir, self.Tool.Name)
	end

	if self.Data.weaponType == "Push" then
		self:HandleAirCannon(aimDir)
	elseif not isProj and not self.Data.explosive then
		self:PerformRaycastDamage(aimDir, seed)
		if isDualActive and self.Data.simultaneous then
			self:PerformRaycastDamage(aimDir, (seed or 0) + 1)
		end
	end
end

function WeaponClass:ProcessHit(hitPos, hitPart)
	if not self.Data.explosive then
		return
	end
	if typeof(hitPos) ~= "Vector3" then
		return
	end

	local validIndex = nil
	for i, shot in ipairs(self.ValidatedShots) do
		local elapsed = os.clock() - shot.Time
		if elapsed <= (self.Data.lifetime or 10) then
			local maxRangeDist = (self.Data.distance or 1500) + 50 
			local actualDist = (hitPos - shot.Origin).Magnitude

			if actualDist <= maxRangeDist then
				local maxTravel = (self.Data.bullet_speed * elapsed) + 40
				if actualDist <= maxTravel then
					validIndex = i
					break
				end
			end
		end
	end

	if not validIndex then
		return
	end
	table.remove(self.ValidatedShots, validIndex)

	if self.Data.sticky and typeof(hitPart) == "Instance" then
		self:HandleSticky(hitPos, hitPart)
	else
		self:HandleExplosion(hitPos)
	end
end

function WeaponClass:PerformRaycastDamage(clientDir, seed)
	local char = self.Player.Character
	if clientDir.Magnitude < 0.01 then
		return
	end
	clientDir = clientDir.Unit

	local root = char:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end

	local realOrigin = root.Position + Vector3.new(0, 1.4, 0)
	local rng = seed and Random.new(seed) or Random.new()
	local spread = self.Data.spread or 0

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = {char,
		workspace:FindFirstChild("Bullets"),
		workspace:FindFirstChild("SpawnNeutral")
	}
	params.IgnoreWater = true

	for i = 1, (self.Data.bullets_per_shoot or 1) do
		local spreadVec = spread > 0 and Vector3.new(rng:NextNumber(-spread, spread)/1000, rng:NextNumber(-spread, spread)/1000, rng:NextNumber(-spread, spread)/1000) or Vector3.zero
		local finalDir = (clientDir + spreadVec).Unit

		local maxDist = self.Data.distance or 1000
		local backTrackDist = 4
		local backTrackOrigin = realOrigin - (finalDir * backTrackDist)
		local totalDist = maxDist + backTrackDist

		local result = workspace:Raycast(backTrackOrigin, finalDir * totalDist, params)
		if not result then
			local safeSphereDist = math.min(totalDist - 1, 1000)
			result = workspace:Spherecast(backTrackOrigin, 0.8, finalDir * safeSphereDist, params)
		end

		if result and not CombatUtils.isIgnoredTarget(result.Instance) then
			local model = result.Instance:FindFirstAncestorOfClass("Model")
			local hum = model and model:FindFirstChildOfClass("Humanoid")
			local targetPlr = hum and Players:GetPlayerFromCharacter(model)

			if hum and hum.Health > 0 and CombatUtils.canDamage(self.Player, targetPlr) then
				local wasAlive = hum.Health > 0

				if self.Data.weaponType == "Stun" then
					self:HandleStun(hum)
				elseif self.Data.weaponType == "Snowball" then
					hum:SetAttribute("Combat", tick())
					hum:TakeDamage(self.Data.damage)
					GlobalEvent:FireClient(self.Player, "HitMarker", hum.Health <= 0)
					if targetPlr then
						GlobalEvent:FireClient(targetPlr, "SnowBlind")
					end

					if wasAlive and hum.Health <= 0 then
						CombatUtils.HandleKill(self.Player, hum, "Snowball")
					end
				else
					hum:SetAttribute("Combat", tick())
					hum:TakeDamage(self.Data.damage)
					GlobalEvent:FireClient(self.Player, "HitMarker", hum.Health <= 0)
					if wasAlive and hum.Health <= 0 then
						CombatUtils.HandleKill(self.Player, hum, self.Data.weaponType)
					end
				end
			end
		end
	end
end

-- LEDAKAN & SPECIAL WEAPON
function WeaponClass:HandleExplosion(position)
	local explosion = Instance.new("Explosion")
	explosion.Position = position
	explosion.BlastRadius = self.Data.blast_radius
	explosion.BlastPressure = 0
	explosion.Parent = workspace.Items

	local soundPart = Instance.new("Part")
	soundPart.Name = "ExplosionAudio"
	soundPart.Transparency = 1
	soundPart.Anchored = true
	soundPart.CanCollide = false
	soundPart.CanQuery = false
	soundPart.CanTouch = false
	soundPart.Position = position
	soundPart.Parent = workspace.Items

	if ExplosionTemplate then
		local sfx = ExplosionTemplate:Clone()
		sfx.Parent = soundPart
		sfx.RollOffMaxDistance = 150
		sfx.RollOffMinDistance = 5
		sfx.RollOffMode = Enum.RollOffMode.InverseTapered
		sfx.Volume = 1
		sfx:Play()
		Debris:AddItem(soundPart, sfx.TimeLength)
	else
		Debris:AddItem(soundPart, 1) 
	end

	local overlapParams = OverlapParams.new()
	overlapParams.FilterType = Enum.RaycastFilterType.Exclude
	if self.Player and self.Player.Character then
		overlapParams.FilterDescendantsInstances = {self.Player.Character}
	end

	local hitList = {}
	for _, part in ipairs(workspace:GetPartBoundsInRadius(position, self.Data.blast_radius, overlapParams)) do
		if not CombatUtils.isIgnoredTarget(part) then
			local model = part:FindFirstAncestorOfClass("Model")
			local hum = model and model:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 and not hitList[hum] then
				local targetPlr = Players:GetPlayerFromCharacter(model)
				if CombatUtils.canDamage(self.Player, targetPlr) then
					hitList[hum] = true
					local wasAlive = hum.Health > 0
					hum:SetAttribute("Combat", tick())
					hum:TakeDamage(self.Data.damage)
					GlobalEvent:FireClient(self.Player, "HitMarker", hum.Health <= 0)
					if wasAlive and hum.Health <= 0 then
						CombatUtils.HandleKill(self.Player, hum, self.Data.weaponType)
					end
				end
			end
		end
	end
end

function WeaponClass:HandleSticky(position, hitPart)
	local ammoName = self.Data.ammoName or "CrossbowAmmo"
	local ammoTemplate = ItemsFolder:FindFirstChild(ammoName) or ItemsFolder:FindFirstChild("Bullet")

	if not ammoTemplate then
		self:HandleExplosion(position)
		return
	end

	local bulletsFolder = workspace:FindFirstChild("Bullets")
	local finalTarget = hitPart

	if bulletsFolder then
		for i = 1, 10 do
			if finalTarget:IsDescendantOf(bulletsFolder) then
				local targetModel = finalTarget:FindFirstAncestorOfClass("Model") or finalTarget
				local foundAnchor = nil
				for _, desc in ipairs(targetModel:GetDescendants()) do
					if desc:IsA("WeldConstraint") or desc:IsA("Weld") then
						local p0, p1 = desc.Part0, desc.Part1
						if p0 and p1 then
							if not p0:IsDescendantOf(targetModel) then
								foundAnchor = p0
								break
							elseif not p1:IsDescendantOf(targetModel) then
								foundAnchor = p1
								break
							end
						end
					end
				end
				if foundAnchor then
					finalTarget = foundAnchor
				else
					break
				end
			else
				break
			end
		end
	end

	local bomb = ammoTemplate:Clone()
	bomb.CFrame = CFrame.new(position)
	bomb.Parent = bulletsFolder or workspace

	local isTargetStillBullet = (bulletsFolder and finalTarget:IsDescendantOf(bulletsFolder))
	local isWorldGeometry = (finalTarget == workspace or finalTarget.Anchored)

	if isTargetStillBullet or (isWorldGeometry and not finalTarget:FindFirstAncestorOfClass("Model")) then
		bomb.Anchored = true
		bomb.CanCollide = false
	else
		bomb.Anchored = false
		bomb.CanCollide = false
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = bomb
		weld.Part1 = finalTarget
		weld.Parent = bomb
	end

	local beepSound = OtherSounds:FindFirstChild("Countdown") or OtherSounds:FindFirstChild("Beep")
	local activeSound = nil
	if beepSound then
		activeSound = beepSound:Clone()
		activeSound.Name = "CountdownSFX"
		activeSound.Parent = bomb
		activeSound.Looped = false 
	end

	task.spawn(function()
		local currentDelay = 0.8 
		while bomb.Parent do
			if activeSound then
				activeSound:Stop()
				activeSound.TimePosition = 0
				activeSound:Play()
			end

			bomb.Color = Color3.fromRGB(255, 0, 0)
			bomb.Material = Enum.Material.Neon

			local onDuration = math.min(0.1, currentDelay / 2)
			task.wait(onDuration)

			if not bomb.Parent then
				break
			end

			bomb.Color = Color3.fromRGB(255, 255, 255)
			bomb.Material = Enum.Material.Plastic

			local offDuration = currentDelay - onDuration
			if offDuration > 0 then
				task.wait(offDuration)
			end
			currentDelay = math.clamp(currentDelay * 0.65, 0.05, 1.0)
		end
	end)

	task.delay(self.Data.sticky_duration or 3, function()
		if bomb then
			self:HandleExplosion(bomb.Position)
			bomb:Destroy()
		end
	end)
end

function WeaponClass:HandleAirCannon(aimDir)
	local char = self.Player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end

	local origin = root.Position
	local range = self.Data.distance or 25
	local pushForce = self.Data.knockback or 150 

	local overlapParams = OverlapParams.new()
	overlapParams.FilterDescendantsInstances = {char, workspace:FindFirstChild("Bullets")}
	overlapParams.FilterType = Enum.RaycastFilterType.Exclude

	local partsInRadius = workspace:GetPartBoundsInRadius(origin, range, overlapParams)
	local processedHumanoids = {}

	for _, part in ipairs(partsInRadius) do
		if CombatUtils.isIgnoredTarget(part) then
			continue
		end

		local model = part:FindFirstAncestorOfClass("Model")
		local hum = model and model:FindFirstChildOfClass("Humanoid")
		local hitRoot = model and model:FindFirstChild("HumanoidRootPart")

		if hum and hitRoot and hum.Health > 0 and not processedHumanoids[hum] then
			local targetPlayer = Players:GetPlayerFromCharacter(model)

			if not CombatUtils.canDamage(self.Player, targetPlayer) then
				continue
			end

			processedHumanoids[hum] = true
			local dirToTarget = (hitRoot.Position - origin).Unit
			local lookDir = aimDir.Unit 
			local dotProduct = lookDir:Dot(dirToTarget)

			if dotProduct > 0.7 then
				if hitRoot:CanSetNetworkOwnership() then
					pcall(function()
						hitRoot:SetNetworkOwner(nil)
					end)
				end

				local pushDir = (lookDir + Vector3.new(0, 0.5, 0)).Unit 
				hitRoot:ApplyImpulse(pushDir * pushForce * hitRoot.AssemblyMass)

				task.spawn(function()
					if not hum:GetAttribute("AirCannonHit") then
						hum:SetAttribute("AirCannonHit", true)

						local savedWS = hum:GetAttribute("OldWalkSpeed")
						local savedJH = hum:GetAttribute("OldJumpHeight")

						if not savedWS then
							hum:SetAttribute("OldWalkSpeed", hum.WalkSpeed)
						end
						if not savedJH then
							hum:SetAttribute("OldJumpHeight", hum.JumpHeight)
						end

						hum.WalkSpeed = 4
						hum.JumpHeight = 0

						task.wait(0.5)
						if hum and hum.Health > 0 then
							if not hum:GetAttribute("Stunned") then
								local restoreWS = hum:GetAttribute("OldWalkSpeed")
								local restoreJH = hum:GetAttribute("OldJumpHeight")

								if restoreWS then
									hum.WalkSpeed = restoreWS
								end
								if restoreJH then
									hum.JumpHeight = restoreJH
								end

								hum:SetAttribute("OldWalkSpeed", nil)
								hum:SetAttribute("OldJumpHeight", nil)
							end

							hum:SetAttribute("AirCannonHit", nil)
							if targetPlayer and hitRoot and hitRoot:CanSetNetworkOwnership() then
								pcall(function()
									hitRoot:SetNetworkOwner(targetPlayer)
								end)
							end
						end
					end
				end)
			end
		end
	end
end

function WeaponClass:HandleStun(targetHum)
	local myChar = self.Player.Character
	local targetChar = targetHum.Parent
	if not myChar or not targetChar then
		return
	end

	local myRoot = myChar:FindFirstChild("HumanoidRootPart")
	local targetRoot = targetChar:FindFirstChild("HumanoidRootPart")
	if not myRoot or not targetRoot then
		return
	end

	local dist = (myRoot.Position - targetRoot.Position).Magnitude
	local maxRange = self.Data.distance or 15 
	if dist > (maxRange + 8) then
		return
	end

	if not targetHum:GetAttribute("Stunned") then
		local originalWalkSpeed = targetHum.WalkSpeed
		local originalJumpHeight = targetHum.JumpHeight

		targetHum:SetAttribute("OldWalkSpeed", originalWalkSpeed)
		targetHum:SetAttribute("OldJumpHeight", originalJumpHeight)

		targetHum:SetAttribute("Stunned", true)
		targetHum.WalkSpeed = 4
		targetHum.JumpHeight = 0
		targetHum.AutoRotate = false 

		local taserSound = OtherSounds:FindFirstChild("Taser")
		if taserSound then
			local sfx = taserSound:Clone()
			sfx.Parent = targetRoot
			sfx:Play()
			Debris:AddItem(sfx, 2)
		end

		local torso = targetChar:FindFirstChild("Torso") or targetChar:FindFirstChild("UpperTorso") or targetRoot
		local particles = {}
		if torso then
			local electric = Instance.new("ParticleEmitter")
			electric.Name = "StunSparks"
			electric.Texture = "rbxassetid://1084969997" 
			electric.Color = ColorSequence.new(Color3.fromRGB(0, 255, 255))
			electric.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0)})
			electric.Lifetime = NumberRange.new(0.1, 0.3)
			electric.Rate = 50
			electric.Speed = NumberRange.new(0)
			electric.SpreadAngle = Vector2.new(360, 360)
			electric.LightEmission = 1
			electric.Parent = torso
			table.insert(particles, electric)
		end

		task.delay(self.Data.stunDuration or 3, function()
			if targetHum then
				local savedWS = targetHum:GetAttribute("OldWalkSpeed")
				local savedJH = targetHum:GetAttribute("OldJumpHeight")

				if savedWS then
					targetHum.WalkSpeed = savedWS
				end
				if savedJH then
					targetHum.JumpHeight = savedJH
				end

				targetHum.AutoRotate = true
				targetHum:SetAttribute("Stunned", nil)
				targetHum:SetAttribute("OldWalkSpeed", nil)
				targetHum:SetAttribute("OldJumpHeight", nil)

				for _, v in ipairs(particles) do
					v:Destroy()
				end
			end
		end)
	end
end

-- MEKANIK TAMBAHAN (Reload, Heal, Dual)
function WeaponClass:Reload()
	if self.Tool:GetAttribute("Reloading") then
		return
	end

	local isDual = self.Tool:GetAttribute("IsDualMode")
	local maxClip = isDual and (self.Tool:GetAttribute("MaxDualAmmo") or self.Data.dual_ammo) or (self.Tool:GetAttribute("MaxAmmo") or self.Data.ammo)
	local targetAmmoObj = isDual and self.Tool:FindFirstChild("dual_ammo") or self.Tool:FindFirstChild("Ammo")
	local tAmmoObj = self.Tool:FindFirstChild("totalAmmo")

	if not targetAmmoObj or targetAmmoObj.Value >= maxClip then
		return
	end
	if tAmmoObj and tAmmoObj.Value <= 0 then
		return
	end

	GlobalEvent:FireAllClients("ReplicateReload", self.Player, self.Tool.Name)
	self.Tool:SetAttribute("Reloading", true)
	task.wait(self.Data.reload_speed or 2)

	if targetAmmoObj then
		if tAmmoObj then
			local needed = maxClip - targetAmmoObj.Value
			if tAmmoObj.Value >= needed then
				tAmmoObj.Value -= needed
				targetAmmoObj.Value = maxClip
			else
				targetAmmoObj.Value += tAmmoObj.Value
				tAmmoObj.Value = 0
			end
		else
			targetAmmoObj.Value = maxClip
		end
	end
	self.Tool:SetAttribute("Reloading", false)
end

function WeaponClass:StartHeal()
	if not self.Data.heal then
		return
	end

	if self.Tool:FindFirstChild("Ammo") and self.Tool.Ammo.Value <= 0 then
		return
	end

	if self.Tool:GetAttribute("Reloading") then
		return
	end

	self.HealStartTime = os.clock()
end

function WeaponClass:CompleteHeal(hum)
	if not self.Data.heal or not self.HealStartTime then
		return
	end

	local timeElapsed = os.clock() - self.HealStartTime
	local requiredTime = self.Data.speed or 3

	if timeElapsed < (requiredTime - 0.2) then
		self.HealStartTime = nil
		return 
	end

	if hum.Health < hum.MaxHealth then
		local ammo = self.Tool:FindFirstChild("Ammo")
		if not ammo or ammo.Value <= 0 then
			self.HealStartTime = nil
			return 
		end

		ammo.Value -= 1
		local healAmount = self.Data.heal or 50 
		hum.Health = math.min(hum.MaxHealth, hum.Health + healAmount)

		if _G.TrackQuest then
			_G.TrackQuest(self.Player, "Heal", "Medkit", healAmount)
		end
	end

	self.HealStartTime = nil
end

function WeaponClass:ToggleDual()
	local dAmmo = self.Tool:FindFirstChild("dual_ammo")
	if dAmmo and dAmmo.Value <= 0 then
		self.Tool:SetAttribute("IsDualMode", false) 
		return 
	end

	if self.Tool:GetAttribute("DualDepleted") and dAmmo.Value > 0 then
		self.Tool:SetAttribute("DualDepleted", false)
	end

	local currentMode = self.Tool:GetAttribute("IsDualMode")
	self.Tool:SetAttribute("IsDualMode", not currentMode)
end

function WeaponClass:UpdateDualVisuals(active)
	local leftGunModel = self.Tool:FindFirstChild("LeftGun")
	local leftHandle = self.Tool:FindFirstChild("LeftHandle", true)

	local function setTrans(model, t)
		if model:IsA("BasePart") or model:IsA("MeshPart") then
			model.Transparency = t
		end

		for _, v in pairs(model:GetDescendants()) do
			if v:IsA("BasePart") or v:IsA("Texture") or v:IsA("Decal") then
				v.Transparency = t
			end
		end
	end

	if leftGunModel then
		setTrans(leftGunModel, active and 0 or 1)
	elseif leftHandle then
		setTrans(leftHandle, active and 0 or 1)
	end

	local sw = self.Tool:FindFirstChild("SafetyWeld")
	if sw then
		sw.Enabled = not active
	end

	local char = self.Player.Character
	if char and leftHandle then
		local leftArm = char:FindFirstChild("Left Arm") or char:FindFirstChild("LeftHand")
		if leftArm then
			local grip = leftArm:FindFirstChild("LeftGrip")
			if active then
				if not grip then
					grip = Instance.new("Motor6D")
					grip.Name = "LeftGrip"
					grip.Part0 = leftArm
					grip.Part1 = leftHandle
					grip.C0 = CFrame.new(0, -1, 0) * CFrame.Angles(math.rad(-90), math.rad(180), 0)
					grip.Parent = leftArm
					leftHandle.Anchored = false
					leftHandle.CanCollide = false
				end
			else
				if grip then
					grip:Destroy()
				end
			end
		end
	end
end

function WeaponClass:DestroyWeaponLogic()
	local tAmmoObj = self.Tool:FindFirstChild("totalAmmo")
	if tAmmoObj and tAmmoObj.Value <= 0 then
		local singleAmmo = self.Tool:FindFirstChild("Ammo")
		local dualAmmo = self.Tool:FindFirstChild("dual_ammo")

		local singleEmpty = not singleAmmo or singleAmmo.Value <= 0
		local dualEmpty = not dualAmmo or dualAmmo.Value <= 0

		if singleEmpty and dualEmpty then
			self.Tool:Destroy()
		end
	end
end

function WeaponClass:Destroy()
	for _, conn in ipairs(self.Connections) do
		if conn.Connected then
			conn:Disconnect()
		end
	end
	self.Connections = {}
	self.ValidatedShots = {}
end
return WeaponClass