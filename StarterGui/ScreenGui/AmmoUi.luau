local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Player = Players.LocalPlayer
local PlayerGui = Player:WaitForChild("PlayerGui")
local ScreenGui = PlayerGui:WaitForChild("ScreenGui") 

local AmmoContainer = ScreenGui:WaitForChild("Ammo", 10)
local FiniteFrame = AmmoContainer:WaitForChild("Finite")
local InfiniteFrame = AmmoContainer:WaitForChild("Infinite")

local GunsModule = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Guns"))

local currentTool = nil
local connections = {} 

local function updateAmmoUI()
	if not currentTool then
		return
	end

	local isReloading = currentTool:GetAttribute("Reloading")
	local isDual = currentTool:GetAttribute("IsDualMode")

	local ammoObj = currentTool:FindFirstChild("Ammo")
	local dualAmmoObj = currentTool:FindFirstChild("dual_ammo") 
	local totalAmmoObj = currentTool:FindFirstChild("totalAmmo")

	local displayCur = 0
	local displayTot = totalAmmoObj and totalAmmoObj.Value or 0

	if isDual and dualAmmoObj then
		displayCur = dualAmmoObj.Value
	else
		displayCur = ammoObj and ammoObj.Value or 0
	end

	if FiniteFrame.Visible then
		local label = FiniteFrame:FindFirstChild("TextLabel")
		if label then
			if isReloading then
				label.Text = "Reloading..."
			else
				label.Text = displayCur .. "/" .. displayTot
			end
		end
	end

	if InfiniteFrame.Visible then
		local label = InfiniteFrame:FindFirstChild("TextLabel")
		if label then
			if isReloading then
				label.Text = "Reloading..."
			else
				label.Text = displayCur .. "/"
			end
		end
	end
end

local function clearConnections()
	for _, c in pairs(connections) do
		c:Disconnect()
	end
	connections = {} 
end

local function resetAmmoUI()
	AmmoContainer.Visible = false
	FiniteFrame.Visible = false
	InfiniteFrame.Visible = false
end

local function onEquip(tool)
	if not GunsModule[tool.Name] then
		resetAmmoUI()
		return 
	end

	currentTool = tool
	clearConnections()

	AmmoContainer.Visible = true

	local ammoVal = tool:WaitForChild("Ammo", 5)
	if currentTool ~= tool then
		return
	end
	if not ammoVal then
		return
	end

	local totalAmmoVal = tool:FindFirstChild("totalAmmo")
	if totalAmmoVal then
		FiniteFrame.Visible = true
		InfiniteFrame.Visible = false
		table.insert(connections, totalAmmoVal.Changed:Connect(updateAmmoUI))
	else
		FiniteFrame.Visible = false
		InfiniteFrame.Visible = true
	end

	table.insert(connections, ammoVal.Changed:Connect(updateAmmoUI)) 

	local dualAmmoVal = tool:FindFirstChild("dual_ammo")
	if dualAmmoVal then
		table.insert(connections, dualAmmoVal.Changed:Connect(updateAmmoUI))
	end

	table.insert(connections, tool:GetAttributeChangedSignal("IsDualMode"):Connect(updateAmmoUI))

	table.insert(connections, tool:GetAttributeChangedSignal("Reloading"):Connect(updateAmmoUI))

	updateAmmoUI()
end

local function onUnequip()
	currentTool = nil
	clearConnections()
	resetAmmoUI()
end

local function SetupCharacter(char)
	resetAmmoUI()
	for _, c in pairs(char:GetChildren()) do
		if c:IsA("Tool") then
			onEquip(c)
		end
	end
	
	char.ChildAdded:Connect(function(child) 
		if child:IsA("Tool") then
			onEquip(child)
		end
	end)
	
	char.ChildRemoved:Connect(function(child) 
		if child == currentTool then
			onUnequip()
		end
	end)
end

if Player.Character then
	SetupCharacter(Player.Character)
end
Player.CharacterAdded:Connect(SetupCharacter)