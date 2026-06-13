local Players = game:GetService("Players")

local WeaponClass = require(script:WaitForChild('WeaponClass'))

local ActiveWeapons = {}

local function setupTool(tool, player)
	if not tool:IsA("Tool") or tool:GetAttribute("Connected") then
		return
	end
	tool:SetAttribute("Connected", true)

	local weaponObject = WeaponClass.new(tool, player)
	if weaponObject then
		ActiveWeapons[tool] = weaponObject
		tool.Destroying:Connect(function()
			weaponObject:Destroy()
			ActiveWeapons[tool] = nil
		end)
	end
end

Players.PlayerAdded:Connect(function(player)
	player.CharacterAdded:Connect(function(char)
		char.ChildAdded:Connect(function(child)
			setupTool(child, player)
		end)
		player.Backpack.ChildAdded:Connect(function(child)
			setupTool(child, player)
		end)

		for _, t in ipairs(player.Backpack:GetChildren()) do
			setupTool(t, player)
		end
	end)
end)