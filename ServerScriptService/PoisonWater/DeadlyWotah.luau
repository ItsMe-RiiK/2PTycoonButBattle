local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local Terrain = Workspace.Terrain

local TAG_NAME = "Water"
local DAMAGE_RATE = 20
local DAMAGE_COOLDOWN = 1

local toxicWaterParams = OverlapParams.new()
toxicWaterParams.FilterType = Enum.RaycastFilterType.Include

local function updateToxicWaterFilter()
	toxicWaterParams.FilterDescendantsInstances = CollectionService:GetTagged(TAG_NAME)
end

updateToxicWaterFilter()

local function createPoisonEffect(character)
	if not character:FindFirstChild("ToxicHighlight") then
		local highlight = Instance.new("Highlight")
		highlight.Name = "ToxicHighlight"
		highlight.Adornee = character
		highlight.FillColor = Color3.fromRGB(0, 85, 0)
		highlight.OutlineColor = Color3.fromRGB(0, 50, 0)
		highlight.FillTransparency = 0.5
		highlight.OutlineTransparency = 1
		highlight.Parent = character
	end
end

local function removePoisonEffect(character)
	local highlight = character:FindFirstChild("ToxicHighlight")
	if highlight then
		highlight:Destroy()
	end
end

local function setupWaterPart(part)
	part.CanCollide = false
	part.Anchored = true
	part.Transparency = 1

	Terrain:FillBlock(part.CFrame, part.Size, Enum.Material.Water)

	part.Destroying:Connect(function()
		Terrain:FillBlock(part.CFrame, part.Size, Enum.Material.Air)
		task.defer(updateToxicWaterFilter)
	end)
end

for _, part in pairs(CollectionService:GetTagged(TAG_NAME)) do
	setupWaterPart(part)
end

CollectionService:GetInstanceAddedSignal(TAG_NAME):Connect(function(part)
	setupWaterPart(part)
	updateToxicWaterFilter()
end)

CollectionService:GetInstanceRemovedSignal(TAG_NAME):Connect(function()
	updateToxicWaterFilter()
end)

local playerDamageTimers = {}

Players.PlayerRemoving:Connect(function(player)
	playerDamageTimers[player] = nil
end)

RunService.Heartbeat:Connect(function(deltaTime)
	for _, player in pairs(Players:GetPlayers()) do
		local character = player.Character
		local humanoid = character and character:FindFirstChild("Humanoid")
		local rootPart = character and character:FindFirstChild("HumanoidRootPart")

		if humanoid and rootPart and humanoid.Health > 0 then
			local isSwimming = humanoid:GetState() == Enum.HumanoidStateType.Swimming
			local isInToxicWater = false

			if isSwimming then
				local partsFound = Workspace:GetPartsInPart(rootPart, toxicWaterParams)
				if #partsFound > 0 then
					isInToxicWater = true
				end
			end

			if isInToxicWater then
				createPoisonEffect(character)
				local currentTimer = playerDamageTimers[player] or 0
				currentTimer = currentTimer + deltaTime

				if currentTimer >= DAMAGE_COOLDOWN then
					humanoid:TakeDamage(DAMAGE_RATE)
					playerDamageTimers[player] = 0
				else
					playerDamageTimers[player] = currentTimer
				end
			else
				removePoisonEffect(character)
				playerDamageTimers[player] = 0
			end
		end
	end
end)