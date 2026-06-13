local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local DropLibraryFolder = ServerScriptService:WaitForChild("DropLibrary")
local Modules = ReplicatedStorage:WaitForChild("Modules")

local Functions = require(Modules:WaitForChild("Functions"))
local DropLibrary = require(DropLibraryFolder:WaitForChild("DropTemplate"))

local ClickDropper = {}
ClickDropper.__index = ClickDropper

local CONFIG = {
	Cooldown = 0.5,
	DefaultColor = Color3.new(0, 1, 0), 
	CooldownColor = Color3.new(1, 0, 0),
	ActionText = "Mine",
	ObjectText = "",
	SpawnOffset = Vector3.new(0, 0, 0) 
}

function ClickDropper.new(model)
	local self = setmetatable({}, ClickDropper)
	self.Model = model

	self.IsActive = true
	self.IsCoolingDown = false
	self.Connections = {}
	self.DropPoints = {} 

	self.CurrentDropIndex = 1 

	self.ClickPart = model:WaitForChild("Click", 5)

	self:_FindDropPoints()

	local rawIncome = model:GetAttribute("Income") or 8
	self.Income = Functions.ShortToLong(rawIncome)
	self.DropSize = model:GetAttribute("DropSize") or 1

	if self.ClickPart then
		self.ClickPart.Color = CONFIG.DefaultColor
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
	self.Slot = (string.sub(self.Model.Name, -2) == "P2") and 2 or 1
	self.OwnerVal = self.Tycoon:FindFirstChild("Owner" .. self.Slot)

	self:_SetupPrompt()

	local destroyConn
	destroyConn = self.Model.AncestryChanged:Connect(function(_, parent)
		if not parent or not self.Model:IsDescendantOf(workspace) then
			self:Cleanup()
		end
	end)
	table.insert(self.Connections, destroyConn)

	return self
end

function ClickDropper:_FindDropPoints()
	for _, child in ipairs(self.Model:GetChildren()) do
		-- Kumpulkan semua part yang bernama DropPoint atau memiliki atribut "Index"
		if child.Name == "DropPoint" or child.Name:match("^DropPoint%d+$") or child:GetAttribute("Index") then
			if child:IsA("BasePart") then
				child.CanCollide = false     
				child.Anchored = true        
				table.insert(self.DropPoints, child)
			end
		end
	end

	table.sort(self.DropPoints, function(a, b)
		local indexA = a:GetAttribute("Index") or tonumber(string.match(a.Name, "%d+")) or 999
		local indexB = b:GetAttribute("Index") or tonumber(string.match(b.Name, "%d+")) or 999
		return indexA < indexB
	end)
end

function ClickDropper:_OnTrigger(player)
	if self.IsCoolingDown or #self.DropPoints == 0 then
		return
	end

	local actualOwner = player
	if self.OwnerVal and self.OwnerVal.Value then
		actualOwner = self.OwnerVal.Value
	end

	self.IsCoolingDown = true
	self:_SetVisualState("Cooldown")

	local spawnPart = self.DropPoints[self.CurrentDropIndex]
	if spawnPart then
		local finalCFrame = spawnPart.CFrame + CONFIG.SpawnOffset
		DropLibrary.Spawn({
			Position = finalCFrame,
			Income = self.Income,
			Size = self.DropSize,
			SourceMachine = self.Model,
			TycoonOwner = actualOwner 
		})
	end

	self.CurrentDropIndex = self.CurrentDropIndex + 1

	-- Jika sudah melewati jumlah DropPoint yang ada, kembali lagi ke DropPoint pertama
	if self.CurrentDropIndex > #self.DropPoints then
		self.CurrentDropIndex = 1
	end

	-- Reset Cooldown
	task.delay(CONFIG.Cooldown, function()
		if not self.IsActive then
			return
		end
		self.IsCoolingDown = false
		self:_SetVisualState("Ready")
	end)
end

function ClickDropper:_SetupPrompt()
	if not self.ClickPart then
		return
	end

	self.Prompt = self.ClickPart:FindFirstChildOfClass("ProximityPrompt") or Instance.new("ProximityPrompt", self.ClickPart)

	self.Prompt.ObjectText = CONFIG.ObjectText
	self.Prompt.ActionText = CONFIG.ActionText
	self.Prompt.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
	self.Prompt.HoldDuration = 0
	self.Prompt.KeyboardKeyCode = Enum.KeyCode.E
	self.Prompt.MaxActivationDistance = 7.5
	self.Prompt.RequiresLineOfSight = false
	self.Prompt.Enabled = true

	local promptConn = self.Prompt.Triggered:Connect(function(p)
		self:_OnTrigger(p)
	end)
	table.insert(self.Connections, promptConn)
end

function ClickDropper:_SetVisualState(state)
	if not self.ClickPart then
		return
	end
	if state == "Cooldown" then
		self.ClickPart.Color = CONFIG.CooldownColor
	else
		self.ClickPart.Color = CONFIG.DefaultColor
	end
end

function ClickDropper:Cleanup()
	self.IsActive = false
	for _, conn in ipairs(self.Connections) do
		if conn and typeof(conn) == "RBXScriptConnection" and conn.Connected then
			conn:Disconnect()
		end
	end
	table.clear(self.Connections)

	self.DropPoints = nil
	self.Tycoon = nil
	self.OwnerVal = nil
end

return ClickDropper