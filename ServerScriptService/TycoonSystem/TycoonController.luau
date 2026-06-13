local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Modules = ReplicatedStorage:WaitForChild('Modules')

local TycoonClass = require(script.Parent:WaitForChild("TycoonClass"))
local TycoonFolder = Workspace:WaitForChild("Tycoons")
local PurchaseController = require(script.Parent:WaitForChild("PurchaseController"))
local ObjectUtils = require(script.Parent:WaitForChild("ObjectUtils"))
local Functions = require(Modules.Functions)

local ServerTycoonSource = ServerStorage:WaitForChild("Tycoons")
local ToolsFolder = ServerStorage:WaitForChild("Tools")

local TeamColors = {
	{Name = "Red", 		Color = BrickColor.new("Bright red")},
	{Name = "Green", 	Color = BrickColor.new("Bright green")},
	{Name = "Blue", 	Color = BrickColor.new("Bright blue")},
	{Name = "Yellow", 	Color = BrickColor.new("Bright yellow")},
	{Name = "Orange",	Color = BrickColor.new("Neon orange")},
	{Name = "Purple", 	Color = BrickColor.new("Magenta")},
	{Name = "White", 	Color = BrickColor.new("Institutional white")},
	{Name = "Black", 	Color = BrickColor.new("Black")},
}

local TycoonObjects = {}

local function InheritSharedObjects(player, tycoonInstance)
	local playerData = _G.GetPlayerData(player)
	if not playerData then
		return
	end

	local purchasedFolder = tycoonInstance.Model:FindFirstChild("PurchasedObjects")
	if not purchasedFolder then
		return
	end

	for _, obj in pairs(purchasedFolder:GetChildren()) do
		local isShared = obj:GetAttribute("IsShared")
		local objName = obj.Name

		if isShared == true or (string.sub(objName, -3) ~= "_P1" and string.sub(objName, -3) ~= "_P2") then
			playerData:SaveTycoonButton(objName, true)
		end
	end
end

local function LoadTycoonProgress(player, tycoonInstance)
	local purchasedObjects = player:WaitForChild("PurchasedObjects", 30)
	local sharedObjects = player:WaitForChild("SharedObjects", 30)

	if not purchasedObjects or not sharedObjects then
		return
	end
	if not purchasedObjects:GetAttribute("IsLoaded") then
		purchasedObjects:GetAttributeChangedSignal("IsLoaded"):Wait()
	end

	local tycoonModel = tycoonInstance.Model
	local mapPurchasedFolder = tycoonModel:WaitForChild("PurchasedObjects")
	local serverTycoon = ServerTycoonSource:FindFirstChild(tycoonModel.Name)
	local blueprintFolder = serverTycoon and serverTycoon:FindFirstChild("Blueprints")

	if not blueprintFolder then
		return
	end

	tycoonModel:SetAttribute("LoadingData", true)
	task.wait(0.5) 

	local itemsToLoad = {}
	for _, savedItem in pairs(purchasedObjects:GetChildren()) do
		itemsToLoad[savedItem.Name] = { isShared = false }
	end
	for _, savedItem in pairs(sharedObjects:GetChildren()) do
		itemsToLoad[savedItem.Name] = { isShared = true }
	end

	local currentSlot = (tycoonInstance.Owner2 == player) and 2 or 1

	for savedNameRaw, data in pairs(itemsToLoad) do
		local savedName = tostring(savedNameRaw)
		local loadName = savedName

		if not data.isShared then
			if string.sub(savedName, -3) == "_P1" or string.sub(savedName, -3) == "_P2" then
				loadName = string.sub(savedName, 1, -4) .. "_P" .. currentSlot
			else
				loadName = savedName .. "_P" .. currentSlot
			end
		end

		local blueprintObj = blueprintFolder:FindFirstChild(loadName) or (not data.isShared and blueprintFolder:FindFirstChild(savedName))

		if blueprintObj then
			if not mapPurchasedFolder:FindFirstChild(loadName) then
				local newObj = blueprintObj:Clone()
				newObj.Parent = mapPurchasedFolder
				newObj:SetAttribute("IsShared", data.isShared)
			end
		else
			if not mapPurchasedFolder:FindFirstChild(loadName) then
				local virtualFlag = Instance.new("BoolValue")
				virtualFlag.Name = loadName
				virtualFlag.Parent = mapPurchasedFolder
				virtualFlag:SetAttribute("IsShared", data.isShared)
			end
		end
	end

	ObjectUtils.UpdateButtons(tycoonModel, _G.GetPlayerData(player))
	task.delay(2, function()
		tycoonModel:SetAttribute("LoadingData", nil)
	end)
