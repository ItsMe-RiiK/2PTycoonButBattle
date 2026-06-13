local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")
local ServerScriptService = game:GetService("ServerScriptService")

local Folder = ServerScriptService:WaitForChild("CombatSystem")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local CombatUtils = require(Folder:WaitForChild("CombatUtils"))
local GunsModule = require(Modules:WaitForChild("Guns"))

local ItemBase = require(script.Parent)

local TurretBuddy = setmetatable({}, ItemBase)
TurretBuddy.__index = TurretBuddy

function TurretBuddy.new(model, ownerPlayer)
	local self = ItemBase.new(model, "TurretBuddy", ownerPlayer)
	setmetatable(self, TurretBuddy)

	self.Config = {
		Range = 30,
		Damage = 2,
		FireRate = 0.15,
		PredictionTime = 0.15,
		MaxHealth = 100,
		Lifetime = 120,
		TurnSpeed = 0.2,
		IdleSpeed = 1.5,
		ScanRange = math.rad(90), 
	}

	self.HeadModel = model:WaitForChild("Head")
	self.Pivot = self.HeadModel:WaitForChild("Pivot")
	self.HeadModel.PrimaryPart = self.Pivot

	self.FirePoint = model:FindFirstChild("GunFirePoint", true) 
	if not self.FirePoint then
		local pitchModel = self.HeadModel:FindFirstChild("Pitch")
		if pitchModel then
			local handle = pitchModel:FindFirstChild("Handle")
			if handle then
				self.FirePoint = handle:FindFirstChild("GunFirePoint")
			end
		end
	end

	if not self.FirePoint then
		self:Destroy()
		return nil
	end

	local soundFolder = ReplicatedStorage:WaitForChild("Sounds", 5)
	if soundFolder and soundFolder:FindFirstChild("Gun") then
		self.SoundTemplate = soundFolder.Gun:FindFirstChild("Turret")
	end

	self.BaseYawCFrame = self.Pivot.CFrame 
	self.CurrentYawCFrame = self.Pivot.CFrame
	self.Target = nil
	self.FireCooldown = 0
	self.ScanCooldown = 0

	self.WeaponType = (GunsModule["TurretBuddy"] and GunsModule["TurretBuddy"].weaponType) or "Trap"

	self:Setup()
	return self
end

function TurretBuddy:Setup()
	self:_SetupHealth()
	self:_ApplyColor()

	if self.Owner then
		table.insert(self.Connections, self.Owner:GetPropertyChangedSignal("Team"):Connect(function()
			self:_ApplyColor()
		end))
	end

	task.delay(self.Config.Lifetime, function()
		self:Destroy()
	end)
	self:_Start()
end

function TurretBuddy:_SetupHealth()
	local hum = self.Model:FindFirstChild("Humanoid") or self.Model:FindFirstChild("Mechanism")
	if not hum then
		hum = Instance.new("Humanoid")
		hum.Name = "Mechanism"
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.Parent = self.Model
	end

	hum.MaxHealth = self.Config.MaxHealth
	hum.Health = self.Config.MaxHealth

	table.insert(self.Connections, hum.HealthChanged:Connect(function(newHealth) 
		if newHealth <= 0 then
			self:Destroy()
		end
	end))

	self.Humanoid = hum
end

function TurretBuddy:_ApplyColor()
	local color = Color3.new(0.5, 0.5, 0.5) 
	if self.Owner and self.Owner.TeamColor then
		color = self.Owner.TeamColor.Color
	end

	local targetParts = { ["colorized"] = true, ["Pivot"] = true }
	if self.HeadModel then
		for _, part in ipairs(self.HeadModel:GetDescendants()) do
			if part:IsA("BasePart") and targetParts[part.Name] then
				part.Color = color
			end
		end
	end
end

function TurretBuddy:_HasLineOfSight(hrp)
	local origin = self.FirePoint.WorldPosition
	local direction = hrp.Position - origin
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { self.Model }
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true
	local result = Workspace:Raycast(origin, direction, params)
	return result and result.Instance:IsDescendantOf(hrp.Parent)
end

function TurretBuddy:_IsValidTarget(char, hum)
	if not char or not hum or hum.Health <= 0 then
		return false
	end

	local targetPlayer = Players:GetPlayerFromCharacter(char)
	local ownerId = char:GetAttribute("OwnerId")

	if ownerId then
		if self.Owner and ownerId == self.Owner.UserId then
			return false
		end

		local trapOwner = Players:GetPlayerByUserId(ownerId)
		if trapOwner and not CombatUtils.canDamage(self.Owner, trapOwner) then
			return false 
		end
		return true 
	end

	return CombatUtils.canDamage(self.Owner, targetPlayer)
end

