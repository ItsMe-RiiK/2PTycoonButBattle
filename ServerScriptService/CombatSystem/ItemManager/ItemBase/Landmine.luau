local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Folder = ServerScriptService:WaitForChild("CombatSystem")
local CombatUtils = require(Folder:WaitForChild("CombatUtils"))

local ItemBase = require(script.Parent)

local Landmine = setmetatable({}, ItemBase)
Landmine.__index = Landmine

function Landmine.new(model, ownerPlayer)
	local self = ItemBase.new(model, "Landmine", ownerPlayer)
	setmetatable(self, Landmine)

	self.Config = { 
		Damage = 75, 
		Radius = 10, 
		Lifetime = 120 
	}

	self:Setup()
	return self
end

function Landmine:Setup()
	local hitboxPart = self.Model:FindFirstChild("Hitbox") or self.Model.PrimaryPart
	if not hitboxPart then
		for _, v in pairs(self.Model:GetChildren()) do
			if v:IsA("BasePart") then
				hitboxPart = v
				break
			end
		end
	end

	local isExploded = false
	local function detonate()
		if isExploded or not self.IsActive then
			return
		end
		isExploded = true

		local h = self.Model:FindFirstChild("Humanoid")
		if h then
			h.Health = 0
		end

		self:Explode(hitboxPart.Position, self.Config.Radius, self.Config.Damage, "Landmine")
	end

	local function removeUI(child)
		if child:IsA("BillboardGui") or child:IsA("SurfaceGui") or child:IsA("ScreenGui") then
			child:Destroy()
		end
	end
	table.insert(self.Connections, self.Model.ChildAdded:Connect(removeUI))
	if hitboxPart then
		table.insert(self.Connections, hitboxPart.ChildAdded:Connect(removeUI)) 
	end

	for _, part in pairs(self.Model:GetDescendants()) do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanQuery = true
			part.CanTouch = true

			if part == hitboxPart then
				part.CanCollide = false
				part.Name = "Head"
				CollectionService:AddTag(part, "Enemy")
				CollectionService:AddTag(part, "Target")
			else
				part.CanCollide = false
				CollectionService:AddTag(part, "Enemy")
			end

			table.insert(self.Connections, part.Touched:Connect(function(hit)
				if isExploded or not self.IsActive then
					return
				end

				if hit.Name == "Bullet" or hit:FindFirstChild("Projectile") or hit.Name == "Projectile" then
					detonate()
					return
				end

				local char = hit.Parent
				local hum = char:FindFirstChild("Humanoid")
				if hum and hum.Health > 0 then
					local charPlayer = Players:GetPlayerFromCharacter(char)
					if not CombatUtils.canDamage(self.Owner, charPlayer) then
						return
					end
					detonate()
				end
			end))
		end
	end

	CollectionService:AddTag(self.Model, "Enemy")

	local humanoid = Instance.new("Humanoid")
	humanoid.MaxHealth = 100
	humanoid.Health = 100
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None 
	humanoid.Parent = self.Model

	table.insert(self.Connections, humanoid.HealthChanged:Connect(function(newHealth)
		if newHealth < humanoid.MaxHealth then
			detonate()
		end
	end))

	task.delay(self.Config.Lifetime, function()
		if self.IsActive then
			self:Destroy()
		end
	end)
end

return Landmine