local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modules = ReplicatedStorage:WaitForChild("Modules")

local AutoCollect = {}
AutoCollect.__index = AutoCollect

function AutoCollect.new(model)
	local self = setmetatable({}, AutoCollect)
	self.Model = model
	self.Tycoon = nil
	self.IsActive = false
	self.Connections = {}
	self.Slot = 1

	self:Init()

	return self
end

function AutoCollect:Init()
	if self.IsActive then
		return
	end

	local purchasedFolder = self.Model.Parent
	if not purchasedFolder or purchasedFolder.Name ~= "PurchasedObjects" then
		return 
	end

	local tycoon = purchasedFolder.Parent
	if not tycoon or not tycoon:FindFirstChild("Owner1") then
		return 
	end

	self.Tycoon = tycoon
	self.IsActive = true

	if string.sub(self.Model.Name, -2) == "P2" then
		self.Slot = 2
	else
		self.Slot = 1
	end

	self.Tycoon:SetAttribute("AutoCollectActive" .. self.Slot, true)

	local destroyConn
	destroyConn = self.Model.AncestryChanged:Connect(function(_, parent)
		if not parent or not self.Model:IsDescendantOf(workspace) then
			self:Cleanup()
		end
	end)

	table.insert(self.Connections, destroyConn)
end

function AutoCollect:Cleanup()
	if not self.IsActive then
		return
	end
	self.IsActive = false

	if self.Tycoon then
		self.Tycoon:SetAttribute("AutoCollectActive" .. self.Slot, false)
	end

	for _, conn in ipairs(self.Connections) do
		if conn and typeof(conn) == "RBXScriptConnection" and conn.Connected then
			conn:Disconnect()
		end
	end

	table.clear(self.Connections)
end

return AutoCollect