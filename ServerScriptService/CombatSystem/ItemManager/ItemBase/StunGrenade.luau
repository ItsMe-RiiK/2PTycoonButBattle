local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Folder = ServerScriptService:WaitForChild("CombatSystem")
local CombatUtils = require(Folder:WaitForChild("CombatUtils"))
local ItemBase = require(script.Parent)

local StunGrenade = setmetatable({}, ItemBase)
StunGrenade.__index = StunGrenade

function StunGrenade.new(model, ownerPlayer)
	local self = ItemBase.new(model, "StunGrenade", ownerPlayer)
	setmetatable(self, StunGrenade)

	self.Config = { 
		FuseTime = 3.5, 
		Duration = 5, 
		SlowSpeed = 4, 
		FinalTransparency = 0.5 
	}

	self:Setup()
	return self
end

function StunGrenade:Setup()
	local primaryPart = self.Model.PrimaryPart or self.Model:FindFirstChild("Handle")
	if not primaryPart then
		return
	end

	for _, part in pairs(self.Model:GetDescendants()) do
		if part:IsA("BasePart") then
			part.CanCollide = true
			part.Anchored = false
			part.CustomPhysicalProperties = PhysicalProperties.new(10, 0.3, 0.4, 1, 1)
		end
	end
	CollectionService:AddTag(self.Model, "Projectile")

	task.spawn(function()
		local lastSafePosition = primaryPart.Position
		local voidHeight = workspace.FallenPartsDestroyHeight + 20

		while self.IsActive and self.Model and self.Model.Parent do
			local currentPos = primaryPart.Position
			if currentPos.Y > voidHeight then
				lastSafePosition = currentPos
			else
				self.Model:SetPrimaryPartCFrame(CFrame.new(lastSafePosition))
				for _, p in pairs(self.Model:GetDescendants()) do
					if p:IsA("BasePart") then
						p.Anchored = true
						p.AssemblyLinearVelocity = Vector3.zero 
					end
				end
				break
			end
			task.wait(0.1)
		end
	end)

	task.delay(self.Config.FuseTime, function()
		if not self.IsActive or not self.Model or not self.Model.Parent then
			return
		end

		local grenadePos = primaryPart.Position
		local shockTemplate = ReplicatedStorage:WaitForChild("Items"):FindFirstChild("Shock")

		if not shockTemplate then
			self:Destroy()
			return 
		end

		local visualShock = shockTemplate:Clone()
		visualShock.CFrame = CFrame.new(grenadePos)
		visualShock.Anchored = true
		visualShock.CanCollide = false
		visualShock.Parent = workspace

		local targetSize = visualShock.Size
		visualShock.Transparency = self.Config.FinalTransparency

		local sound = Instance.new("Sound")
		sound.SoundId = "rbxassetid://112284992454689"
		sound.Parent = visualShock
		sound:Play()

		if self.Model then
			self.Model:Destroy()
		end

		local endTime = tick() + self.Config.Duration

		task.spawn(function()
			local activeDebuffs = {} 
			local params = OverlapParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = {visualShock}

			while tick() < endTime and visualShock.Parent and self.IsActive do
				local partsInside = workspace:GetPartBoundsInRadius(visualShock.Position, targetSize.X / 2, params)
				local currentHumanoidsInside = {}

				for _, part in ipairs(partsInside) do
					local char = part.Parent
					local hum = char:FindFirstChild("Humanoid")
					if hum and hum.Health > 0 then
						local targetPlayer = Players:GetPlayerFromCharacter(char)

						if CombatUtils.canDamage(self.Owner, targetPlayer) then
							currentHumanoidsInside[hum] = true
						end
					end
				end

				for hum, _ in pairs(currentHumanoidsInside) do
					if not activeDebuffs[hum] then
						activeDebuffs[hum] = hum.WalkSpeed
						if hum.WalkSpeed > self.Config.SlowSpeed then
							hum.WalkSpeed = self.Config.SlowSpeed
						end
					end
				end

				for hum, originalSpeed in pairs(activeDebuffs) do
					if not currentHumanoidsInside[hum] or hum.Health <= 0 then
						hum.WalkSpeed = originalSpeed
						activeDebuffs[hum] = nil
					end
				end

				task.wait(0.2) 
			end

			for hum, originalSpeed in pairs(activeDebuffs) do
				if hum.Health > 0 then
					hum.WalkSpeed = originalSpeed
				end
			end

			if visualShock then
				visualShock:Destroy()
			end
			self:Destroy()
		end)
	end)
end

return StunGrenade