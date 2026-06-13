local TurretSystem = {}
TurretSystem.__index = TurretSystem

local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Functions = require(Modules:WaitForChild("Functions"))
local FireRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Fire")

local CONFIG = {
	Range = 50,
	Damage = 7,
	FireRate = 0.1,
	PredictionTime = 0.15,
	TurnSpeed = 0.15,
	IdleSpeed = 0.5,
	ScanRange = math.rad(80),
	StowAngle = math.rad(-30),
	MaxPitch = math.rad(45),
	MinPitch = math.rad(-45),
}

function TurretSystem.new(model)
	local self = setmetatable({}, TurretSystem)
	self.Model = model

	self.IsActive = true
	self.IsPoweredOn = true
	self.Connections = {}
	self.Target = nil
	self.FireCooldown = 0
	self.ScanCooldown = 0

	self.HeadModel = model:WaitForChild("Head")
	self.Pivot = self.HeadModel:WaitForChild("Pivot")
	self.HeadModel.PrimaryPart = self.Pivot

	self.PitchModel = self.HeadModel:WaitForChild("Pitch")
	self.GunHead = self.PitchModel:WaitForChild("Head")
	self.PitchModel.PrimaryPart = self.GunHead

	self.Handle = self.PitchModel:WaitForChild("Handle")
	self.FirePoint = self.Handle:WaitForChild("GunFirePoint")

	self.CurrentYawCFrame = self.Pivot.CFrame
	self.OffsetVector = self.Pivot.CFrame:PointToObjectSpace(self.GunHead.Position)
	self.DefaultPitchRotation = self.Pivot.CFrame:ToObjectSpace(self.GunHead.CFrame).Rotation
	self.BaseYawCFrame = self.Pivot.CFrame 

	self.RayParams = RaycastParams.new()
	self.RayParams.FilterDescendantsInstances = { self.Model }
	self.RayParams.FilterType = Enum.RaycastFilterType.Exclude
	self.RayParams.IgnoreWater = true

	local soundFolder = ReplicatedStorage:WaitForChild("Sounds", 5)
	if soundFolder and soundFolder:FindFirstChild("Gun") then
		self.SoundTemplate = soundFolder.Gun:FindFirstChild("Turret")
	end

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

	task.spawn(function()
		self:_InitializeReal()
	end)

	local destroyConn
	destroyConn = self.Model.AncestryChanged:Connect(function(_, parent)
		if not parent or not self.Model:IsDescendantOf(workspace) then
			self:Cleanup()
		end
	end)
	table.insert(self.Connections, destroyConn)

	return self
end

function TurretSystem:_InitializeReal()
	if not self.IsActive then
		return
	end

	local ownerVal = self.Tycoon:WaitForChild("Owner" .. self.Slot, 5)

	if ownerVal then
		if ownerVal.Value then
			self:_SetOwner(ownerVal.Value)
		end

		local ownerConn = ownerVal:GetPropertyChangedSignal("Value"):Connect(function()
			self:_SetOwner(ownerVal.Value)
		end)
		table.insert(self.Connections, ownerConn)
	end

	self:_SetupPrompt()
	self:_Start()
end

function TurretSystem:_SetOwner(newOwner)
	self.OwnerPlayer = newOwner

	if newOwner then
		self.OwnerTeam = newOwner.Team

		if self.Prompt then
			self.Prompt:SetAttribute("Owner", newOwner.UserId)
		end

		local teamConn = newOwner:GetPropertyChangedSignal("Team"):Connect(function()
			if self.IsActive then
				self.OwnerTeam = newOwner.Team
				self:_ApplyColor()
			end
		end)
		table.insert(self.Connections, teamConn)
	else
		self.OwnerTeam = nil
	end

	self:_ApplyColor()
end

function TurretSystem:_ApplyColor()
	local color = Color3.new(0.5, 0.5, 0.5) 

	if self.OwnerPlayer and self.OwnerPlayer.TeamColor then
		color = self.OwnerPlayer.TeamColor.Color
	end

	for _, part in ipairs(self.Model:GetDescendants()) do
		if part:IsA("BasePart") and (part.Name == "Head" or part.Name == "Pivot") then
			part.Color = color
		end
	end
