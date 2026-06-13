local Conveyor = {}
Conveyor.__index = Conveyor

function Conveyor.new(model)
	local self = setmetatable({}, Conveyor)
	self.Model = model

	self.Speed = model:GetAttribute("Speed") or 10
	self.IsUpgraded = false
	self.IsActive = true
	self.Connections = {}
	self.Belts = {}

	self:_FindBelts()

	if #self.Belts == 0 then
		return self
	end

	local purchasedFolder = self.Model.Parent
	if not purchasedFolder or purchasedFolder.Name ~= "PurchasedObjects" then
		return self
	end

	local tycoon = purchasedFolder.Parent
	if not tycoon then
		return self
	end

	self.Tycoon = tycoon
	self.PurchasedFolder = purchasedFolder

	self:_StartMoving()
	self:_StartVisuals()
	self:_ListenForUpgrade()

	local destroyConn
	destroyConn = self.Model.AncestryChanged:Connect(function(_, parent)
		if not parent or not self.Model:IsDescendantOf(workspace) then
			self:Cleanup()
		end
	end)
	table.insert(self.Connections, destroyConn)

	return self
end

function Conveyor:_FindBelts()
	for _, child in ipairs(self.Model:GetChildren()) do
		if child:IsA("BasePart") and string.match(child.Name, "Belt") then
			table.insert(self.Belts, child)
		end
	end
end

function Conveyor:_StartMoving()
	for _, beltPart in ipairs(self.Belts) do
		beltPart.Anchored = true
		beltPart.AssemblyLinearVelocity = beltPart.CFrame.LookVector * self.Speed
	end
end

function Conveyor:_StartVisuals()
	for _, beltPart in ipairs(self.Belts) do
		if not self.IsUpgraded then
			beltPart.BrickColor = BrickColor.new("Black")

			local beam = beltPart:FindFirstChildWhichIsA("Beam")
			if beam then
				beam.TextureSpeed = 2 
				beam.Color = ColorSequence.new(Color3.fromRGB(0, 0, 0))
			end
		end
	end
end

function Conveyor:_CheckUpgrade()
	if self.IsUpgraded or not self.IsActive then
		return
	end

	local hasUpgrade = false

	if self.Tycoon:GetAttribute("ConveyorUpgraded") == true then
		hasUpgrade = true
	end

	if self.PurchasedFolder then
		local myName = self.Model.Name -- Contoh: Conveyor1_P1
		local target1 = "Upgrade" .. myName 
		local target2 = myName .. "Upgrade"

		if self.PurchasedFolder:FindFirstChild(target1) or self.PurchasedFolder:FindFirstChild(target2) then
			hasUpgrade = true
		end
	end

	if hasUpgrade then
		self:_ApplyUpgrade()
	end
end

function Conveyor:_ListenForUpgrade()
	self:_CheckUpgrade()

	if self.PurchasedFolder then
		local upgradeConn = self.PurchasedFolder.ChildAdded:Connect(function()
			self:_CheckUpgrade()
		end)
		table.insert(self.Connections, upgradeConn)
	end

	local attrConn = self.Tycoon:GetAttributeChangedSignal("ConveyorUpgraded"):Connect(function()
		self:_CheckUpgrade()
	end)
	table.insert(self.Connections, attrConn)
end

function Conveyor:_ApplyUpgrade()
	if self.IsUpgraded then
		return
	end

	self.IsUpgraded = true
	self.Speed = 12 
	self:_StartMoving()

	for _, beltPart in ipairs(self.Belts) do
		beltPart.BrickColor = BrickColor.new("Really black")

		local beam = beltPart:FindFirstChildWhichIsA("Beam")
		if beam then
			beam.TextureSpeed = 2.5
			beam.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255))
		end
	end
end


function Conveyor:Cleanup()
	if not self.IsActive then
		return
	end
	self.IsActive = false

	for _, conn in ipairs(self.Connections) do
		if conn and typeof(conn) == "RBXScriptConnection" and conn.Connected then
			conn:Disconnect()
		end
	end
	table.clear(self.Connections)

	self.Belts = nil
	self.Tycoon = nil
	self.PurchasedFolder = nil
end

return Conveyor