function TurretBuddy:_FindTarget()
	local best, bestDist
	local params = OverlapParams.new()
	params.FilterDescendantsInstances = { self.Model }
	params.FilterType = Enum.RaycastFilterType.Exclude

	local parts = Workspace:GetPartBoundsInRadius(self.Pivot.Position, self.Config.Range, params)
	local checkedHumanoids = {} 

	for _, part in ipairs(parts) do
		local char = part.Parent
		if not char then
			continue
		end

		local hum = char:FindFirstChild("Humanoid")
		if not hum and char.Parent then
			char = char.Parent
			hum = char:FindFirstChild("Humanoid")
		end

		if hum and not checkedHumanoids[hum] then
			checkedHumanoids[hum] = true

			if self:_IsValidTarget(char, hum) then
				local hrp = char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart
				if hrp then
					local dist = (hrp.Position - self.Pivot.Position).Magnitude
					if dist <= self.Config.Range and self:_HasLineOfSight(hrp) then
						if not bestDist or dist < bestDist then
							bestDist = dist
							best = hrp
						end
					end
				end
			end
		end
	end
	return best
end

function TurretBuddy:_Predict(hrp)
	if hrp then
		return hrp.Position + hrp.AssemblyLinearVelocity * self.Config.PredictionTime
	end
	return Vector3.new(0,0,0)
end

function TurretBuddy:_PlayFireSound()
	if not self.SoundTemplate then
		return
	end
	local sound = self.SoundTemplate:Clone()
	sound.Parent = self.FirePoint
	sound:Play()
	Debris:AddItem(sound, sound.TimeLength + 0.1) 
end

function TurretBuddy:_Fire(hrp)
	if self.FireCooldown > 0 then
		return
	end

	self.FireCooldown = self.Config.FireRate
	self:_PlayFireSound()

	local origin = self.FirePoint.WorldPosition
	local targetPos = self:_Predict(hrp)
	local direction = (targetPos - origin).Unit * self.Config.Range
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { self.Model }
	params.FilterType = Enum.RaycastFilterType.Exclude

	local result = Workspace:Raycast(origin, direction, params)
	if result then
		local hitPart = result.Instance
		local char = hitPart.Parent
		local hum = char:FindFirstChild("Humanoid") or (char.Parent and char.Parent:FindFirstChild("Humanoid"))

		if hum and hum.Health > 0 then
			if not self:_IsValidTarget(char, hum) then
				return
			end

			local wasAlive = hum.Health > 0
			hum:SetAttribute("Combat", tick())
			hum:TakeDamage(self.Config.Damage)

			if wasAlive and hum.Health <= 0 and self.Owner then
				CombatUtils.HandleKill(self.Owner, hum, self.WeaponType)
			end
		end
	end
end

function TurretBuddy:_Update(dt)
	if not self.Humanoid or self.Humanoid.Health <= 0 then
		return
	end

	self.FireCooldown = math.max(0, self.FireCooldown - dt)
	self.ScanCooldown = (self.ScanCooldown or 0) - dt

	if self.ScanCooldown <= 0 then
		self.ScanCooldown = 0.3

		if self.Target then
			local char = self.Target.Parent

			if not char or not char.Parent then
				self.Target = nil
			else
				local hum = char:FindFirstChild("Humanoid")

				if not self:_IsValidTarget(char, hum) then
					self.Target = nil
				else
					local dist = (self.Target.Position - self.Pivot.Position).Magnitude
					if dist > self.Config.Range or not self:_HasLineOfSight(self.Target) then
						self.Target = nil
					end
				end
			end
		end

		if not self.Target then
			self.Target = self:_FindTarget()
		end
	end

	local targetYawCF
	if self.Target then
		local predicted = self:_Predict(self.Target)
		local lookPos = Vector3.new(predicted.X, self.Pivot.Position.Y, predicted.Z)
		targetYawCF = CFrame.lookAt(self.Pivot.Position, lookPos)
		self:_Fire(self.Target)
	else
		local time = os.clock()
		local sineWave = math.sin(time * self.Config.IdleSpeed)
		local yawOffset = sineWave * self.Config.ScanRange
		targetYawCF = self.BaseYawCFrame * CFrame.Angles(0, yawOffset, 0)
	end

	self.CurrentYawCFrame = self.CurrentYawCFrame:Lerp(targetYawCF, self.Config.TurnSpeed)
	self.HeadModel:PivotTo(self.CurrentYawCFrame)
end

function TurretBuddy:_Start()
	local conn = RunService.Heartbeat:Connect(function(dt)
		if not self.IsActive or not self.Model or not self.Model.Parent then
			return
		end
		self:_Update(dt)
	end)
	table.insert(self.Connections, conn)
end

function TurretBuddy:Destroy()
	if not self.IsActive then
		return
	end
	local explosion = Instance.new("Explosion")
	explosion.Position = self.Pivot and self.Pivot.Position or (self.Model and self.Model.PrimaryPart.Position) or Vector3.zero
	explosion.BlastRadius = 0
	explosion.Parent = Workspace.Items
	ItemBase.Destroy(self)
end

return TurretBuddy