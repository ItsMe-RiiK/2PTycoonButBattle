local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Folder = ServerScriptService:WaitForChild("CombatSystem")
local CombatUtils = require(Folder:WaitForChild("CombatUtils"))
local ItemBase = require(script.Parent)

local Shockmine = setmetatable({}, ItemBase)
Shockmine.__index = Shockmine

function Shockmine.new(model, ownerPlayer)
	local self = ItemBase.new(model, "Shockmine", ownerPlayer)
	setmetatable(self, Shockmine)

	self.Config = { 
		Duration = 5, 
		SlowSpeed = 4, 
		Lifetime = 120, 
		FinalTransparency = 0.5 
	}

	self:Setup()
	return self
end

function Shockmine:Setup()
	local hitboxPart = self.Model:FindFirstChild("Hitbox") or self.Model.PrimaryPart
	local effectPart = self.Model:FindFirstChild("Effect")
	local targetSize = Vector3.new(30, 30, 30) 

	if effectPart then
		targetSize = effectPart.Size 
		effectPart.Size = Vector3.new(0.1, 0.1, 0.1) 
		effectPart.Transparency = 1 
		effectPart.CanCollide = false
		effectPart.Anchored = true
	end

	local isActivated = false
	local function activateShock()
		if isActivated or not self.IsActive then
			return
		end
		isActivated = true

		local h = self.Model:FindFirstChild("Humanoid") or self.Model:FindFirstChild("Mechanism")
		if h then
			h.Health = 0
		end

		for _, v in pairs(self.Model:GetDescendants()) do
			if v:IsA("BasePart") and v ~= effectPart then
				v.Transparency = 1
				v.CanCollide = false
				v.CanQuery = false
				v.CanTouch = false
				for _, d in pairs(v:GetChildren()) do
					if d:IsA("Decal") or d:IsA("Texture") then
						d.Transparency = 1
					end
				end
			end
		end

		if effectPart then
			local sound = effectPart:FindFirstChildOfClass("Sound")
			if sound then
				sound:Play()
			end
			effectPart.Size = targetSize
			effectPart.Transparency = self.Config.FinalTransparency
		end

		local endTime = tick() + self.Config.Duration
		task.spawn(function()
			local activeDebuffs = {} 
			local params = OverlapParams.new()
			params.FilterDescendantsInstances = {self.Model}
			params.FilterType = Enum.RaycastFilterType.Exclude

			while tick() < endTime and effectPart and effectPart.Parent and self.IsActive do
				local partsInside = workspace:GetPartBoundsInRadius(effectPart.Position, targetSize.X / 2, params)
				local currentHumanoids = {}

				for _, part in ipairs(partsInside) do
					local char = part.Parent
					local hum = char:FindFirstChild("Humanoid")
					if hum and hum.Health > 0 then
						local charPlayer = Players:GetPlayerFromCharacter(char)
						if CombatUtils.canDamage(self.Owner, charPlayer) then
							currentHumanoids[hum] = true
						end
					end
				end

				for hum, _ in pairs(currentHumanoids) do
					if not activeDebuffs[hum] then
						activeDebuffs[hum] = hum.WalkSpeed
						if hum.WalkSpeed > self.Config.SlowSpeed then
							hum.WalkSpeed = self.Config.SlowSpeed
						end
					end
				end

				for hum, originalSpeed in pairs(activeDebuffs) do
					if not currentHumanoids[hum] or hum.Health <= 0 then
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
		end)

		task.delay(self.Config.Duration, function()
			self:Destroy()
		end)
	end

	for _, part in pairs(self.Model:GetDescendants()) do
		if part:IsA("BasePart") then
			part.Anchored = true
			if part == hitboxPart then
				part.Name = "Head"
				part.CanCollide = false
				part.CanQuery = true
				part.CanTouch = true
				CollectionService:AddTag(part, "Enemy")
				CollectionService:AddTag(part, "Target")
			elseif part ~= effectPart then
				part.CanCollide = false
				part.CanQuery = true
				CollectionService:AddTag(part, "Enemy")
			end

			if part ~= effectPart then
				table.insert(self.Connections, part.Touched:Connect(function(hit)
					if isActivated or not self.IsActive then
						return
					end

					if hit.Name == "Bullet" or hit:FindFirstChild("Projectile") then
						activateShock()
						return
					end

					local char = hit.Parent
					local hum = char:FindFirstChild("Humanoid")
					if hum and hum.Health > 0 then
						local p = Players:GetPlayerFromCharacter(char)
						if not CombatUtils.canDamage(self.Owner, p) then
							return
						end
						activateShock()
					end
				end))
			end
		end
	end

	local humanoid = Instance.new("Humanoid")
	humanoid.Name = "Mechanism"
	humanoid.MaxHealth = 100
	humanoid.Health = 100
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.Parent = self.Model

	table.insert(self.Connections, humanoid.HealthChanged:Connect(function(val)
		if val < 100 then
			activateShock()
		end
	end))

	CollectionService:AddTag(self.Model, "Enemy")

	task.delay(self.Config.Lifetime, function()
		if self.IsActive then
			self:Destroy()
		end
	end)
end

return Shockmine