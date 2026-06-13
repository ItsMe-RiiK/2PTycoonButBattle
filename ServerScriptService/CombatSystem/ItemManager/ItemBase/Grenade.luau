local ItemBase = require(script.Parent)

local Grenade = setmetatable({}, ItemBase)
Grenade.__index = Grenade

function Grenade.new(model, ownerPlayer)
	local self = ItemBase.new(model, "Grenade", ownerPlayer)
	setmetatable(self, Grenade)

	self.Config = { 
		Damage = 50, 
		Radius = 15, 
		Time = 3.5 
	}

	self:Setup()
	return self
end

function Grenade:Setup()
	local primaryPart = self.Model.PrimaryPart
	if not primaryPart then
		return
	end

	for _, part in pairs(self.Model:GetDescendants()) do
		if part:IsA("BasePart") then
			part.Anchored = false
			part.CanCollide = true
			part.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.3, 0.5) 
		end
	end

	task.spawn(function()
		local countdownSound = self.Model:FindFirstChild("Countdown", true)
		if countdownSound then
			countdownSound.Parent = primaryPart 
			countdownSound.RollOffMaxDistance = 150
			countdownSound.RollOffMode = Enum.RollOffMode.InverseTapered

			local currentDelay = 0.8
			while self.IsActive and self.Model.Parent do
				countdownSound:Play()
				task.wait(currentDelay)
				currentDelay = math.clamp(currentDelay * 0.65, 0.05, 1.0)
			end
		end
	end)

	task.delay(self.Config.Time, function()
		if not self.IsActive or not self.Model or not self.Model.Parent then
			return
		end

		self:Explode(primaryPart.Position, self.Config.Radius, self.Config.Damage, "Grenade")
	end)
end

return Grenade