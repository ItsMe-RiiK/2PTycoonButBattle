local ForceField = {}
ForceField.__index = ForceField

function ForceField.new(player, character, config)
	local self = setmetatable({}, ForceField)
	self.Player = player
	self.Character = character
	self.Config = config
	self.IsActive = false
	self.RootPart = character:WaitForChild("HumanoidRootPart",5)
	self.Humanoid = character:WaitForChild("Humanoid",5)	
	self.Connections = {}
	self.VisualFF = nil
	self.StartPosition = nil
	return self
end

function ForceField:Activate()
	if self.IsActive then
		return 
	end

	if not self.RootPart or not self.Humanoid or not self.Character.Parent then
		return
	end

	self.IsActive = true
	task.wait(0.1)
	if not self.RootPart or not self.Character.Parent then
		return
	end

	self.VisualFF = Instance.new("ForceField")
	self.VisualFF.Visible = true
	self.VisualFF.Parent = self.Character
	self.StartPosition = self.RootPart.Position

	task.delay(self.Config.Duration, function()
		if self.IsActive then
			self:Destroy()
		end
	end)

	self:_StartDistanceCheck()

	local deathConn = self.Humanoid.Died:Connect(function()
		self:Destroy()
	end)

	table.insert(self.Connections, deathConn)
end

function ForceField:_StartDistanceCheck()
	task.spawn(function()

		while self.IsActive do
			if not self.Character or not self.Character.Parent or not self.RootPart then
				self:Destroy()
				break
			end

			local dist = (self.RootPart.Position - self.StartPosition).Magnitude
			if dist >= self.Config.MaxDistance then
				self:Destroy()
				break
			end

			task.wait(0.25) 
		end
	end)
end

function ForceField:Destroy(reason)
	if not self.IsActive then
		return
	end
	self.IsActive = false

	if self.VisualFF then
		self.VisualFF:Destroy()
		self.VisualFF = nil
	end

	for _, conn in ipairs(self.Connections) do
		conn:Disconnect()
	end
	self.Connections = {}
end
return ForceField