local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundFolder = ReplicatedStorage:FindFirstChild("Sounds")
local AnchoredSound = SoundFolder and SoundFolder:FindFirstChild("Other") and SoundFolder.Other:FindFirstChild("Anchored")

local AntiFly = {}
AntiFly.__index = AntiFly

function AntiFly.new(player)
	local self = setmetatable({}, AntiFly)
	self.Player = player
	self.Suspicion = 0
	self.HoverSuspicion = 0 
	self.IsPunished = false
	self.PunishTimer = 0

	self.HasLanded = false
	self.AirTimeSinceSpawn = 0 

	self.MaxAirY = nil 
	self.LastPos = nil
	self.LastTime = os.clock()

	self.CurrentChar = nil
	self.RayParams = nil
	return self
end

function AntiFly:Update(dt_ignored, char, hum, root)
	if self.IsPunished then
		self:PunishUpdate(os.clock() - self.LastTime, root)
		self.LastTime = os.clock()
		return
	end

	if char:GetAttribute("AdminFly") or
		char:GetAttribute("IsTeleporting") or
		char:GetAttribute("AdminSpeed") or
		char:GetAttribute("AdminTeleport") or
		char:GetAttribute("IsNoclip") or
		self:ResetFlightData(root) then
		return 
	end

	local currentPos = root.Position
	local currentTime = os.clock()

	if not self.LastPos then
		self:ResetFlightData(root)
		return
	end

	local timePassed = currentTime - self.LastTime
	if timePassed < 0.1 then
		return
	end
	local actualVelocityY = (currentPos.Y - self.LastPos.Y) / timePassed

	if not self.HasLanded then
		if hum.FloorMaterial ~= Enum.Material.Air then
			self.HasLanded = true
		else
			self.AirTimeSinceSpawn = self.AirTimeSinceSpawn + timePassed
			if self.AirTimeSinceSpawn > 5 then
				self.HasLanded = true
			else
				self:ResetFlightData(root)
				return 
			end
		end
	end

	if self.CurrentChar ~= char then
		task.synchronize()
		self.CurrentChar = char
		self.RayParams = RaycastParams.new()
		self.RayParams.FilterType = Enum.RaycastFilterType.Exclude
		self.RayParams.FilterDescendantsInstances = {char}
		task.desynchronize()

		self.IsPunished = false
		self.PunishTimer = 0
		self.HasLanded = false
		self.AirTimeSinceSpawn = 0
		self:ResetFlightData(root)
		return
	end

	local isPhysicallyClimbing = false
	if hum:GetState() == Enum.HumanoidStateType.Climbing then
		local checkDirections = {
			root.CFrame.LookVector,
			-root.CFrame.LookVector,
			root.CFrame.RightVector,
			-root.CFrame.RightVector
		}

		for _, dir in ipairs(checkDirections) do
			local hit = workspace:Raycast(root.Position, dir * 3.5, self.RayParams)
			if hit and hit.Instance.CanCollide then
				isPhysicallyClimbing = true
				break
			end
		end
	end

	if isPhysicallyClimbing then
		self:ResetFlightData(root)
		return
	end

	local offsets = {
		Vector3.new(0, 0, 0),
		root.CFrame.LookVector * 1.2,
		root.CFrame.LookVector * -1.2,
		root.CFrame.RightVector * 1.2,
		root.CFrame.RightVector * -1.2
	}

	local minRayDistance = 999
	local isGrounded = false

	local minRayDistance = 999
	local isGrounded = false

	for _, offset in ipairs(offsets) do
		local startPos = root.Position + offset
		local hit = workspace:Raycast(startPos, Vector3.new(0, -12, 0), self.RayParams)

		if hit then
			if hit.Instance.CanCollide then
				if hit.Distance < minRayDistance then
					minRayDistance = hit.Distance
				end
				if hit.Distance < 6 then
					isGrounded = true
				end
			end
		end
	end

	if isGrounded then
		local isSkimming = false
		if hum.FloorMaterial == Enum.Material.Air then
			isSkimming = true
		end

		if minRayDistance > 4.5 then
			isSkimming = true
		end

		if isSkimming and math.abs(actualVelocityY) < 2 then
			self.HoverSuspicion = self.HoverSuspicion + timePassed
			if self.HoverSuspicion > 2.5 then
				self:PunishPlayer(root, char)
			end
		else
			self.HoverSuspicion = math.max(0, self.HoverSuspicion - (timePassed * 4))
			self.Suspicion = 0
			self.MaxAirY = nil
		end
	else
		self.HoverSuspicion = 0 

		if not self.MaxAirY then
			self.MaxAirY = currentPos.Y
		else
			if currentPos.Y > self.MaxAirY then
				self.MaxAirY = currentPos.Y
			end
		end

		local dropFromPeak = self.MaxAirY - currentPos.Y

		if dropFromPeak < 10 then
			self.Suspicion = self.Suspicion + timePassed
			if self.Suspicion > 3.0 then
				self:PunishPlayer(root, char)
			end
		else
			self.Suspicion = math.max(0, self.Suspicion - (timePassed * 2))
		end
	end

	self.LastPos = currentPos
	self.LastTime = currentTime
end

function AntiFly:ResetFlightData(root)
	self.Suspicion = 0
	self.HoverSuspicion = 0
	self.MaxAirY = nil
	self.LastPos = root.Position
	self.LastTime = os.clock()
end

function AntiFly:PunishUpdate(dt, root)
	self.PunishTimer = self.PunishTimer - dt

	if root and not root.Anchored then
		task.synchronize()
		root.Anchored = true 
		root.AssemblyLinearVelocity = Vector3.zero
		task.desynchronize()
	end

	if self.PunishTimer <= 0 then
		self.IsPunished = false
		if root then
			task.synchronize()
			root.Anchored = false 
			task.desynchronize()
		end
		self.Suspicion = 0
		self.HoverSuspicion = 0
	end
end

function AntiFly:PunishPlayer(root, char)
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -5000, 0), self.RayParams)

	local targetCFrame = nil
	if hit then
		local groundPos = hit.Position + Vector3.new(0, 3, 0)
		targetCFrame = CFrame.new(groundPos, groundPos + root.CFrame.LookVector)
	end

	self.IsPunished = true
	self.PunishTimer = 10

	task.synchronize()

	if targetCFrame then
		root.CFrame = targetCFrame
	end

	root.Anchored = true
	root.AssemblyLinearVelocity = Vector3.zero

	if AnchoredSound then
		local sfx = AnchoredSound:Clone()
		sfx.Parent = root
		sfx:Play()
		Debris:AddItem(sfx, 2) 
	end
	
	local Remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local ACRemote = Remotes and Remotes:FindFirstChild("AC")
	if ACRemote then
		ACRemote:FireClient(self.Player, self.PunishTimer)
	end
	
	task.desynchronize()
end

function AntiFly:Destroy()
	self.Player = nil
	self.CurrentChar = nil
	self.RayParams = nil
end

return AntiFly