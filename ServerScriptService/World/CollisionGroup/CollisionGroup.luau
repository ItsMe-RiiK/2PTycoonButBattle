local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local charFolder = workspace:WaitForChild("Char")

local CHARACTER = "Character"
local DROP = "Drop"
local BUTTON = "Button"
local AIRDROP = "AirDrop"
local NEUTRAL_SPAWN = "SpawnNeutral"

local function registerGroup(name)
	pcall(function()
		PhysicsService:RegisterCollisionGroup(name)
	end)
end

registerGroup(CHARACTER)
registerGroup(DROP)
registerGroup(BUTTON)
registerGroup(AIRDROP)
registerGroup(NEUTRAL_SPAWN)

-- Aturan Character
PhysicsService:CollisionGroupSetCollidable(CHARACTER, CHARACTER, false)
PhysicsService:CollisionGroupSetCollidable(CHARACTER, DROP, false)
PhysicsService:CollisionGroupSetCollidable(CHARACTER, BUTTON, false)
PhysicsService:CollisionGroupSetCollidable(CHARACTER, "Default", true)

-- Aturan Drop & Button
PhysicsService:CollisionGroupSetCollidable(DROP, DROP, false)
PhysicsService:CollisionGroupSetCollidable(DROP, "Default", true)
PhysicsService:CollisionGroupSetCollidable(BUTTON, "Default", false) 
PhysicsService:CollisionGroupSetCollidable(BUTTON, DROP, false)

-- Aturan Airdrop & Neutral Spawn
PhysicsService:CollisionGroupSetCollidable(AIRDROP, NEUTRAL_SPAWN, false)
PhysicsService:CollisionGroupSetCollidable(AIRDROP, AIRDROP, false)

-- Character
local function applyCharacterPart(part)
	if part:IsA("BasePart") then
		part.CollisionGroup = CHARACTER
	end
end

Players.PlayerAdded:Connect(function(player)
	player.CharacterAdded:Connect(function(character)
		task.wait()
		for _, part in ipairs(character:GetDescendants()) do
			applyCharacterPart(part)
		end
		character.Parent = charFolder
		character.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		character.DescendantAdded:Connect(applyCharacterPart)
	end)
end)

local function handleNewDrop(obj)
	if obj:IsA("BasePart") then
		obj.CollisionGroup = DROP
	end
end

local function handleNewButton(obj)
	if obj:IsA("BasePart") then
		obj.CollisionGroup = BUTTON
	end
end

CollectionService:GetInstanceAddedSignal("Drop"):Connect(handleNewDrop)
CollectionService:GetInstanceAddedSignal("Button"):Connect(handleNewButton)

for _, obj in ipairs(CollectionService:GetTagged("Drop")) do
	handleNewDrop(obj)
end

for _, obj in ipairs(CollectionService:GetTagged("Button")) do
	handleNewButton(obj)
end

local function handleNeutralSpawn()
	local neutralSpawnFolder = Workspace:FindFirstChild("SpawnNeutral")
	if neutralSpawnFolder then
		for _, v in ipairs(neutralSpawnFolder:GetDescendants()) do
			if v:IsA("BasePart") then
				v.CollisionGroup = NEUTRAL_SPAWN
			end
		end

		neutralSpawnFolder.DescendantAdded:Connect(function(v)
			if v:IsA("BasePart") then
				v.CollisionGroup = NEUTRAL_SPAWN
			end
		end)
	else
	end
end

task.spawn(handleNeutralSpawn)