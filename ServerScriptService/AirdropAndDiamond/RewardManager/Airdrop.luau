local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local Workspace = game:GetService("Workspace")
local ServerStorage = game:GetService("ServerStorage")
local CollectionService = game:GetService("CollectionService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Functions = require(Modules:WaitForChild("Functions"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local AnnounceRemote = Remotes:FindFirstChild("Airdrop")

local ServerEvents = ServerStorage:WaitForChild("BindEvent")
local TriggerRainEvent = ServerEvents:WaitForChild("Airdrop")
local ToolsFolder = ServerStorage:WaitForChild("Tools")

local AirdropTemplate = ReplicatedStorage:WaitForChild("Items"):WaitForChild("Airdrop")
local LandingZone = Workspace:WaitForChild("Map"):WaitForChild("Hexagon")

local AirdropManager = {}

AirdropManager.CONFIG = {
	DespawnTime = 300,
	FallSpeed = 10,
	RewardDuration = 300,
	MinCash = 5000,
	SpawnAreaScale = 1,

	RewardTools = {
		"SPAS12",
		"SuperPistol",
		"M82A1",
		"T77",
		"SAR"
	},
}

function AirdropManager:GetRandomPosition()
	local size = LandingZone.Size
	local pos = LandingZone.Position

	local safeX = (size.X / 2) * self.CONFIG.SpawnAreaScale
	local safeZ = (size.Z / 2) * self.CONFIG.SpawnAreaScale

	local randomX = math.random(-safeX, safeX)
	local randomZ = math.random(-safeZ, safeZ)
	local startPos = Vector3.new(pos.X + randomX, pos.Y + 400, pos.Z + randomZ)

	local rayOrigin = startPos
	local rayDirection = Vector3.new(0, -600, 0) 

	local groundParams = RaycastParams.new()
	groundParams.FilterType = Enum.RaycastFilterType.Exclude

	local ignoreList = {}
	local tycoons = Workspace:FindFirstChild("Tycoons")
	local airdrops = Workspace:FindFirstChild("Airdrops")

	if tycoons then
		table.insert(ignoreList, tycoons)
	end
	
	if airdrops then
		table.insert(ignoreList, airdrops)
	end

	for _, spawnLoc in ipairs(CollectionService:GetTagged("SpawnNeutral")) do
		table.insert(ignoreList, spawnLoc)
		if spawnLoc.Parent and spawnLoc.Parent:IsA("Folder") then
			table.insert(ignoreList, spawnLoc.Parent)
		end
	end

	groundParams.FilterDescendantsInstances = ignoreList

	local result = Workspace:Raycast(rayOrigin, rayDirection, groundParams)

	if result then
		return startPos, result.Position
	else
		return startPos, Vector3.new(startPos.X, pos.Y + (size.Y/2), startPos.Z) 
	end
end

function AirdropManager:SpawnAirdrop(isSilent)
	if not isSilent then
		AnnounceRemote:FireAllClients()
	end

	local drop = AirdropTemplate:Clone()
	drop.Name = "Airdrop"

	local dropFolder = Workspace:FindFirstChild("Items")
	drop.Parent = dropFolder

	local startPos, endPos = self:GetRandomPosition()
	drop:PivotTo(CFrame.new(startPos))

	for _, v in pairs(drop:GetDescendants()) do
		if v:IsA("BasePart") then
			v.Anchored = true
			v.CanCollide = false 
			v.CollisionGroup = "AirDrop"
		end
	end

	local supplies = drop:FindFirstChild("Supplies")

	local promptPart = nil
	if supplies then
		promptPart = supplies:FindFirstChild("Promt") or supplies:FindFirstChild("Prompt") or supplies:FindFirstChild("Touch")
	end

	local prompt = promptPart and promptPart:FindFirstChildOfClass("ProximityPrompt")
	if prompt then
		prompt.Enabled = false
		prompt.MaxActivationDistance = 8
		prompt.HoldDuration = 7
	end

	if supplies then
		local lightPart = supplies:FindFirstChild("Light")
		if lightPart then
			task.spawn(function()
				while drop.Parent do
					lightPart.Color = Color3.fromRGB(85, 255, 0)
					lightPart.Material = Enum.Material.Neon
					task.wait(1)
					if not drop.Parent then
						break
					end
					lightPart.Color = Color3.fromRGB(255, 0, 0)
					lightPart.Material = Enum.Material.Neon
					task.wait(1)
				end
			end)
		end
	end

	local distance = (startPos - endPos).Magnitude
	local duration = distance / self.CONFIG.FallSpeed

	local mainPart = drop.PrimaryPart
	if not mainPart and supplies then
		mainPart = supplies:FindFirstChildWhichIsA("BasePart")
	end

	if mainPart then
		local startCFrame = drop:GetPivot()

		for _, v in pairs(drop:GetDescendants()) do
			if v:IsA("BasePart") then
				if v ~= mainPart then
					local weld = Instance.new("WeldConstraint")
					weld.Part0 = mainPart
					weld.Part1 = v
					weld.Parent = mainPart
				end
				v.Anchored = false
				if supplies and v:IsDescendantOf(supplies) then
					v.CanCollide = true
				else
					v.CanCollide = false 
				end
			end
		end

		local attachment = Instance.new("Attachment")
		attachment.Parent = mainPart

		local linearVelocity = Instance.new("LinearVelocity")
		linearVelocity.Attachment0 = attachment
		linearVelocity.MaxForce = mainPart.AssemblyMass * 5000 
		linearVelocity.VectorVelocity = Vector3.new(0, -self.CONFIG.FallSpeed, 0)
		linearVelocity.RelativeTo = Enum.ActuatorRelativeTo.World
		linearVelocity.Parent = mainPart

		local alignOrientation = Instance.new("AlignOrientation")
		alignOrientation.Mode = Enum.OrientationAlignmentMode.OneAttachment
		alignOrientation.Attachment0 = attachment
		alignOrientation.CFrame = startCFrame 
		alignOrientation.MaxTorque = math.huge
		alignOrientation.Responsiveness = 200
		alignOrientation.Parent = mainPart

		task.spawn(function()
			task.wait(0.5)

			local ignoreList = {drop}
			local tycoons = Workspace:FindFirstChild("Tycoons")
			local airdropsFolder = Workspace:FindFirstChild("Airdrops")

			if tycoons then
				table.insert(ignoreList, tycoons)
			end
			if airdropsFolder then
				table.insert(ignoreList, airdropsFolder)
			end

			for _, spawnLoc in ipairs(CollectionService:GetTagged("SpawnNeutral")) do
				table.insert(ignoreList, spawnLoc)
				if spawnLoc.Parent and spawnLoc.Parent:IsA("Folder") then
					table.insert(ignoreList, spawnLoc.Parent)
				end
			end

			local rayParams = RaycastParams.new()
			rayParams.FilterType = Enum.RaycastFilterType.Exclude
			rayParams.FilterDescendantsInstances = ignoreList

			local lastY = mainPart.Position.Y
			local stuckTime = 0

			while drop.Parent do
				task.wait(0.1)
				local hit = Workspace:Raycast(mainPart.Position, Vector3.new(0, -15, 0), rayParams)

				if hit then
					break
				end

				if math.abs(mainPart.Position.Y - lastY) < 0.2 then
					stuckTime = stuckTime + 0.1
					if stuckTime >= 0.5 then
						break
					end
				else
					stuckTime = 0
				end
				lastY = mainPart.Position.Y
			end

			if not drop.Parent then
				return
			end

			linearVelocity:Destroy()
			alignOrientation:Destroy()
			attachment:Destroy()

			mainPart.AssemblyLinearVelocity = Vector3.zero
			mainPart.AssemblyAngularVelocity = Vector3.zero

			local chute = drop:FindFirstChild("Chute")
			if chute then
				for _, part in pairs(chute:GetDescendants()) do
					if part:IsA("BasePart") then
						TweenService:Create(part, TweenInfo.new(0.5), {Transparency = 1}):Play()
					end
				end
				task.delay(0.5, function()
					if chute then
						chute:Destroy()
					end
				end)
			end

			if prompt then
				prompt.Enabled = true
			end
		end)
	end

	if prompt then
		prompt.Triggered:Connect(function(player)
			if not drop.Parent then
				return
			end
			prompt.Enabled = false
			prompt.MaxActivationDistance = 8
			prompt.HoldDuration = 7

			local playerData = _G.GetPlayerData(player) 
			if playerData then
				local mps = Functions.getBaseMPS(player)
				local cashReward = math.floor(mps * 10)

				playerData:AddCash(cashReward)

				if #self.CONFIG.RewardTools > 0 then
					local availableTools = {}
					for _, toolName in ipairs(self.CONFIG.RewardTools) do
						local hasTool = false
						if player.Backpack:FindFirstChild(toolName) or (player.Character and player.Character:FindFirstChild(toolName)) then
							hasTool = true
						end
						if not hasTool then
							table.insert(availableTools, toolName)
						end
					end

					if #availableTools > 0 then
						local randomToolName = availableTools[math.random(1, #availableTools)]
						local toolTemplate = ToolsFolder:FindFirstChild(randomToolName)

						if toolTemplate and toolTemplate:IsA("Tool") then
							local newTool = toolTemplate:Clone()
							newTool.Parent = player.Backpack
						end
					end
				end
				AnnounceRemote:FireClient(player, "Claimed", cashReward)
			end
			if _G.TrackQuest then
				_G.TrackQuest(player, "Airdrop")
			end
			drop:Destroy()
		end)
	end
	Debris:AddItem(drop, self.CONFIG.DespawnTime + duration)
end

function AirdropManager:Init()
	TriggerRainEvent.Event:Connect(function(buyerName)
		AnnounceRemote:FireAllClients("RainStart", buyerName)
		task.spawn(function()
			for i = 1, 8 do
				task.spawn(function()
					self:SpawnAirdrop(true) 
				end)
				task.wait(math.random(2, 5) / 10) 
			end
		end)
	end)
end

return AirdropManager