local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Folder = ServerScriptService:WaitForChild("CombatSystem")
local CombatUtils = require(Folder:WaitForChild("CombatUtils"))

local ItemBase = require(script.Parent)

local Spikes = setmetatable({}, ItemBase)
Spikes.__index = Spikes

function Spikes.new(model, ownerPlayer)
	local self = ItemBase.new(model, "Spikes", ownerPlayer)
	setmetatable(self, Spikes)

	self.Config = { 
		DamageRate = 1, 
		BaseDamage = 2, 
		HpPercent = 0.05, 
		SlowSpeed = 10, 
		Lifetime = 300 
	}

	self:Setup()
	return self
end

function Spikes:Setup()
	local cfg = self.Config
	local hitboxPart = self.Model:FindFirstChild("Hitbox") or self.Model.PrimaryPart
	if not hitboxPart then
		return
	end

	for _, part in pairs(self.Model:GetDescendants()) do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
		end
	end
	CollectionService:AddTag(self.Model, "Trap")

	task.spawn(function()
		local activeVictims = {} 
		local params = OverlapParams.new()
		params.FilterDescendantsInstances = {self.Model}
		params.FilterType = Enum.RaycastFilterType.Exclude

		while self.IsActive and self.Model and self.Model.Parent do
			local parts = workspace:GetPartBoundsInBox(hitboxPart.CFrame, hitboxPart.Size, params)
			local currentVisitors = {}

			for _, part in pairs(parts) do
				local char = part.Parent
				local hum = char:FindFirstChild("Humanoid")

				if hum and hum.Health > 0 then
					local player = Players:GetPlayerFromCharacter(char)

					if CombatUtils.canDamage(self.Owner, player) then
						currentVisitors[hum] = true

						if not activeVictims[hum] then
							activeVictims[hum] = { LastDamage = 0, OriginalSpeed = hum.WalkSpeed }
							if hum.WalkSpeed > cfg.SlowSpeed then
								activeVictims[hum].OriginalSpeed = hum.WalkSpeed
								hum.WalkSpeed = cfg.SlowSpeed
							end
						end

						local data = activeVictims[hum]
						if tick() - data.LastDamage >= cfg.DamageRate then
							data.LastDamage = tick()
							local totalDamage = cfg.BaseDamage + (hum.MaxHealth * cfg.HpPercent)

							local wasAlive = hum.Health > 0
							hum:SetAttribute("Combat", tick())
							hum:TakeDamage(totalDamage)

							if wasAlive and hum.Health <= 0 and self.Owner then
								CombatUtils.HandleKill(self.Owner, hum, "Spikes")
							end
						end

						if hum.WalkSpeed > cfg.SlowSpeed then
							hum.WalkSpeed = cfg.SlowSpeed
						end
					end
				end
			end

			for hum, data in pairs(activeVictims) do
				if not currentVisitors[hum] or hum.Health <= 0 then
					if hum.Health > 0 and hum.WalkSpeed == cfg.SlowSpeed then
						hum.WalkSpeed = data.OriginalSpeed
					end
					activeVictims[hum] = nil
				end
			end

			task.wait(0.1)
		end

		for hum, data in pairs(activeVictims) do
			if hum.Health > 0 and hum.WalkSpeed == cfg.SlowSpeed then
				hum.WalkSpeed = data.OriginalSpeed
			end
		end
	end)

	task.delay(cfg.Lifetime, function()
		self:Destroy()
	end)
end

return Spikes