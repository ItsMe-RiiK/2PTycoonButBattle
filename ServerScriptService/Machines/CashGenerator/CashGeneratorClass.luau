local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modules = ReplicatedStorage:WaitForChild("Modules")

local Functions = require(Modules.Functions)

local CashGenerator = {}
CashGenerator.__index = CashGenerator

local RESET_BRICKCOLOR = BrickColor.new("Really red") 
local PAUSE_DURATION = 1

function CashGenerator.new(model)
	local self = setmetatable({}, CashGenerator)
	self.Model = model

	self.PieModels = {}
	self.IsActive = false 
	self.HasGivenCash = false
	self.LastStep = -1
	self.TimerThread = nil
	self.Connections = {}
	self.CollectorBuffer = nil

	for _, child in ipairs(model:GetDescendants()) do
		if child.Name == "Pie" then
			table.insert(self.PieModels, child)
		end
	end

	self:_Activate()

	local destroyConn
	destroyConn = self.Model.AncestryChanged:Connect(function(_, parent)
		if not parent or not self.Model:IsDescendantOf(workspace) then
			self:Cleanup()
		end
	end)
	table.insert(self.Connections, destroyConn)

	return self
end

function CashGenerator:_Activate()
	if self.IsActive or #self.PieModels == 0 then
		return
	end

	local purchasedFolder = self.Model.Parent
	if not purchasedFolder or purchasedFolder.Name ~= "PurchasedObjects" then
		return
	end

	local tycoon = purchasedFolder.Parent
	if not tycoon then
		return
	end

	self.Tycoon = tycoon
	self.Slot = (string.sub(self.Model.Name, -2) == "P2") and 2 or 1
	self.IsActive = true

	self:_InitData()
	self:_StartSyncLoop()
end

function CashGenerator:_InitData()
	local cashAttr = self.Model:GetAttribute("Cash")
	self.BaseCash = Functions.ShortToLong(cashAttr) or 0

	self.FillDuration = self.Model:GetAttribute("Speed") or 18
	self.CycleDuration = self.FillDuration + PAUSE_DURATION

	local attrColor = self.Model:GetAttribute("Color")
	if typeof(attrColor) == "BrickColor" then
		self.TargetBrickColor = attrColor
		self.UseBrickColor = true
	elseif typeof(attrColor) == "Color3" then
		self.TargetColor3 = attrColor
		self.UseBrickColor = false
	else
		self.TargetBrickColor = BrickColor.new("Lime green")
		self.UseBrickColor = true
	end

	self.CollectorBuffer = self:_FindCollectorBuffer()
end

function CashGenerator:_FindCollectorBuffer()
	if not self.Tycoon then
		return nil
	end

	local suffix = "_P" .. self.Slot

	local function searchInFolder(folder)
		if not folder then
			return nil
		end
		for _, child in ipairs(folder:GetChildren()) do
			if string.find(child.Name, "Collector") and string.find(child.Name, suffix) then
				return child:FindFirstChild("BufferedCash")
			end
		end
		return nil
	end

	return searchInFolder(self.Tycoon:FindFirstChild("Essentials")) or searchInFolder(self.Tycoon:FindFirstChild("PurchasedObjects"))
end

function CashGenerator:_SendCashToCollector()
	if not self.Tycoon then
		return
	end

	local isAuto = self.Tycoon:GetAttribute("AutoCollectActive" .. self.Slot) or self.Tycoon:GetAttribute("AutoCollectActive")

	if isAuto then
		local ownerVal = self.Tycoon:FindFirstChild("Owner" .. self.Slot)
		if ownerVal and ownerVal.Value then
			local playerData = _G.GetPlayerData(ownerVal.Value)
			if playerData then
				playerData:AddCash(self.BaseCash)
				return
			end
		end
	end

	if not self.CollectorBuffer then
		self.CollectorBuffer = self:_FindCollectorBuffer()
	end

	if self.CollectorBuffer then
		self.CollectorBuffer.Value += self.BaseCash
	end
end

function CashGenerator:_UpdateVisuals(activeStep)
	for _, pieModel in ipairs(self.PieModels) do
		for i = 1, 9 do
			local piePart = pieModel:FindFirstChild(tostring(i))
			if piePart and piePart:IsA("BasePart") then
				if i <= activeStep then
					if self.UseBrickColor then
						piePart.BrickColor = self.TargetBrickColor
					else
						piePart.Color = self.TargetColor3
					end
					piePart.Material = Enum.Material.Neon
				else
					piePart.BrickColor = RESET_BRICKCOLOR
					piePart.Material = Enum.Material.Plastic
				end
			end
		end
	end
end

function CashGenerator:_StartSyncLoop()
	-- Menyimpan thread agar bisa di-cancel saat mesin dihapus
	self.TimerThread = task.spawn(function()
		while true do
			local serverTime = workspace.DistributedGameTime
			local timeInCycle = serverTime % self.CycleDuration

			if timeInCycle < self.FillDuration then
				local progress = timeInCycle / self.FillDuration
				local currentStep = math.ceil(progress * 9)

				if currentStep ~= self.LastStep then
					self:_UpdateVisuals(currentStep)
					self.LastStep = currentStep
				end
				self.HasGivenCash = false

			else
				if not self.HasGivenCash then
					self:_UpdateVisuals(9) 
					self:_SendCashToCollector()
					self.HasGivenCash = true
					self.LastStep = 10 
				end

				local timeRemaining = self.CycleDuration - timeInCycle
				if timeRemaining < 0.2 and self.LastStep ~= 0 then
					self:_UpdateVisuals(0) 
					self.LastStep = 0
				end
			end

			task.wait(0.1)
		end
	end)
end

function CashGenerator:Cleanup()
	if not self.IsActive then
		return
	end
	self.IsActive = false

	if self.TimerThread then
		task.cancel(self.TimerThread)
		self.TimerThread = nil
	end

	for _, conn in ipairs(self.Connections) do
		if conn and typeof(conn) == "RBXScriptConnection" and conn.Connected then
			conn:Disconnect()
		end
	end
	table.clear(self.Connections)

	self.PieModels = nil
	self.CollectorBuffer = nil
	self.Tycoon = nil
end

return CashGenerator