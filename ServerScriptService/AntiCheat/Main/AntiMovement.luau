local AntiMovement = {}
AntiMovement.__index = AntiMovement

local TELEPORT_THRESHOLD = 75
local MAX_ALLOWED_EXTRA_SPEED = 10
local MAX_STRIKES = 3

function AntiMovement.new(player)
	local self = setmetatable({}, AntiMovement)
	self.Player = player
	self.SafePos = nil
	self.LastPos = nil
	self.LastTime = os.clock()
	self.Strikes = 0
	self.CurrentChar = nil
	return self
end

function AntiMovement:Update(dt_ignored, char, hum, root)
	if self.CurrentChar ~= char then
		self.CurrentChar = char
		self.SafePos = root.Position
		self.LastPos = root.Position
		self.LastTime = os.clock()
		self.Strikes = 0
		return
	end

	if hum.Health <= 0 then
		return
	end

	if char:GetAttribute("AdminSpeed") or
		char:GetAttribute("CoilSpeed") or
		char:GetAttribute("AdminFly") or
		char:GetAttribute("AdminTeleport") or
		char:GetAttribute("IsTeleporting") or
		char:GetAttribute("IsNoclip") or
		char:GetAttribute("AirCannonHit") then

		self.SafePos = root.Position
		self.LastPos = root.Position
		self.LastTime = os.clock()
		self.Strikes = 0
		return 
	end

	local currentPos = root.Position
	local currentTime = os.clock()

	if not self.LastPos or not self.SafePos then
		self.LastPos = currentPos
		self.SafePos = currentPos
		self.LastTime = currentTime
		return
	end

	local timePassed = currentTime - self.LastTime

	if timePassed < 0.1 then
		return
	end

	local dx = currentPos.X - self.LastPos.X
	local dz = currentPos.Z - self.LastPos.Z
	local distance = math.sqrt(dx*dx + dz*dz)

	local actualSpeed = distance / timePassed

	local maxSpeed = hum.WalkSpeed + MAX_ALLOWED_EXTRA_SPEED

	if distance > TELEPORT_THRESHOLD then
		task.synchronize()
		root.CFrame = CFrame.new(self.SafePos)
		root.AssemblyLinearVelocity = Vector3.zero

		task.desynchronize()

		self.LastPos = self.SafePos
		self.LastTime = currentTime
		self.Strikes = 0

	elseif actualSpeed > maxSpeed then
		self.Strikes = self.Strikes + 1

		if self.Strikes >= MAX_STRIKES then
			task.synchronize()
			root.CFrame = CFrame.new(self.SafePos)
			root.AssemblyLinearVelocity = Vector3.zero

			task.desynchronize()

			self.Strikes = 0
			self.LastPos = self.SafePos
			self.LastTime = currentTime
		else
			self.LastPos = currentPos
			self.LastTime = currentTime
		end
	else
		self.Strikes = math.max(0, self.Strikes - 1)

		self.SafePos = currentPos 
		self.LastPos = currentPos
		self.LastTime = currentTime
	end
end

function AntiMovement:Destroy()
	self.Player = nil
	self.CurrentChar = nil
	self.LastPos = nil
	self.SafePos = nil
end

return AntiMovement