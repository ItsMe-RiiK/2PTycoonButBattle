local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local DropLibraryFolder = ServerScriptService:WaitForChild("DropLibrary")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local DropLibrary = require(DropLibraryFolder.DropTemplate)
local Functions = require(Modules.Functions)

local PassiveDropper = {}
PassiveDropper.__index = PassiveDropper

local ActiveDroppers = {}
local ManagerStarted = false

local function StartCentralManager()
	if ManagerStarted then
		return
	end
	ManagerStarted = true

	RunService.Heartbeat:Connect(function()
		local currentTime = tick()

		for i = #ActiveDroppers, 1, -1 do
			local dropper = ActiveDroppers[i]

			if not dropper.IsActive or not dropper.Model or not dropper.Model.Parent then
				table.remove(ActiveDroppers, i)
				continue
			end

			if dropper.OwnerPlayer and currentTime >= dropper.NextDropTime then
				dropper.NextDropTime = currentTime + dropper.Rate

				-- Eksekusi Spawn berurutan
				task.spawn(function()
					for j = 1, #dropper.DropPoints do
						if not dropper.IsActive then
							break
						end

						local spawnPart = dropper.DropPoints[j]
						if spawnPart then
							DropLibrary.Spawn({
								Position = spawnPart.CFrame,
								Income = dropper.Income,
								Size = dropper.DropSize,
								SourceMachine = dropper.Model,
								TycoonOwner = dropper.OwnerPlayer
							})
						end
						task.wait(0.75)
					end
				end)
			end
		end
	end)
end

function PassiveDropper.new(model)
	local self = setmetatable({}, PassiveDropper)
	self.Model = model
	self.IsActive = true
	self.Connections = {}

	local rawIncome = model:GetAttribute("Income") or 8
	self.Income = Functions.ShortToLong(rawIncome)
	self.DropSize = tonumber(model:GetAttribute("DropSize")) or 0.7
	self.Rate = tonumber(model:GetAttribute("Rate")) or 10

	self.DropPoints = {} 
	self:_FindAndSortDropPoints()

	if #self.DropPoints == 0 then
		self.IsActive = false
		return nil
	end

	self.NextDropTime = tick() + self.Rate
	self.OwnerPlayer = nil

	self:_InitOwner()

	table.insert(ActiveDroppers, self)
	StartCentralManager()

	local destroyConn
	destroyConn = self.Model.AncestryChanged:Connect(function(_, parent)
		if not parent or not self.Model:IsDescendantOf(workspace) then
			self:Cleanup()
		end
	end)
	table.insert(self.Connections, destroyConn)

	return self
end

function PassiveDropper:_FindAndSortDropPoints()
	for _, child in ipairs(self.Model:GetChildren()) do
		if string.match(child.Name, "DropPoint") or child:GetAttribute("Index") then
			table.insert(self.DropPoints, child)
		end
	end

	table.sort(self.DropPoints, function(a, b)
		local indexA = a:GetAttribute("Index") or tonumber(string.match(a.Name, "%d+")) or 999
		local indexB = b:GetAttribute("Index") or tonumber(string.match(b.Name, "%d+")) or 999
		return indexA < indexB
	end)
end

function PassiveDropper:_InitOwner()
	local purchasedFolder = self.Model.Parent
	if not purchasedFolder or purchasedFolder.Name ~= "PurchasedObjects" then
		return
	end

	local tycoon = purchasedFolder.Parent
	if not tycoon then
		return
	end

	self.Tycoon = tycoon
	local slot = (string.sub(self.Model.Name, -2) == "P2") and 2 or 1
	local ownerVal = tycoon:FindFirstChild("Owner" .. slot) or tycoon:WaitForChild("Owner" .. slot, 5)

	if ownerVal then
		self.OwnerPlayer = ownerVal.Value

		local conn = ownerVal:GetPropertyChangedSignal("Value"):Connect(function()
			self.OwnerPlayer = ownerVal.Value 
		end)
		table.insert(self.Connections, conn)
	end
end

function PassiveDropper:Cleanup()
	self.IsActive = false
	for _, conn in ipairs(self.Connections) do
		if conn and typeof(conn) == "RBXScriptConnection" and conn.Connected then
			conn:Disconnect()
		end
	end
	table.clear(self.Connections)
	self.DropPoints = nil
	self.Tycoon = nil
end

return PassiveDropper