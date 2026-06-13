local Players = game:GetService("Players")

local function setupPlayerActor(player)
	local actor = Instance.new("Actor")
	actor.Name = "Worker" .. player.Name

	local targetValue = Instance.new("ObjectValue")
	targetValue.Name = "TargetPlayer"
	targetValue.Value = player
	targetValue.Parent = actor

	local worker = script:WaitForChild("Worker"):Clone()
	worker.Parent = actor
	worker.Disabled = false

	actor.Parent = script 
end

Players.PlayerAdded:Connect(setupPlayerActor)

Players.PlayerRemoving:Connect(function(player)
	local actor = script:FindFirstChild("Worker" .. player.Name)
	if actor then
		actor:Destroy()
	end
end)