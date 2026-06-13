local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")

local Upgrader = {}
Upgrader.__index = Upgrader

function Upgrader.new(model)
	local self = setmetatable({}, Upgrader)

	self.Model = model
	self.IsActive = true
	self.Connections = {}

	self.TouchPart = model:WaitForChild("Touch", 5)
	self.Multiplier = tonumber(model:GetAttribute("Upgrade")) or 1

	if not self.TouchPart then
		return self
	end

	self.ID = HttpService:GenerateGUID(false)

	local purchasedFolder = self.Model.Parent
	if not purchasedFolder or purchasedFolder.Name ~= "PurchasedObjects" then
		return self
	end

	local tycoon = purchasedFolder.Parent
	if not tycoon then
		return self
	end
	self.Tycoon = tycoon

	self.Slot = (string.sub(self.Model.Name, -2) == "P2") and 2 or 1
	self.OwnerVal = self.Tycoon:WaitForChild("Owner" .. self.Slot, 5)

	local touchConn = self.TouchPart.Touched:Connect(function(hit)
		if not self.IsActive then
			return
		end
		self:_ProcessDrop(hit)
	end)
	table.insert(self.Connections, touchConn)

	local destroyConn
	destroyConn = self.Model.AncestryChanged:Connect(function(_, parent)
		if not parent or not self.Model:IsDescendantOf(workspace) then
			self:Cleanup()
		end
	end)
	table.insert(self.Connections, destroyConn)

	return self
end

function Upgrader:_ProcessDrop(drop)
	if not CollectionService:HasTag(drop, "Drop") then
		return
	end

	local ownerRef = drop:FindFirstChild("OwnerRef")
	if ownerRef and self.OwnerVal then
		if ownerRef.Value ~= self.OwnerVal.Value then
			return
		end
	end

	local historyTag = "Upgraded_" .. self.ID
	if drop:GetAttribute(historyTag) then
		return
	end

	local cashVal = drop:FindFirstChild("CashValue")
	if cashVal then
		drop:SetAttribute(historyTag, true)

		local oldVal = cashVal.Value
		local calculatedVal = oldVal * self.Multiplier
		local newVal = math.round(calculatedVal)

		if newVal <= oldVal and self.Multiplier > 1 then
			newVal = oldVal + 1
		end

		cashVal.Value = newVal
	end
end

function Upgrader:Cleanup()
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

	self.Tycoon = nil
	self.OwnerVal = nil
end

return Upgrader