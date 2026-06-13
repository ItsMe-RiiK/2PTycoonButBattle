local CollectionService = game:GetService("CollectionService")

local ItemBase = require(script.Parent)

local SmokeGrenade = setmetatable({}, ItemBase)
SmokeGrenade.__index = SmokeGrenade

function SmokeGrenade.new(model, ownerPlayer)
	local self = ItemBase.new(model, "SmokeGrenade", ownerPlayer)
	setmetatable(self, SmokeGrenade)

	self.Config = { 
		Delay = 1.5, 
		Duration = 14, 
		FadeTime = 10,
		Size = 30 
	}

	self:Setup()
	return self
end

function SmokeGrenade:Setup()
	local primaryPart = self.Model.PrimaryPart or self.Model:FindFirstChild("Handle")
	if not primaryPart then
		return
	end

	for _, part in pairs(self.Model:GetDescendants()) do
		if part:IsA("BasePart") then
			part.CanCollide = true
			part.Anchored = false
			part.CustomPhysicalProperties = PhysicalProperties.new(1, 0.5, 0.1, 1, 1) 
		end
	end
	CollectionService:AddTag(self.Model, "Projectile")

	task.delay(self.Config.Delay, function()
		if not self.IsActive or not self.Model or not self.Model.Parent then
			return
		end

		local sound = Instance.new("Sound")
		sound.SoundId = "rbxassetid://4962360929"
		sound.Parent = primaryPart
		sound:Play()

		local att = Instance.new("Attachment")
		att.Parent = primaryPart

		local emitter = Instance.new("ParticleEmitter")
		emitter.Parent = att
		emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
		emitter.LightInfluence = 0.5
		emitter.ZOffset = 1 
		emitter.Rate = 150 
		emitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 2), 
			NumberSequenceKeypoint.new(1, self.Config.Size)
		})
		emitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.7), 
			NumberSequenceKeypoint.new(0.2, 0.2), 
			NumberSequenceKeypoint.new(1, 1)
		})
		emitter.SpreadAngle = Vector2.new(180, 180) 
		emitter.Speed = NumberRange.new(1, 6) 
		emitter.Drag = 1 
		emitter.Acceleration = Vector3.new(0, 2, 0) 
		emitter.LockedToPart = false 

		task.delay(self.Config.Duration, function()
			if self.IsActive and self.Model and self.Model.Parent then
				emitter.Enabled = false
				if sound then
					sound:Stop()
				end
			end
		end)

		task.delay(self.Config.Duration + self.Config.FadeTime, function()
			self:Destroy()
		end)
	end)
end

return SmokeGrenade