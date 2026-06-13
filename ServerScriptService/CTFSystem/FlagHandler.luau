local RunService = game:GetService("RunService")

local FlagClass = require(script:WaitForChild("FlagClass"))

local map = workspace:WaitForChild("Flag")

local flags = {
	FlagClass.new(map:WaitForChild("HillFlag")),
	FlagClass.new(map:WaitForChild("UndergroundFlag")),
}

RunService.Heartbeat:Connect(function(dt)
	for _, flag in ipairs(flags) do
		flag:Update(dt)
	end
end)
