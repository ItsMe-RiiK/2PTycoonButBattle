local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local RebirthsModule = require(Modules:WaitForChild("RebirthConfig")) 
local Functions = require(Modules:WaitForChild("Functions"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local RebirthEvent = Remotes:WaitForChild("Rebirth")

local Events = ServerStorage:WaitForChild("BindEvent")
local SkipRebirthEvent = Events:WaitForChild("SkipRebirth")

local function PerformRebirth(player, isSkip, amount)
	if not player or not player.Parent then
		return
	end
	local tycoon = Functions.getOwnerTycoon(player)
	if not tycoon then
		return
	end

	local playerData = _G.GetPlayerData(player)
	if not playerData then
		return
	end

	amount = tonumber(amount) or 1
	local currentLife = tonumber(playerData:Get("Life")) or 0 
	local currentCash = tonumber(playerData:Get("Cash")) or 0

	if not isSkip then
		local cost = RebirthsModule.GetRebirthPrice(currentLife)
		if currentCash < cost then
			return
		end
	end

	playerData.Stores.Life:Increment(amount)
	if playerData.Stores.Points then
		playerData.Stores.Points:Increment(amount)
	end
	playerData.Stores.Cash:Set(0)
	playerData.Stores.TycoonButtons:Set({})

	if playerData.PurchasedFolder then
		playerData.PurchasedFolder:ClearAllChildren()
	end

	if type(_G.RegenerateTycoonForRebirth) == "function" then
		_G.RegenerateTycoonForRebirth(player)
	end

	local backpack = player:FindFirstChild("Backpack")
	if backpack then
		backpack:ClearAllChildren()
	end

	local starterGear = player:FindFirstChild("StarterGear")
	if starterGear then
		starterGear:ClearAllChildren()
	end

	local ToolsFolder = ServerStorage:FindFirstChild("Tools")
	if ToolsFolder and starterGear then
		local pedang = ToolsFolder:FindFirstChild("LinkedSword")
		if pedang then
			pedang:Clone().Parent = starterGear
		end

		local passesFolder = player:FindFirstChild("Passes")
		if passesFolder then
			for _, passVal in pairs(passesFolder:GetChildren()) do
				if passVal:IsA("BoolValue") and passVal.Value == true then
					local passTool = ToolsFolder:FindFirstChild(passVal.Name)
					if passTool and passTool:IsA("Tool") then
						passTool:Clone().Parent = starterGear
					end
				end
			end
		end
	end

	local newLife = playerData:Get("Life") or (currentLife + amount)
	RebirthEvent:FireClient(player, newLife) 

	task.spawn(function()
		if player and player.Parent then
			player:LoadCharacter()
		end
	end)
end

_G.PerformRebirth = PerformRebirth

RebirthEvent.OnServerEvent:Connect(function(player)
	PerformRebirth(player, false, 1)
end)

SkipRebirthEvent.Event:Connect(function(player)
	PerformRebirth(player, true, 1)
end)