local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Folder = ServerScriptService:WaitForChild("CombatSystem")
local CombatUtils = require(Folder:WaitForChild("CombatUtils"))
local ItemBase = require(script.Parent)

local StickGrenade = setmetatable({}, ItemBase)
StickGrenade.__index = StickGrenade

function StickGrenade.new(model, ownerPlayer)
	local self = ItemBase.new(model, "StickGrenade", ownerPlayer)
	setmetatable(self, StickGrenade)

	self.Config = { 
		Damage = 50, 
		Radius = 12, 
		Time = 3.5 
	}

	self:Setup()
	return self
end

function StickGrenade:Setup()
	local primaryPart = self.Model.PrimaryPart or self.Model:FindFirstChild("Handle")
	if not primaryPart then
		return
	end

	local isStuck = false

	for _, part in pairs(self.Model:GetDescendants()) do
		if part:IsA("BasePart") then
			part.CanCollide = true
			part.Anchored = false
			part.CustomPhysicalProperties = PhysicalProperties.new(2, 0.5, 0, 1, 1)
		end
	end
	CollectionService:AddTag(self.Model, "Projectile")

	task.spawn(function()
		local countdownSound = self.Model:FindFirstChild("Countdown", true)
		if countdownSound then
			countdownSound.Parent = primaryPart 
			local currentDelay = 0.8
			while self.IsActive and self.Model.Parent do
				countdownSound:Play()
				task.wait(currentDelay)
				currentDelay = math.clamp(currentDelay * 0.65, 0.05, 1.0)
			end
		end
	end)

	local touchConn
	touchConn = primaryPart.Touched:Connect(function(hit)
		if isStuck or not self.IsActive then
			return
		end

		if hit.Transparency == 1 and hit.CanCollide == false then
			return
		end

		local char = hit.Parent
		local player = Players:GetPlayerFromCharacter(char)

		if player then
			if not CombatUtils.canDamage(self.Owner, player) then
				return
			end
		end

		isStuck = true

		primaryPart.CanCollide = false
		primaryPart.Massless = true
		primaryPart.AssemblyLinearVelocity = Vector3.zero
		primaryPart.AssemblyAngularVelocity = Vector3.zero

		local weld = Instance.new("WeldConstraint")
		weld.Part0 = primaryPart
		weld.Part1 = hit
		weld.Parent = primaryPart

		if touchConn then
			touchConn:Disconnect()
		end
	end)

	table.insert(self.Connections, touchConn)

	task.delay(self.Config.Time, function()
		if not self.IsActive or not self.Model or not self.Model.Parent then
			return
		end

		self:Explode(primaryPart.Position, self.Config.Radius, self.Config.Damage, "Grenade")
	end)
end

return StickGrenade