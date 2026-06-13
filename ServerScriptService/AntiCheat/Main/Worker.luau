-- let this script disable (will be enabled by main script when game started)
local RunService = game:GetService("RunService")
local player = script.Parent:WaitForChild("TargetPlayer").Value

local AntiMovement = require(script.Parent.Parent:WaitForChild("AntiMovement"))
local AntiFly = require(script.Parent.Parent:WaitForChild("AntiFly"))
local AntiJump = require(script.Parent.Parent:WaitForChild("AntiBypassJumpCooldown"))

local systems = {
	Movement = AntiMovement.new(player),
	Fly = AntiFly.new(player),
	Jump = AntiJump.new(player)
}

RunService.Heartbeat:ConnectParallel(function(dt)
	local char = player.Character
	if char and char.Parent and not char:GetAttribute("IsRespawning") then
		local hum = char:FindFirstChild("Humanoid")
		local root = char:FindFirstChild("HumanoidRootPart")

		if hum and root and hum.Health > 0 then
			if systems.Movement then
				systems.Movement:Update(dt, char, hum, root)
			end

			if systems.Fly then
				systems.Fly:Update(dt, char, hum, root)
			end

			if systems.Jump then
				systems.Jump:Update(dt, char, hum, root)
			end
		end
	end
end)