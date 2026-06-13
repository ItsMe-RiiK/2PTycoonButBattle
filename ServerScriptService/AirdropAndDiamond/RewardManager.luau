local AirdropManager = require(script:WaitForChild("Airdrop"))
local DiamondManager = require(script:WaitForChild('Diamond'))

AirdropManager:Init()
DiamondManager:Init()

local EVENT_INTERVAL = 300
local nextEventIsAirdrop = true

task.spawn(function()
	while true do
		task.wait(EVENT_INTERVAL)
		if nextEventIsAirdrop then
			AirdropManager:SpawnAirdrop(false)
		else
			DiamondManager:TriggerEvent()
		end
		nextEventIsAirdrop = not nextEventIsAirdrop
	end
end)