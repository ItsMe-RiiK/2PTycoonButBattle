local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")
local Debris = game:GetService("Debris")

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local NotificationEvent = Remotes:FindFirstChild("Notifications")
local AnnounceRemote = Remotes:FindFirstChild("Airdrop") 

local DiamondTemplate = ServerStorage:WaitForChild("Items"):WaitForChild("Diamond")
local RockModel = Workspace:WaitForChild("Map"):WaitForChild("Cave"):WaitForChild("Rock")

local ServerEvents = ServerStorage:WaitForChild("BindEvent")
local TriggerDiamondEvent = ServerEvents:WaitForChild("Diamond")

local DiamondManager = {}

DiamondManager.CONFIG = {
	NormalReward = 5,
	RareReward = 125,
	NormalSpawnCount = 5,
	RareChance = 5,
	DespawnTime = 600,
}

function DiamondManager:GetAllNodes()
	local nodes = {}
	for _, desc in ipairs(RockModel:GetDescendants()) do
		if desc:IsA("Attachment") then
			table.insert(nodes, desc)
		end
	end
	return nodes
end

function DiamondManager:SpawnDiamond(attachment, isRare)
	local diamond = DiamondTemplate:Clone()
	local reward = isRare and self.CONFIG.RareReward or self.CONFIG.NormalReward

	if isRare then
		diamond.Name = "RareDiamond"
		diamond:ScaleTo(1.1)
	else
		diamond.Name = "Diamond"
	end

	diamond:PivotTo(attachment.WorldCFrame)

	local promptPart = diamond:FindFirstChild("PromptPart")
	local prompt = promptPart and promptPart:FindFirstChildWhichIsA("ProximityPrompt")

	if prompt then
		prompt.ObjectText = isRare and "Rare Diamond" or "Diamond"
		prompt.ActionText = "Claim"
		prompt.HoldDuration = isRare and 8 or 5
		prompt.MaxActivationDistance = 8

		prompt.Triggered:Connect(function(player)
			prompt.Enabled = false
			local playerData = _G.GetPlayerData(player)
			if playerData then
				playerData:AddDiamond(reward)

				if AnnounceRemote then
					AnnounceRemote:FireClient(player, "DiamondCollected", reward)
				end
			end
			diamond:Destroy()
		end)
	end

	local diamondFolder = Workspace:FindFirstChild("Items") or Instance.new("Folder", Workspace)
	diamondFolder.Name = "Items"
	diamond.Parent = diamondFolder 
	Debris:AddItem(diamond, self.CONFIG.DespawnTime)
end

function DiamondManager:TriggerEvent()
	local nodes = self:GetAllNodes()

	if #nodes < self.CONFIG.NormalSpawnCount + 1 then
		return
	end

	for i = #nodes, 2, -1 do
		local j = math.random(i)
		nodes[i], nodes[j] = nodes[j], nodes[i]
	end

	for i = 1, self.CONFIG.NormalSpawnCount do
		self:SpawnDiamond(nodes[i], false)
	end

	local rng = math.random(1, 100)
	local isRareSpawned = false
	if rng <= self.CONFIG.RareChance then
		self:SpawnDiamond(nodes[self.CONFIG.NormalSpawnCount + 1], true)
		isRareSpawned = true
	end

	if AnnounceRemote then
		AnnounceRemote:FireAllClients("DiamondSpawn")
	end
end

function DiamondManager:Init()
	TriggerDiamondEvent.Event:Connect(function(adminName)
		self:TriggerEvent()
	end)

end

return DiamondManager