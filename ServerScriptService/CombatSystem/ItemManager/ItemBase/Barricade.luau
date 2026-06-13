local ItemBase = require(script.Parent)

local Barricade = setmetatable({}, ItemBase)
Barricade.__index = Barricade

function Barricade.new(model, ownerPlayer)
	local self = ItemBase.new(model, "Barricade", ownerPlayer)
	setmetatable(self, Barricade)

	self.Config = { 
		Lifetime = 30 
	}

	self:Setup()
	return self
end

function Barricade:Setup()
	if not self.Model then
		return
	end

	for _, part in pairs(self.Model:GetDescendants()) do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = true 
		end
	end

	local sound = self.Model:FindFirstChild("Place", true)
	if sound then
		sound:Play()
	end

	task.delay(self.Config.Lifetime, function()
		self:Destroy()
	end)
end

return Barricade