end

function TurretSystem:_IsEnemy(player)
	if not player then
		return false
	end
	if self.OwnerPlayer and player == self.OwnerPlayer then
		return false
	end
	if self.OwnerTeam and player.Team == self.OwnerTeam then
		return false
	end
	return true
end

function TurretSystem:_HasLineOfSight(hrp)
	local origin = self.FirePoint.WorldPosition
	local direction = hrp.Position - origin

	-- Gunakan RayParams dari Cache! Secepat Kilat!
	local result = Workspace:Raycast(origin, direction, self.RayParams)
	return result and result.Instance:IsDescendantOf(hrp.Parent)
end

function TurretSystem:_FindTarget()
	local best, bestDist
	for _, player in ipairs(Players:GetPlayers()) do
		if player.Character and self:_IsEnemy(player) then
			local hrp = player.Character:FindFirstChild("HumanoidRootPart")
			local hum = player.Character:FindFirstChild("Humanoid")

			if hrp and hum and hum.Health > 0 then
				local dist = (hrp.Position - self.Pivot.Position).Magnitude
				if dist <= CONFIG.Range and self:_HasLineOfSight(hrp) then
					if not bestDist or dist < bestDist then
						bestDist = dist
						best = hrp
					end
				end
			end
		end
	end
	return best
end

function TurretSystem:_Predict(hrp)
	return hrp.Position + hrp.AssemblyLinearVelocity * CONFIG.PredictionTime
end

function TurretSystem:_PlayFireSound()
	if not self.SoundTemplate then
		return
	end

	local sound = self.SoundTemplate:Clone()
	sound.Parent = self.FirePoint
	sound:Play()

	task.delay(sound.TimeLength + 0.1, function()
		if sound then
			sound:Destroy()
		end
	end)
end

function TurretSystem:_Fire(hrp)
	if self.FireCooldown > 0 then
		return
	end

	self.FireCooldown = CONFIG.FireRate
	self:_PlayFireSound()

	local origin = self.FirePoint.WorldPosition
	local targetPos = self:_Predict(hrp)
	local direction = (targetPos - origin).Unit * CONFIG.Range

	-- Gunakan RayParams dari Cache!
	local result = Workspace:Raycast(origin, direction, self.RayParams)

	if result then
		local hitPart = result.Instance
		local hum = hitPart.Parent:FindFirstChild("Humanoid") or hitPart.Parent.Parent:FindFirstChild("Humanoid")

		if hum then
			local p = Players:GetPlayerFromCharacter(hum.Parent)
			if p and not self:_IsEnemy(p) then
				return
			end

			local wasAlive = hum.Health > 0
			hum:SetAttribute("Combat", tick())
			hum:TakeDamage(CONFIG.Damage)

			if wasAlive and hum.Health <= 0 and self.OwnerPlayer then
				local killer = self.OwnerPlayer

				if _G.GetPlayerData then
					local killerData = _G.GetPlayerData(killer)
					if killerData then
						killerData:AddKills(1)
						local reward = Functions.killReward(killer)
						killerData:AddCash(reward)

						if _G.TrackQuest then
							_G.TrackQuest(killer, "Kill")
							_G.TrackQuest(killer, "Kill", "Turret")
						end
						FireRemote:FireClient(killer, "KillNotif", hum.Parent.Name, reward)
					end

					local victimPlayer = Players:GetPlayerFromCharacter(hum.Parent)
					if victimPlayer then
						local vData = _G.GetPlayerData(victimPlayer)
						if vData then
							vData:AddDeaths(1)
							FireRemote:FireClient(victimPlayer, "DeathNotif", killer.Name .. "'s Turret")
						end
					end
				end
			end
		end
	end
end

