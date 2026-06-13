local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Functions = require(Modules:WaitForChild("Functions"))

local ToolsFolder = ServerStorage:WaitForChild("Tools")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local LoadoutSystem = Remotes:WaitForChild("Loadout")

local SLOT_PRICES = {
	[4] = 100, [5] = 150, [6] = 200, [7] = 350, [8] = 500, [9] = 750
}

local LoadoutLocker = {}
LoadoutLocker.__index = LoadoutLocker

local GlobalSetupDone = false 

function LoadoutLocker.new(model)
	local self = setmetatable({}, LoadoutLocker)
	self.Model = model

	self.IsActive = true
	self.Connections = {}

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

	self:_Initialize()

	if not GlobalSetupDone then
		LoadoutLocker._SetupRemote()
		LoadoutLocker._SetupUIWeapons()
		GlobalSetupDone = true
	end

	local destroyConn
	destroyConn = self.Model.AncestryChanged:Connect(function(_, parent)
		if not parent or not self.Model:IsDescendantOf(workspace) then
			self:Cleanup()
		end
	end)
	table.insert(self.Connections, destroyConn)

	return self
end

function LoadoutLocker:_Initialize()
	local prompt = self.Model:FindFirstChildWhichIsA("ProximityPrompt", true)
	if not prompt then
		return
	end

	local promptConn = prompt.Triggered:Connect(function(player)
		if not self.IsActive then
			return
		end

		local ownerVal = self.Tycoon:FindFirstChild("Owner" .. self.Slot)
		if not ownerVal or ownerVal.Value ~= player then
			return
		end

		task.spawn(function()
			pcall(function()
				LoadoutSystem:InvokeClient(player, "OpenUI")
			end)
		end)
	end)
	table.insert(self.Connections, promptConn)
end

function LoadoutLocker._SetupRemote()
	LoadoutSystem.OnServerInvoke = function(player, action, data, extraData)
		local playerData = _G.GetPlayerData(player)
		if not playerData then
			return false
		end

		local tycoon = Functions.getOwnerTycoon(player)

		if action == "GetData" then
			return {
				Loadout = playerData.Stores.LoadoutData:Get({}),
				UnlockedSlots = playerData.Stores.UnlockedSlots:Get(3)
			}

		elseif action == "GetUnlockedWeapons" then
			local unlockedWeapons = {}
			if tycoon then
				local purchasedFolder = tycoon:FindFirstChild("PurchasedObjects")
				if purchasedFolder then
					for _, desc in ipairs(purchasedFolder:GetDescendants()) do
						local toolName = desc:GetAttribute("Tool")
						if toolName and typeof(toolName) == "string" then
							if not table.find(unlockedWeapons, toolName) then
								table.insert(unlockedWeapons, toolName)
							end
						end
					end
				end
			end
			return unlockedWeapons

		elseif action == "SaveWeapon" then
			local slotIndex = tostring(data)
			local store = playerData.Stores.LoadoutData

			-- Pisahkan ke variabel agar Type Checker Roblox tidak bingung
			local currentLoadout = store:Get({})
			local newLoadout = {}

			if type(currentLoadout) == "table" then
				newLoadout = table.clone(currentLoadout)
			end

			newLoadout[slotIndex] = extraData
			store:Set(newLoadout)
			return true

		elseif action == "RemoveWeapon" then
			local slotIndex = tostring(data)
			local store = playerData.Stores.LoadoutData

			local currentLoadout = store:Get({})
			local newLoadout = {}

			if type(currentLoadout) == "table" then
				newLoadout = table.clone(currentLoadout)
			end

			newLoadout[slotIndex] = nil
			store:Set(newLoadout)
			return true

		elseif action == "ResetLoadout" then
			playerData.Stores.LoadoutData:Set({})
			return true

		elseif action == "EquipLoadout" then
			local loadout = playerData.Stores.LoadoutData:Get({})
			if not tycoon then
				return false
			end

			local currentlyUnlocked = {}
			local purchasedFolder = tycoon:FindFirstChild("PurchasedObjects")

			if purchasedFolder then
				for _, desc in ipairs(purchasedFolder:GetDescendants()) do
					local toolName = desc:GetAttribute("Tool")
					if toolName and typeof(toolName) == "string" then
						currentlyUnlocked[toolName] = true
					end
				end
			end

			for i = 1, 9 do
				local slotKey = tostring(i)
				local toolName = loadout[slotKey]

				if toolName and currentlyUnlocked[toolName] then
					local template = ToolsFolder:FindFirstChild(toolName)
					if template and not player.Backpack:FindFirstChild(toolName) and not (player.Character and player.Character:FindFirstChild(toolName)) then
						template:Clone().Parent = player.Backpack
					end
				end
			end
			return true

		elseif action == "UnlockSlot" then
			local slotIndex = data
			local storeUnlocked = playerData.Stores.UnlockedSlots
			local currentUnlocked = storeUnlocked:Get(3)
			local price = SLOT_PRICES[slotIndex]

			if price and slotIndex == currentUnlocked + 1 then
				if playerData:Get("Diamonds") >= price then
					playerData:AddDiamond(-price)
					storeUnlocked:Set(slotIndex)
					return true
				end
			end
			return false
		end
	end
end

function LoadoutLocker._SetupUIWeapons()
	local UIWeapons = ReplicatedStorage:FindFirstChild("UIWeapons")
	if not UIWeapons then
		UIWeapons = Instance.new("Folder")
		UIWeapons.Name = "UIWeapons"
		UIWeapons.Parent = ReplicatedStorage

		for _, tool in ipairs(ToolsFolder:GetChildren()) do
			local displayModel = Instance.new("Model")
			displayModel.Name = tool.Name

			for _, child in ipairs(tool:GetChildren()) do
				if child:IsA("BasePart") or child:IsA("Folder") or child:IsA("Model") then
					local clone = child:Clone()
					for _, desc in ipairs(clone:GetDescendants()) do
						if desc:IsA("LuaSourceContainer") then
							desc:Destroy()
						end
					end
					clone.Parent = displayModel
				end
			end

			if displayModel:FindFirstChildWhichIsA("BasePart") then
				displayModel.PrimaryPart = displayModel:FindFirstChild("Handle") or displayModel:FindFirstChildWhichIsA("BasePart")
				displayModel.Parent = UIWeapons
			else
				displayModel:Destroy()
			end
		end
	end
end

function LoadoutLocker:Cleanup()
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
end

return LoadoutLocker