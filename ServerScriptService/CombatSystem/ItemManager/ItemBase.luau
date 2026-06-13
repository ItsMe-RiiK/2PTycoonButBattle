local ItemBase = {}
ItemBase.__index = ItemBase

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local CombatUtils = require(script.Parent.Parent:WaitForChild("CombatUtils"))

local SoundFolder = ReplicatedStorage:WaitForChild("Sounds")
local OtherSounds = SoundFolder:WaitForChild("Other")
local ExplosionTemplate = OtherSounds:FindFirstChild("Explosion")
local ThrowTemplate = OtherSounds:FindFirstChild("Throw")

function ItemBase.new(model, itemName, ownerPlayer)
	local self = setmetatable({}, ItemBase)
	self.Model = model
	self.ItemName = itemName
	self.Owner = ownerPlayer
	self.Connections = {}
	self.IsActive = true
	return self
end

function ItemBase:PlayExplosionSound(position)
	if not ExplosionTemplate then
		return
	end
	local soundPart = Instance.new("Part")
	soundPart.Name = "ExplosionAudio"
	soundPart.Transparency = 1
	soundPart.CanCollide = false
	soundPart.Anchored = true
	soundPart.Position = position
	soundPart.Parent = workspace.Items

	local sound = ExplosionTemplate:Clone()
	sound.Parent = soundPart
	sound:Play()
	Debris:AddItem(soundPart, sound.TimeLength)
end

function ItemBase:Explode(position, radius, damage, weaponType)
	if not self.IsActive then
		return
	end

	self:PlayExplosionSound(position)

	local explosion = Instance.new("Explosion")
	explosion.Position = position
	explosion.Visible = true
	explosion.BlastRadius = 0
	explosion.Parent = workspace.Items

	local params = OverlapParams.new()
	params.FilterDescendantsInstances = {self.Model}
	params.FilterType = Enum.RaycastFilterType.Exclude

	local parts = workspace:GetPartBoundsInRadius(position, radius, params)
	local hitHumanoids = {}

	for _, part in pairs(parts) do
		local char = part.Parent
		if not char then
			continue
		end

		local hum = char:FindFirstChild("Humanoid")

		if CollectionService:HasTag(char, "Enemy") or CollectionService:HasTag(char, "Trap") then
			local mech = char:FindFirstChild("Mechanism") or char:FindFirstChild("Humanoid")
			if mech then
				mech:TakeDamage(damage)
			end
		end

		if hum and hum.Health > 0 and not hitHumanoids[hum] then
			local targetPlayer = Players:GetPlayerFromCharacter(char)

			if CombatUtils.canDamage(self.Owner, targetPlayer) then
				hitHumanoids[hum] = true
				local wasAlive = hum.Health > 0
				hum:SetAttribute("Combat", tick())
				hum:TakeDamage(damage)

				if wasAlive and hum.Health <= 0 then
					CombatUtils.HandleKill(self.Owner, hum, weaponType)
				end
			end
		end
	end
	self:Destroy()
end

function ItemBase:Destroy()
	if not self.IsActive then
		return
	end
	self.IsActive = false

	for _, conn in ipairs(self.Connections) do
		if conn.Connected then
			conn:Disconnect()
		end
	end
	self.Connections = {}

	if self.Model and self.Model.Parent then
		self.Model:Destroy()
	end
end

return ItemBase