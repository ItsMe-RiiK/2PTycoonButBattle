local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")
local Debris = game:GetService("Debris")

local NukePartTemplate = ServerStorage:WaitForChild("Items"):WaitForChild("NukeExplosion")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local NukeRemote = Remotes:WaitForChild("Nuke")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local Functions = require(Modules:WaitForChild("Functions"))

local ServerEvents = ServerStorage:WaitForChild("BindEvent")
local TriggerNuke = ServerEvents:WaitForChild("Nuke")
local KillFeedEvent = Remotes:WaitForChild("Fire")

local COUNTDOWN_TIME = 10
local EXPLOSION_DURATION = 3
local LINGER_TIME = 3

local function SpawnNuke(buyerPlayer)
	local victims = {}
	for _, p in pairs(Players:GetPlayers()) do

		local isEnemy = true
		if p == buyerPlayer then
			isEnemy = false
		elseif p.Team and buyerPlayer.Team and p.Team.Name ~= "Neutral" and p.Team == buyerPlayer.Team then
			isEnemy = false
		end

		if isEnemy and
			p.Character and
			p.Character:FindFirstChild("Humanoid") and
			p.Character.Humanoid.Health > 0 then
			table.insert(victims, p)
		end
	end

	NukeRemote:FireAllClients(buyerPlayer.Name, COUNTDOWN_TIME)

	task.wait(COUNTDOWN_TIME)

	local spawnPos = Vector3.new(0.5, 135, 4)
	local mapHex = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("Hexagon")
	if mapHex then
		spawnPos = mapHex.Position
	end

	local explosion = NukePartTemplate:Clone()
	local originalSize = explosion.Size 
	local originalRotation = NukePartTemplate.CFrame.Rotation 

	explosion.Size = Vector3.new(1, 1, 1) 
	explosion.Transparency = 0.5
	explosion.Anchored = true 
	explosion.CanCollide = false 
	explosion.CFrame = CFrame.new(spawnPos) * originalRotation
	explosion.Parent = workspace.Items

	local tweenInfo = TweenInfo.new(EXPLOSION_DURATION, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)
	local tween = TweenService:Create(explosion, tweenInfo, {
		Size = originalSize, 
		Transparency = 0.1 
	})
	tween:Play()

	local sound = explosion:FindFirstChildOfClass("Sound")
	if sound then
		sound:Play()
	end

	task.wait(0.5) 
	local buyerData = _G.GetPlayerData(buyerPlayer)
	local totalKills = 0
	local totalCash = 0

	for _, victim in pairs(victims) do
		task.spawn(function()
			local char = victim.Character
			if char then
				local hum = char:FindFirstChild("Humanoid")
				local hrp = char:FindFirstChild("HumanoidRootPart")

				if hum and hum.Health > 0 then
					hum:SetAttribute("KilledByWeapon", true)
					hum.Health = 0 
					
					local victimData = _G.GetPlayerData(victim)
					if victimData then
						victimData:AddDeaths(1)
						KillFeedEvent:FireClient(victim, "DeathNotif", buyerPlayer.Name)
					end
				end
			end
		end)
		totalKills = totalKills + 1
		local reward = Functions.killReward(buyerPlayer)
		totalCash = totalCash + reward
	end

	if buyerData and totalKills > 0 then
		buyerData:AddKills(totalKills)
		buyerData:AddCash(totalCash)
		if _G.TrackQuest then
			_G.TrackQuest(buyerPlayer, "Kill")
		end
		
		if KillFeedEvent then
			KillFeedEvent:FireClient(buyerPlayer, "NukeSummary", totalKills, totalCash) 
		end
	end

	task.wait(LINGER_TIME)

	local fadeInfo = TweenInfo.new(2)
	local fadeTween = TweenService:Create(explosion, fadeInfo, {Transparency = 1})
	fadeTween:Play()

	fadeTween.Completed:Connect(function()
		explosion:Destroy()
	end)
end

TriggerNuke.Event:Connect(function(player)
	SpawnNuke(player)
end)