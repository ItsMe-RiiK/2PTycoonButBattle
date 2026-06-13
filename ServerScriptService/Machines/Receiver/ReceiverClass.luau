local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local DropLibrary = require(ServerScriptService:WaitForChild("DropLibrary"):WaitForChild("DropTemplate"))
local Functions = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Functions"))

local Receiver = {}
Receiver.__index = Receiver

function Receiver.new(model)
	local self = setmetatable({}, Receiver)
	self.Model = model
	self.IsActive = true
	self.Connections = {}

	self.Sensor = model:FindFirstChild("Receiver")
	if not self.Sensor then
		return self
	end

	self.Slot = (string.find(self.Model.Name, "_P2")) and 2 or 1
	self.Suffix = "_P" .. self.Slot

	local folder = self.Model:FindFirstAncestor("PurchasedObjects") or self.Model:FindFirstAncestor("Essentials")
	self.Tycoon = folder and folder.Parent

	self.TargetBuffer = nil
	self:_FindCollectorBuffer()

	local touchConn = self.Sensor.Touched:Connect(function(hit)
		if not self.IsActive or hit:GetAttribute("IsProcessed") then
			return
		end
		self:_OnProcess(hit)
	end)
	table.insert(self.Connections, touchConn)

	local destroyConn = self.Model.AncestryChanged:Connect(function(_, parent)
		if not parent then
			self:Cleanup()
		end
	end)
	table.insert(self.Connections, destroyConn)

	return self
end

function Receiver:_FindCollectorBuffer()
	if not self.Tycoon then
		return
	end

	local function searchInFolder(folderName)
		local folder = self.Tycoon:FindFirstChild(folderName)
		if not folder then
			return nil
		end

		for _, child in ipairs(folder:GetChildren()) do
			if string.find(child.Name, "Collector") and string.find(child.Name, self.Suffix) then
				return child:FindFirstChild("BufferedCash")
			end
		end
		return nil
	end

	self.TargetBuffer = searchInFolder("Essentials") or searchInFolder("PurchasedObjects")
end

function Receiver:_OnProcess(hit)
	if not CollectionService:HasTag(hit, "Drop") then
		return
	end
	hit:SetAttribute("IsProcessed", true)

	local cashObj = hit:FindFirstChild("CashValue")
	local ownerRef = hit:FindFirstChild("OwnerRef")

	if cashObj and self.Tycoon then
		local amount = cashObj.Value
		local targetPlayer = ownerRef and ownerRef.Value

		if targetPlayer then
			amount = math.floor(amount * Functions.getMulti(targetPlayer))
		end

		local purchased = self.Tycoon:FindFirstChild("PurchasedObjects")
		local hasAutoCollect = false

		if purchased then
			for _, child in ipairs(purchased:GetChildren()) do
				if string.find(child.Name, "AutoCollect") and string.find(child.Name, self.Suffix) then
					hasAutoCollect = true
					break
				end
			end
		end

		if hasAutoCollect and targetPlayer then
			local playerData = _G.GetPlayerData(targetPlayer)
			if playerData then
				playerData:AddCash(amount)
				return DropLibrary.Despawn(hit)
			end
		end

		if not self.TargetBuffer or not self.TargetBuffer.Parent then
			self:_FindCollectorBuffer()
		end
		if self.TargetBuffer then
			self.TargetBuffer.Value += amount
		end
	end
	DropLibrary.Despawn(hit)
end

function Receiver:Cleanup()
	self.IsActive = false
	for _, conn in ipairs(self.Connections) do
		conn:Disconnect()
	end
	table.clear(self.Connections)
end

return Receiver