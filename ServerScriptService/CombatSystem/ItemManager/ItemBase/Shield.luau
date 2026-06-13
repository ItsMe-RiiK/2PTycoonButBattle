local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local ItemBase = require(script.Parent)

local Shield = setmetatable({}, ItemBase)
Shield.__index = Shield

function Shield.new(model, ownerPlayer)
	local self = ItemBase.new(model, "Shield", ownerPlayer)
	setmetatable(self, Shield)

	self.Config = { 
		Lifetime = 30,
		TargetColor = Color3.fromRGB(255, 0, 0)
	}

	self:Setup()
	return self
end

function Shield:Setup()
	if not self.Model then
		return
	end
	
	local targetParts = {} 
	local hitbox = self.Model:FindFirstChild("Hitbox")

	for _, name in ipairs({"Shield1", "Shield2"}) do
		local p = self.Model:FindFirstChild(name)
		if p and p:IsA("BasePart") then
			table.insert(targetParts, {
				Part = p,
				OriginalTransparency = p.Transparency,
				OriginalColor = p.Color
			})
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = true
			p.Transparency = 1 
		end
	end

	if hitbox and hitbox:IsA("BasePart") then
		hitbox.Anchored = true
		hitbox.CanCollide = false
		hitbox.CanQuery = true
		hitbox.Transparency = 1 
	end

	local sound = self.Model:FindFirstChild("Place", true)
	if sound then
		sound:Play()
	end

	for _, data in ipairs(targetParts) do
		local fadeInInfo = TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(data.Part, fadeInInfo, {Transparency = data.OriginalTransparency}):Play()
	end

	local startTime = os.clock()
	local duration = self.Config.Lifetime
	local targetColor = self.Config.TargetColor

	local colorConn
	colorConn = RunService.Heartbeat:Connect(function()
		if not self.IsActive or not self.Model or not self.Model.Parent then
			if colorConn then
				colorConn:Disconnect()
			end
			return
		end

		local elapsed = os.clock() - startTime
		local ratio = math.clamp(elapsed / duration, 0, 1) 

		for _, data in ipairs(targetParts) do
			local newColor = data.OriginalColor:Lerp(targetColor, ratio)
			data.Part.Color = newColor
		end

		if ratio >= 1 then
			colorConn:Disconnect()
		end
	end)

	table.insert(self.Connections, colorConn)

	task.delay(duration, function()
		if not self.IsActive or not self.Model or not self.Model.Parent then
			return
		end

		if hitbox then
			hitbox.CanQuery = false
		end
		for _, data in ipairs(targetParts) do
			data.Part.CanQuery = false
		end

		local fadeOutInfo = TweenInfo.new(0.25, Enum.EasingStyle.Linear)
		for _, data in ipairs(targetParts) do
			TweenService:Create(data.Part, fadeOutInfo, {Transparency = 1}):Play()
		end

		task.delay(0.25, function()
			if self.IsActive then
				self:Destroy()
			end
		end)
	end)
end

return Shield