local CollectionService = game:GetService("CollectionService")

local WallSystem = {}
WallSystem.__index = WallSystem

function WallSystem.new(model)
	local self = setmetatable({}, WallSystem)
	self.Model = model

	self.IsActive = true
	self.Connections = {}
	self.ColorParts = {}
	self.Tycoon = nil

	if not model:IsDescendantOf(workspace) then
		return self
	end

	self:_Init()

	local destroyConn
	destroyConn = self.Model.AncestryChanged:Connect(function(_, parent)
		if not parent or not self.Model:IsDescendantOf(workspace) then
			self:Cleanup()
		end
	end)
	table.insert(self.Connections, destroyConn)

	return self
end

function WallSystem:_Init()
	local parentFolder = self.Model.Parent
	if not parentFolder then
		return
	end

	if parentFolder.Name ~= "PurchasedObjects" then
		return
	end

	local tycoon = parentFolder.Parent
	if not tycoon then
		return
	end

	self.Tycoon = tycoon
	self.Owner1Val = self.Tycoon:FindFirstChild("Owner1") or self.Tycoon:WaitForChild("Owner1", 5)
	self.Owner2Val = self.Tycoon:FindFirstChild("Owner2") or self.Tycoon:WaitForChild("Owner2", 5)

	for _, part in ipairs(self.Model:GetDescendants()) do
		if part:IsA("BasePart") then
			if part.Name == "Colorized" or CollectionService:HasTag(part, "Colorized") then
				table.insert(self.ColorParts, part)
			end
		end
	end

	self:_ApplyColor()

	if self.Owner1Val then
		local conn1 = self.Owner1Val:GetPropertyChangedSignal("Value"):Connect(function()
			self:_ApplyColor()
		end)
		table.insert(self.Connections, conn1)
	end

	if self.Owner2Val then
		local conn2 = self.Owner2Val:GetPropertyChangedSignal("Value"):Connect(function()
			self:_ApplyColor()
		end)
		table.insert(self.Connections, conn2)
	end
end

function WallSystem:_ApplyColor()
	if not self.IsActive or #self.ColorParts == 0 then
		return
	end

	local owner = nil
	if self.Owner1Val and self.Owner1Val.Value then
		owner = self.Owner1Val.Value
	elseif self.Owner2Val and self.Owner2Val.Value then
		owner = self.Owner2Val.Value
	end

	if not owner then
		return
	end

	local teamColor = owner.TeamColor.Color

	for _, part in ipairs(self.ColorParts) do
		part.Color = teamColor
	end
end

function WallSystem:Cleanup()
	self.IsActive = false
	for _, conn in ipairs(self.Connections) do
		if conn and typeof(conn) == "RBXScriptConnection" and conn.Connected then
			conn:Disconnect()
		end
	end
	table.clear(self.Connections)

	self.ColorParts = nil
	self.Tycoon = nil
	self.Owner1Val = nil
	self.Owner2Val = nil
end

return WallSystem