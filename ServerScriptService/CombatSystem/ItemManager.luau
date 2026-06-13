local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local FireEvent = Remotes:WaitForChild("Fire")
local ItemsFolder = ReplicatedStorage:WaitForChild("Items")

local ItemBaseModule = script:WaitForChild("ItemBase")

local ITEM_COOLDOWNS = {
	["Barricade"]     = 10,
	["Landmine"]      = 40,
	["Shockmine"]     = 40,
	["Spikes"]        = 150,
	["Grenade"]       = 20,
	["SmokeGrenade"]  = 20,
	["StickGrenade"]  = 20,
	["StunGrenade"]   = 20,
	["TurretBuddy"]   = 45,
	["Shield"]        = 30,
}

local playerCooldowns = {}
local ActiveItems = {}

local function canUseItem(player, itemName)
	local userId = player.UserId
	local cooldownDuration = ITEM_COOLDOWNS[itemName]
	if not cooldownDuration then
		return true
	end

	if not playerCooldowns[userId] then
		playerCooldowns[userId] = {}
	end

	local lastUseTime = playerCooldowns[userId][itemName] or 0
	local currentTime = tick()

	if (currentTime - lastUseTime) < cooldownDuration then
		return false
	end
	playerCooldowns[userId][itemName] = currentTime
	return true
end

Players.PlayerRemoving:Connect(function(player)
	playerCooldowns[player.UserId] = nil
end)

FireEvent.OnServerEvent:Connect(function(player, action, arg2, arg3, arg4)
	if action == "PlaceItem" or action == "ThrowItem" then
		local itemName = arg2
		if not canUseItem(player, itemName) then
			return
		end

		local itemTemplate = ItemsFolder:FindFirstChild(itemName)
		if not itemTemplate or not player.Character then
			return
		end

		local specificItemModule = ItemBaseModule:FindFirstChild(itemName)
		if not specificItemModule then
			warn("Modul untuk item " .. itemName .. " belum dibuat sebagai child dari ItemBase!")
			return
		end

		local rootPart = player.Character:FindFirstChild("HumanoidRootPart")
		if not rootPart then
			return
		end

		local newItem = itemTemplate:Clone()
		newItem.Name = (action == "ThrowItem" and (itemName .. "_" .. player.Name) or itemName)
		newItem:SetAttribute("OwnerId", player.UserId)

		if action == "PlaceItem" then
			local SPAWN_DISTANCE = (itemName == "Landmine") and 4 or 4
			local forwardDir = rootPart.CFrame.LookVector
			local targetPosFlat = rootPart.Position + (forwardDir * SPAWN_DISTANCE)
			local rayOrigin = Vector3.new(targetPosFlat.X, rootPart.Position.Y + 5, targetPosFlat.Z)
			local rayResult = workspace:Raycast(rayOrigin, Vector3.new(0, -20, 0))

			local finalY = rayResult and rayResult.Position.Y or (rootPart.Position.Y - 2.5)
			local heightOffset = newItem.PrimaryPart and (newItem.PrimaryPart.Size.Y / 2) or 0
			if itemName == "TurretBuddy" then
				heightOffset = 0.85
			elseif itemName == "Shield" then
				heightOffset = 0
			end

			local spawnPos = Vector3.new(targetPosFlat.X, finalY + heightOffset, targetPosFlat.Z)
			local rotOffset = (itemName == "Barricade") and 180 or (itemName == "Landmine" and math.random(0,360) or 0)

			local finalCFrame = CFrame.lookAt(spawnPos, spawnPos + Vector3.new(forwardDir.X, 0, forwardDir.Z)) * CFrame.Angles(0, math.rad(rotOffset), 0)
			newItem:PivotTo(finalCFrame)

		elseif action == "ThrowItem" then
			local spawnCFrame = rootPart.CFrame * CFrame.new(0, 2, -2) 
			newItem:PivotTo(spawnCFrame)

			local throwSound = newItem:FindFirstChild("Throw", true)
			if throwSound then
				throwSound:Play()
			end
		end

		newItem.Parent = workspace.Items

		local SpecificClass = require(specificItemModule)
		local itemObject = SpecificClass.new(newItem, player)
		table.insert(ActiveItems, itemObject)

		local conn
		conn = newItem.Destroying:Connect(function()
			for i, obj in ipairs(ActiveItems) do
				if obj == itemObject then
					table.remove(ActiveItems, i)
					break
				end
			end
			if conn then
				conn:Disconnect()
			end
		end)

		if action == "ThrowItem" then
			local throwDirection = arg3
			local chargeRatio = type(arg4) == "number" and arg4 or 0

			local MIN_THROW_FORCE, MAX_THROW_FORCE = 10, 100
			local finalForce = MIN_THROW_FORCE + ((MAX_THROW_FORCE - MIN_THROW_FORCE) * chargeRatio)
			local velocity = (throwDirection + Vector3.new(0, 0.5, 0)).Unit * finalForce

			if newItem.PrimaryPart then
				newItem.PrimaryPart.AssemblyLinearVelocity = velocity
				newItem.PrimaryPart.AssemblyAngularVelocity = Vector3.new(10, 0, 0)
			else
				for _, p in ipairs(newItem:GetChildren()) do
					if p:IsA("BasePart") then
						p.AssemblyLinearVelocity = velocity
						p.AssemblyAngularVelocity = Vector3.new(10, 0, 0)
						break
					end
				end
			end
		end
	end
end)