end

local function SetupGate(gatePart, tycoonInstance, slotNumber)
	if not gatePart then
		return
	end
	gatePart.Touched:Connect(function(hit)
		if gatePart.Transparency > 0.5 then
			return
		end

		local player = Players:GetPlayerFromCharacter(hit.Parent)
		if player and player.Neutral and not Functions.getOwnerTycoon(player) then
			local isSlotAvailable = (slotNumber == 1 and tycoonInstance.Owner1 == nil) or (slotNumber == 2 and tycoonInstance.Owner2 == nil)
			if isSlotAvailable then
				tycoonInstance:Claim(player, slotNumber)
				gatePart.Transparency = 0.7
				gatePart.CanCollide = false
				task.spawn(function()
					InheritSharedObjects(player, tycoonInstance)
					LoadTycoonProgress(player, tycoonInstance)
				end)
			end
		end
	end)
end

local function SetupTycoons()
	for i = 1, #TeamColors do
		local tycoonModel = TycoonFolder:FindFirstChild(tostring(i))
		if tycoonModel then
			local colorData = TeamColors[i]
			local newTycoon = TycoonClass.new(tycoonModel, i, colorData.Name, colorData.Color)
			table.insert(TycoonObjects, newTycoon)

			local gateModel = newTycoon.Essentials:FindFirstChild("Gate")
			if gateModel then
				SetupGate(gateModel:FindFirstChild("GateP1"), newTycoon, 1)
				SetupGate(gateModel:FindFirstChild("GateP2"), newTycoon, 2)
			end
		end
	end
end

local function RegenerateTycoon(tycoonInstance)
	local id = tostring(tycoonInstance.ID)
	local oldModel = tycoonInstance.Model
	local templateModel = ServerTycoonSource:FindFirstChild(id)

	if templateModel and oldModel then
		oldModel:Destroy()
		local newModel = Instance.new("Folder", TycoonFolder)
		newModel.Name = id

		for _, fName in ipairs({"Buttons", "Drops", "PurchasedObjects"}) do
			local f = Instance.new("Folder", newModel)
			f.Name = fName
		end

		if templateModel:FindFirstChild("Essentials") then
			templateModel.Essentials:Clone().Parent = newModel
		end

		tycoonInstance.Model = newModel
		tycoonInstance.Essentials = newModel:WaitForChild("Essentials")
		tycoonInstance.Owner1Value = Instance.new("ObjectValue", newModel)
		tycoonInstance.Owner1Value.Name = "Owner1"
		tycoonInstance.Owner2Value = Instance.new("ObjectValue", newModel)
		tycoonInstance.Owner2Value.Name = "Owner2"
		tycoonInstance.Spawn = tycoonInstance.Essentials:FindFirstChildWhichIsA("SpawnLocation", true)

		if tycoonInstance.Spawn then
			tycoonInstance.Spawn.Neutral = false
			tycoonInstance.Spawn.Enabled = false 
			tycoonInstance.Spawn.TeamColor = tycoonInstance.TeamColor
			tycoonInstance.Spawn.AllowTeamChangeOnTouch = false
		end

		local gateModel = tycoonInstance.Essentials:FindFirstChild("Gate")
		if gateModel then
			SetupGate(gateModel:FindFirstChild("GateP1"), tycoonInstance, 1)
			SetupGate(gateModel:FindFirstChild("GateP2"), tycoonInstance, 2)
		end
	end
end

local function onPlayerRemoving(player)
	for _, tycoon in ipairs(TycoonObjects) do
		local slot = (tycoon.Owner1 == player) and 1 or (tycoon.Owner2 == player and 2 or nil)
		if slot then
			local status = tycoon:Unclaim(slot)
			if status == "REQUEST_RESET" then
				RegenerateTycoon(tycoon)
			else
				local suffix = "_P" .. slot
				local purchasedFolder = tycoon.Model:FindFirstChild("PurchasedObjects")
				local buttonsFolder = tycoon.Model:FindFirstChild("Buttons")
				local essentials = tycoon.Essentials

				if essentials then
					for _, obj in pairs(essentials:GetChildren()) do
						if string.sub(obj.Name, -2) == "P" .. slot then
							local bufferedCash = obj:FindFirstChild("BufferedCash")
							if bufferedCash then
								bufferedCash.Value = 0
							end
						end
					end
				end

				if purchasedFolder then
					for _, obj in pairs(purchasedFolder:GetChildren()) do
						if string.sub(obj.Name, -3) == suffix then
							obj:Destroy()
						end
					end
				end
				if buttonsFolder then
					for _, btn in pairs(buttonsFolder:GetChildren()) do
						local objName = btn:GetAttribute("Object") or btn.Name
						if string.sub(objName, -3) == suffix then
							btn:Destroy()
						end
					end
				end

				local gateModel = tycoon.Essentials:FindFirstChild("Gate")
				if gateModel then
					local gatePart = gateModel:FindFirstChild("GateP" .. slot)
					if gatePart then
						gatePart.Transparency = 0 
						gatePart.CanCollide = true
					end
				end
				ObjectUtils.UpdateButtons(tycoon.Model, nil)
			end
			break
		end
	end
