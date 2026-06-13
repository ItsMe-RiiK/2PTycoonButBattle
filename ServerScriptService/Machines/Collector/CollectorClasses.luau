local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local NumberFormatter = require(Modules:WaitForChild("Functions"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local CollectEvent = Remotes:WaitForChild("Collector") 

local Collector = {}
Collector.__index = Collector

function Collector.new(model)
	local self = setmetatable({}, Collector)
	self.Model = model

	self.IsActive = true
	self.Connections = {}
	self.IsCollecting = false
	self.DisplayLabel = nil
	self.OwnerPlayer = nil

	self.TouchPart = model:WaitForChild("Touch", 5)
	self.ScreenPart = model:WaitForChild("Screen", 5)

	if not self.TouchPart or not self.ScreenPart then
		return nil
	end

	self.BufferedCash = model:FindFirstChild("BufferedCash")
	if not self.BufferedCash then
		self.BufferedCash = Instance.new("NumberValue")
		self.BufferedCash.Name = "BufferedCash"
		self.BufferedCash.Value = 0
		self.BufferedCash.Parent = model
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

function Collector:_Init()
	local parentFolder = self.Model.Parent
	if not parentFolder then
		return
	end

	-- Pastikan hanya memproses jika ada di folder yang benar
	if parentFolder.Name ~= "Essentials" and parentFolder.Name ~= "PurchasedObjects" then
		return
	end

	local tycoon = parentFolder.Parent
	if not tycoon then
		return
	end

	self.Tycoon = tycoon
	self.Slot = (string.sub(self.Model.Name, -2) == "P2") and 2 or 1

	local ownerVal = self.Tycoon:FindFirstChild("Owner" .. self.Slot) or self.Tycoon:WaitForChild("Owner" .. self.Slot, 5)

	if ownerVal then
		self.OwnerPlayer = ownerVal.Value

		local conn = ownerVal:GetPropertyChangedSignal("Value"):Connect(function()
			self.OwnerPlayer = ownerVal.Value
			if self.BufferedCash then
				self.BufferedCash.Value = 0
			end
		end)
		table.insert(self.Connections, conn)
	end

	self:_SetupGUI()
	self:_StartListening()
end

function Collector:_SetupGUI()
	local surfaceGui = self.ScreenPart:FindFirstChildWhichIsA("SurfaceGui")
	if surfaceGui then
		self.DisplayLabel = surfaceGui:FindFirstChildWhichIsA("TextLabel")
	end
	self:_UpdateScreen(self.BufferedCash.Value)
end

function Collector:_UpdateScreen(amount)
	if self.DisplayLabel then
		local formattedText = NumberFormatter.Format(amount)
		self.DisplayLabel.Text = "$ " .. formattedText
	end
end

function Collector:_StartListening()
	-- 1. Pantau penambahan uang
	local changeConn = self.BufferedCash.Changed:Connect(function(newValue)
		self:_UpdateScreen(newValue)
	end)
	table.insert(self.Connections, changeConn)

	-- 2. Pantau injakan pemain
	local touchConn = self.TouchPart.Touched:Connect(function(hit)
		if not self.IsActive or self.IsCollecting or self.BufferedCash.Value <= 0 then
			return
		end

		local player = Players:GetPlayerFromCharacter(hit.Parent)
		if not player then
			return
		end

		-- Validasi Owner yang sah
		if self.OwnerPlayer and self.OwnerPlayer == player then
			self:_CollectMoney(player)
		end
	end)
	table.insert(self.Connections, touchConn)
end

function Collector:_CollectMoney(player)
	self.IsCollecting = true

	local amount = self.BufferedCash.Value
	if amount <= 0 then
		self.IsCollecting = false
		return
	end

	local playerData = _G.GetPlayerData(player)
	if playerData then
		self.BufferedCash.Value = 0

		playerData:AddCash(amount) 
		CollectEvent:FireClient(player, amount)
	end

	task.delay(0.1, function()
		if not self.IsActive then
			return
		end
		self.IsCollecting = false
	end)
end

function Collector:Cleanup()
	self.IsActive = false
	for _, conn in ipairs(self.Connections) do
		if conn and typeof(conn) == "RBXScriptConnection" and conn.Connected then
			conn:Disconnect()
		end
	end
	table.clear(self.Connections)

	self.Tycoon = nil
	self.OwnerPlayer = nil
	self.DisplayLabel = nil
end

return Collector