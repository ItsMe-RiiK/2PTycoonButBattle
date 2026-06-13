local Teams = game:GetService("Teams")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tycoon = {}
Tycoon.__index = Tycoon

function Tycoon.new(model, id, colorName, brickColor)
	local self = setmetatable({}, Tycoon)

	self.Model = model
	self.ID = id
	self.ColorName = colorName
	self.TeamColor = brickColor

	self.Owner1 = nil
	self.Owner2 = nil
	self.TeamInstance = nil

	self.Essentials = self.Model:WaitForChild("Essentials")

	self.Owner1Value = self.Model:WaitForChild("Owner1")
	self.Owner2Value = self.Model:WaitForChild("Owner2")
	self.Id1Value = self.Model:WaitForChild("Id1")
	self.Id2Value = self.Model:WaitForChild("Id2")

	self.Spawn = self.Essentials:FindFirstChildWhichIsA("SpawnLocation", true)

	if self.Spawn then
		self.Spawn.Neutral = false
		self.Spawn.Enabled = false 
		self.Spawn.TeamColor = self.TeamColor
		self.Spawn.AllowTeamChangeOnTouch = false
	end

	return self
end

function Tycoon:Claim(player, slot)
	if self.Owner1 == player or self.Owner2 == player then
		return
	end

	self:CreateTeam()
	player.Team = self.TeamInstance
	player.TeamColor = self.TeamColor
	player.Neutral = false 

	if slot == 1 then
		self.Owner1 = player
		self.Owner1Value.Value = player
		self.Id1Value.Value = player.UserId
	elseif slot == 2 then
		self.Owner2 = player
		self.Owner2Value.Value = player
		self.Id2Value.Value = player.UserId
	end

	if self.Spawn then
		self.Spawn.Enabled = true
		self.Spawn.TeamColor = self.TeamColor 
		player.RespawnLocation = self.Spawn
	end

	if player.Character then
		local humanoid = player.Character:FindFirstChild("Humanoid")
		local equippedCoil = player.Character:FindFirstChild("SpeedCoil")

		if equippedCoil and humanoid then
			humanoid:UnequipTools() 
		end

		if humanoid then
			local playerData = _G.GetPlayerData and _G.GetPlayerData(player)
			if playerData then
				playerData:UpdateCharacterStats(player.Character)
			else
				humanoid.WalkSpeed = 16
			end
		end
	end

	local backpack = player:FindFirstChild("Backpack")
	if backpack and backpack:FindFirstChild("SpeedCoil") then
		backpack.SpeedCoil:Destroy()
	end

	local ToolsFolder = ServerStorage:WaitForChild('Tools')
	local pedang = ToolsFolder:FindFirstChild("LinkedSword")
	if pedang then
		local starterGear = player:FindFirstChild("StarterGear")
		if starterGear and not starterGear:FindFirstChild(pedang.Name) then
			pedang:Clone().Parent = starterGear
		end
		if backpack and not backpack:FindFirstChild(pedang.Name) then
			pedang:Clone().Parent = backpack
		end
	end

	local passesFolder = player:FindFirstChild("Passes")
	if passesFolder then
		for _, passVal in pairs(passesFolder:GetChildren()) do
			if passVal:IsA("BoolValue") and passVal.Value == true then
				local passTool = ToolsFolder:FindFirstChild(passVal.Name)
				if passTool and passTool:IsA("Tool") then
					local starterGear = player:FindFirstChild("StarterGear")
					if starterGear and not starterGear:FindFirstChild(passTool.Name) then
						passTool:Clone().Parent = starterGear
					end
					if backpack and not backpack:FindFirstChild(passTool.Name) then
						passTool:Clone().Parent = backpack
					end
				end
			end
		end
	end
end

function Tycoon:Unclaim(slot)
	local leavingPlayer = nil

	if slot == 1 then
		leavingPlayer = self.Owner1
		self.Owner1 = nil
		self.Owner1Value.Value = nil
		self.Id1Value.Value = 0
	elseif slot == 2 then
		leavingPlayer = self.Owner2
		self.Owner2 = nil
		self.Owner2Value.Value = nil
		self.Id2Value.Value = 0
	end

	if leavingPlayer then
		leavingPlayer.RespawnLocation = nil
	end

	if self:IsFullyEmpty() then
		if self.TeamInstance then
			self.TeamInstance:Destroy()
			self.TeamInstance = nil
		end

		if self.Spawn then
			self.Spawn.Enabled = false
		end

		return "REQUEST_RESET"
	end

	return "PARTIAL_EMPTY"
end

function Tycoon:IsFullyEmpty()
	return (self.Owner1 == nil) and (self.Owner2 == nil)
end

function Tycoon:CreateTeam()
	if not self.TeamInstance then
		local t = Teams:FindFirstChild(self.ColorName) or Instance.new("Team")
		t.Name = self.ColorName
		t.TeamColor = self.TeamColor
		t.AutoAssignable = false
		t.Parent = Teams
		self.TeamInstance = t
	end
end

return Tycoon