end

_G.RegenerateTycoonForRebirth = function(player)
	local playerData = _G.GetPlayerData(player)
	for _, tycoon in ipairs(TycoonObjects) do
		local isOwner1 = (tycoon.Owner1Value and tycoon.Owner1Value.Value == player)
		local isOwner2 = (tycoon.Owner2Value and tycoon.Owner2Value.Value == player)
		local slot = isOwner1 and 1 or (isOwner2 and 2 or nil)

		if slot then
			local partner = nil
			if isOwner1 then
				partner = tycoon.Owner2Value and tycoon.Owner2Value.Value
			elseif isOwner2 then
				partner = tycoon.Owner1Value and tycoon.Owner1Value.Value
			end

			local purchasedFolder = tycoon.Model:FindFirstChild("PurchasedObjects")
			local buttonsFolder = tycoon.Model:FindFirstChild("Buttons")
			local suffix = "_P" .. slot
			local essentials = tycoon.Essentials

			if essentials then
				for _, obj in pairs(essentials:GetChildren()) do
					if string.sub(obj.Name, -2) == "P" .. slot then
						local bufferedCash = obj:FindFirstChild("BufferedCash")
						if bufferedCash then
							bufferedCash.Value = 0
						end
					end
				end
			end

			if partner == nil then
				if purchasedFolder then
					purchasedFolder:ClearAllChildren()
				end

				if playerData then
					playerData.Stores.SharedButtons:Set({})
					if playerData.SharedFolder then
						playerData.SharedFolder:ClearAllChildren()
					end
				end

				if buttonsFolder then
					buttonsFolder:ClearAllChildren()
				end

				local templateModel = ServerTycoonSource:FindFirstChild(tostring(tycoon.ID))
				if templateModel and templateModel:FindFirstChild("Essentials") then
					if tycoon.Essentials then
						tycoon.Essentials:Destroy()
					end

					local newEssentials = templateModel.Essentials:Clone()
					newEssentials.Parent = tycoon.Model
					tycoon.Essentials = newEssentials

					tycoon.Spawn = newEssentials:FindFirstChildWhichIsA("SpawnLocation", true)
					if tycoon.Spawn then
						tycoon.Spawn.Neutral = false
						tycoon.Spawn.Enabled = true
						tycoon.Spawn.TeamColor = tycoon.TeamColor
						tycoon.Spawn.AllowTeamChangeOnTouch = false
						player.RespawnLocation = tycoon.Spawn
					end

					local gateModel = newEssentials:FindFirstChild("Gate")
					if gateModel then
						local gate1 = gateModel:FindFirstChild("GateP1")
						local gate2 = gateModel:FindFirstChild("GateP2")
						SetupGate(gate1, tycoon, 1)
						SetupGate(gate2, tycoon, 2)

						local myGate = gateModel:FindFirstChild("GateP" .. slot)
						if myGate then
							myGate.Transparency = 0.7
							myGate.CanCollide = false
						end
					end
				end
			else
				if purchasedFolder then
					for _, obj in pairs(purchasedFolder:GetChildren()) do
						if string.sub(obj.Name, -3) == suffix then
							obj:Destroy()
						end
					end
				end

				if buttonsFolder then
					for _, btn in pairs(buttonsFolder:GetChildren()) do
						local objName = btn:GetAttribute("Object") or btn.Name
						if string.sub(objName, -3) == suffix then
							btn:Destroy()
						end
					end
				end
			end
			ObjectUtils.UpdateButtons(tycoon.Model, playerData)
			break
		end
	end
end

Players.PlayerAdded:Connect(function(player)
	player.Neutral = true
	player.CharacterAdded:Connect(function(char)
		if player.Neutral then
			local coil = ToolsFolder:FindFirstChild("SpeedCoil")
			if coil then
				coil:Clone().Parent = player:WaitForChild("Backpack", 5)
			end
		end
	end)
end)

task.spawn(SetupTycoons)
Players.PlayerRemoving:Connect(onPlayerRemoving)

return {}