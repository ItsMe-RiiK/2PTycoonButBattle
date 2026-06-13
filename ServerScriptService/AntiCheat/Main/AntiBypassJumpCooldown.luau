local AntiJump = {}
AntiJump.__index = AntiJump

local MAX_JUMPS = 5 
local REGEN_DELAY = 1.5
local REGEN_SPEED = 0.25

function AntiJump.new(player)
	local self = setmetatable({}, AntiJump)
	self.Player = player

	self.CurrentJumps = MAX_JUMPS
	self.LastJumpTime = 0
	self.RegenTimer = 0
	self.WasInAir = false
	self.CurrentChar = nil
	return self
end

function AntiJump:Update(dt, char, hum, root)
	if self.CurrentChar ~= char then
		self.CurrentChar = char
		self.CurrentJumps = MAX_JUMPS
		self.WasInAir = false
	end
	if char:GetAttribute("GravityJump") or
		char:GetAttribute("IsRespawning") or
		char:GetAttribute("AdminSpeed") or
		char:GetAttribute("AdminFly") or
		char:GetAttribute("IsNoclip") then
		self.CurrentJumps = MAX_JUMPS
		return
	end

	local inAir = (hum.FloorMaterial == Enum.Material.Air)
	local velY = root.AssemblyLinearVelocity.Y

	if inAir and not self.WasInAir and velY > 10 then
		self.LastJumpTime = os.clock()
		self.CurrentJumps = self.CurrentJumps - 1
		self.RegenTimer = 0

		if self.CurrentJumps < 0 then
			local dropVelocity = Vector3.new(root.AssemblyLinearVelocity.X, -50, root.AssemblyLinearVelocity.Z)

			task.synchronize()
			root.AssemblyLinearVelocity = dropVelocity
			task.desynchronize()

			self.CurrentJumps = 0
		end
	end

	if os.clock() - self.LastJumpTime > REGEN_DELAY then
		if self.CurrentJumps < MAX_JUMPS then
			self.RegenTimer = self.RegenTimer + dt

			if self.RegenTimer >= REGEN_SPEED then
				self.CurrentJumps = math.min(MAX_JUMPS, self.CurrentJumps + 1)
				self.RegenTimer = self.RegenTimer - REGEN_SPEED
			end
		end
	end

	self.WasInAir = inAir
end

function AntiJump:Destroy()
	self.Player = nil
	self.CurrentChar = nil
end

return AntiJump