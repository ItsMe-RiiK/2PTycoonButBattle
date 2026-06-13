local ServerStorage = game:GetService("ServerStorage")
local CollectionService = game:GetService("CollectionService")

local Assets = ServerStorage:WaitForChild("Drops")
local BaseDropTemplate = Assets:WaitForChild("Drop")

local PoolStorage = Instance.new("Folder")
PoolStorage.Name = "DropPool_Cache"
PoolStorage.Parent = ServerStorage

if not BaseDropTemplate:FindFirstChild("CashValue") then
	local cv = Instance.new("NumberValue")
	cv.Name = "CashValue"
	cv.Parent = BaseDropTemplate
end
if not BaseDropTemplate:FindFirstChild("OwnerRef") then
	local ov = Instance.new("ObjectValue")
	ov.Name = "OwnerRef"
	ov.Parent = BaseDropTemplate
end
if not BaseDropTemplate:FindFirstChild("SourceRef") then
	local sv = Instance.new("ObjectValue")
	sv.Name = "SourceRef"
	sv.Parent = BaseDropTemplate
end

local DropLibrary = {}
local DropPool = {}

local function GetFromPool()
	while #DropPool > 0 do
		local drop = table.remove(DropPool)
		if drop and drop.Parent then
			return drop
		end
	end	

	local drop = BaseDropTemplate:Clone()
	drop.Name = "Drop"
	CollectionService:AddTag(drop, "Drop")
	return drop
end

local function ReturnToPool(drop)
	if not drop or not drop.Parent or drop.Parent == PoolStorage then
		return
	end

	drop.Anchored = true 
	drop.CFrame = CFrame.new(0, 10000, 0) 
	drop.AssemblyLinearVelocity = Vector3.zero
	drop.AssemblyAngularVelocity = Vector3.zero

	drop.Transparency = 1 
	drop.CanCollide = false
	drop.CanTouch = false

	local ownerRef = drop:FindFirstChild("OwnerRef")
	if ownerRef then
		ownerRef.Value = nil
	end

	local sourceRef = drop:FindFirstChild("SourceRef")
	if sourceRef then
		sourceRef.Value = nil
	end

	drop:SetAttribute("IsProcessed", nil) 
	drop:SetAttribute("LifeID", nil)

	for attr, _ in pairs(drop:GetAttributes()) do
		if string.find(attr, "Upgraded_") then
			drop:SetAttribute(attr, nil)
		end
	end

	drop.Parent = PoolStorage 
	table.insert(DropPool, drop)
end

function DropLibrary.Spawn(data)
	local drop = GetFromPool()

	local cashVal = drop:FindFirstChild("CashValue")
	if cashVal then
		cashVal.Value = tonumber(data.Income) or 1
	end

	local ownerRef = drop:FindFirstChild("OwnerRef")
	if ownerRef then
		ownerRef.Value = data.TycoonOwner
	end

	local sourceRef = drop:FindFirstChild("SourceRef")
	if sourceRef then
		sourceRef.Value = data.SourceMachine
	end

	local sizeScale = data.Size or 1
	drop.Size = Vector3.new(sizeScale, sizeScale, sizeScale)
	drop.CFrame = data.Position

	local targetTycoon = data.Tycoon

	if not targetTycoon and data.TycoonOwner then
		local tycoonsFolder = workspace:FindFirstChild("Tycoons")
		if tycoonsFolder then
			for _, tycoon in pairs(tycoonsFolder:GetChildren()) do
				local owner1 = tycoon:FindFirstChild("Owner1")
				local owner2 = tycoon:FindFirstChild("Owner2")

				if (owner1 and owner1.Value == data.TycoonOwner) or (owner2 and owner2.Value == data.TycoonOwner) then
					targetTycoon = tycoon
					break
				end
			end
		end
	end

	if targetTycoon and targetTycoon:FindFirstChild("Drops") then
		drop.Parent = targetTycoon.Drops
	else
		local tycoonsFolder = workspace:FindFirstChild("Tycoons")
		local firstTycoon = tycoonsFolder and tycoonsFolder:GetChildren()[1]
		if firstTycoon and firstTycoon:FindFirstChild("Drops") then
			drop.Parent = firstTycoon.Drops
		else
			drop.Parent = workspace
		end
	end

	drop.Transparency = 0 
	drop.CanCollide = true
	drop.CanTouch = true
	drop.Anchored = false

	pcall(function()
		drop:SetNetworkOwner(nil) 
	end)

	local randomX = math.random(-20, 20) / 10
	local randomZ = math.random(-20, 20) / 10
	drop.AssemblyLinearVelocity = Vector3.new(randomX, 0, randomZ) 

	local lifeId = tick()
	drop:SetAttribute("LifeID", lifeId)

	task.delay(35, function()
		if drop.Parent and drop.Parent ~= PoolStorage and drop:GetAttribute("LifeID") == lifeId then
			ReturnToPool(drop)
		end
	end)

	return drop
end

function DropLibrary.Despawn(drop)
	ReturnToPool(drop)
end

return DropLibrary