function TurretSystem:_Update(dt)
	if not self.BaseYawCFrame or not self.OwnerPlayer then
		return
	end

	self.FireCooldown = math.max(0, self.FireCooldown - dt)
	self.ScanCooldown = self.ScanCooldown - dt

	if self.ScanCooldown <= 0 then
		self.ScanCooldown = 0.25

		if self.IsPoweredOn and self.Target then
			local hum = self.Target.Parent:FindFirstChild("Humanoid")
			local dist = (self.Target.Position - self.Pivot.Position).Magnitude
			local player = Players:GetPlayerFromCharacter(self.Target.Parent)

			if not hum or hum.Health <= 0 or dist > CONFIG.Range or not self:_HasLineOfSight(self.Target) or (player and not self:_IsEnemy(player)) then
				self.Target = nil
			end
		end

		if self.IsPoweredOn and not self.Target then
			self.Target = self:_FindTarget()
		end
	end

	local targetYawCF, targetPitchAngle
	if not self.IsPoweredOn then
		targetYawCF = self.BaseYawCFrame
		targetPitchAngle = CONFIG.StowAngle 
	elseif self.Target then
		local predicted = self:_Predict(self.Target)
		local lookPos = Vector3.new(predicted.X, self.Pivot.Position.Y, predicted.Z)
		targetYawCF = CFrame.lookAt(self.Pivot.Position, lookPos)

		local dir = (predicted - self.FirePoint.WorldPosition).Unit
		local pitch = math.asin(dir.Y)
		targetPitchAngle = math.clamp(pitch, CONFIG.MinPitch, CONFIG.MaxPitch)
		self:_Fire(self.Target)
	else
		local time = os.clock()
		local sineWave = math.sin(time * CONFIG.IdleSpeed) 
		local yawOffset = sineWave * CONFIG.ScanRange 
		targetYawCF = self.BaseYawCFrame * CFrame.Angles(0, yawOffset, 0)
		targetPitchAngle = 0 
	end

	self.CurrentYawCFrame = self.CurrentYawCFrame:Lerp(targetYawCF, CONFIG.TurnSpeed)
	self.HeadModel:PivotTo(self.CurrentYawCFrame)

	local shoulderPosition = self.CurrentYawCFrame:ToWorldSpace(CFrame.new(self.OffsetVector))
	local pitchRotation = self.DefaultPitchRotation * CFrame.Angles(targetPitchAngle, 0, 0)
	local finalPitchCFrame = shoulderPosition * pitchRotation

	self.PitchModel:PivotTo(self.PitchModel:GetPivot():Lerp(finalPitchCFrame, CONFIG.TurnSpeed))
end

function TurretSystem:_SetupPrompt()
	if not self.Pivot then
		return
	end

	local prompt = self.Pivot:FindFirstChildOfClass("ProximityPrompt") or Instance.new("ProximityPrompt", self.Pivot)
	prompt.ObjectText = "Turret"
	prompt.ActionText = "Disable"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.RequiresLineOfSight = false
	prompt.HoldDuration = 1
	prompt.MaxActivationDistance = 10
	self.Prompt = prompt

	if self.OwnerPlayer then
		prompt:SetAttribute("Owner", self.OwnerPlayer.UserId)
	end

	local promptConn = prompt.Triggered:Connect(function(player)
		if player == self.OwnerPlayer then
			self.IsPoweredOn = not self.IsPoweredOn
			self.Target = nil 
			prompt.ActionText = self.IsPoweredOn and "Disable" or "Enable"
		end
	end)
	table.insert(self.Connections, promptConn)
end

function TurretSystem:_Start()
	local loopConn = RunService.Heartbeat:Connect(function(dt)
		if not self.IsActive then
			return
		end
		self:_Update(dt)
	end)
	table.insert(self.Connections, loopConn)
end

function TurretSystem:Cleanup()
	if not self.IsActive then
		return
	end
	self.IsActive = false

	for _, conn in ipairs(self.Connections) do
		if conn and typeof(conn) == "RBXScriptConnection" and conn.Connected then
			conn:Disconnect()
		end
	end
	table.clear(self.Connections)

	self.Target = nil
	self.Tycoon = nil
	self.RayParams = nil
end

return TurretSystem