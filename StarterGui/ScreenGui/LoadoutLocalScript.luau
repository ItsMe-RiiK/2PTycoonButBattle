local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local LoadoutSystem = Remotes:WaitForChild("Loadout")
local ToolsImage = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("ToolsImage"))
local NotificationEvent = Remotes:WaitForChild("Notifications")

local LoadoutFrame = script.Parent
local ScreenGui = LoadoutFrame.Parent
local WeaponsFrame = ScreenGui:WaitForChild("Weapons")

local ButtonsFrame = LoadoutFrame:WaitForChild("Buttons")
local EquipBtn = ButtonsFrame:WaitForChild("Equip")
local ResetBtn = ButtonsFrame:WaitForChild("Reset")
local CloseLoadoutBtn = LoadoutFrame:WaitForChild("Close")
local ItemsScroll = LoadoutFrame:WaitForChild("Items")

local WeaponsInnerFrame = WeaponsFrame:WaitForChild("Frame")
local WeaponsScroll = WeaponsInnerFrame:WaitForChild("ScrollingFrame")
local WeaponsTemplate = WeaponsScroll:WaitForChild("Template")
local CloseWeaponsBtn = WeaponsInnerFrame:WaitForChild("Close")

local currentSelectingSlot = nil

local slotConnections = {}

local function UpdateSlot(slotIndex, isUnlocked, weaponName, price)
	local slot = ItemsScroll:FindFirstChild("Slot" .. slotIndex)
	if not slot then
		return
	end

	local addBtn = slot:WaitForChild("Add")
	local diamondsBtn = slot:WaitForChild("Diamonds")
	local removBtn = slot:WaitForChild("Remov")
	local lockedImg = slot:WaitForChild("Locked")
	local titleLbl = slot:WaitForChild("title")

	local vpFrame = slot:WaitForChild("ViewportFrame")

	addBtn.Visible = false
	diamondsBtn.Visible = false
	removBtn.Visible = false
	lockedImg.Visible = false
	titleLbl.Visible = false
	vpFrame.Visible = false

	for _, child in ipairs(vpFrame:GetChildren()) do
		child:Destroy()
	end

	if slotConnections[slotIndex] then
		for _, conn in ipairs(slotConnections[slotIndex]) do
			conn:Disconnect()
		end
	end
	slotConnections[slotIndex] = {}

	if not isUnlocked then
		lockedImg.Visible = true
		diamondsBtn.Visible = true
		titleLbl.Visible = true
		titleLbl.Text = "Locked"

		table.insert(slotConnections[slotIndex], diamondsBtn.MouseButton1Click:Connect(function()
			local success = LoadoutSystem:InvokeServer("UnlockSlot", slotIndex)
			if success then
				RefreshUI()
				NotificationEvent:Fire("SlotUnlocked", price)
			end
		end))

	elseif weaponName and weaponName ~= "" then
		removBtn.Visible = true
		titleLbl.Visible = true
		titleLbl.Text = weaponName
		vpFrame.Visible = true

		local uiWeapons = ReplicatedStorage:FindFirstChild("UIWeapons")
		local weaponModel = uiWeapons and uiWeapons:FindFirstChild(weaponName)

		if weaponModel then
			local clone = weaponModel:Clone()
			clone.Parent = vpFrame

			local camera = Instance.new("Camera")
			vpFrame.CurrentCamera = camera
			camera.Parent = vpFrame

			local cframe, size = clone:GetBoundingBox()
			local maxDim = math.max(size.X, size.Y, size.Z)

			local imgData = ToolsImage[weaponName]

			local rotX = imgData and imgData.rotX or 0
			local rotY = imgData and imgData.rotY or 90 
			local rotZ = imgData and imgData.rotZ or 0

			clone:PivotTo(cframe * CFrame.Angles(math.rad(rotX), math.rad(rotY), math.rad(rotZ)))

			local newCFrame = clone:GetBoundingBox()
			local scale = imgData and imgData.scale or 0.8
			local offset = Vector3.new(0, 0, maxDim * 1 / scale) 

			camera.CFrame = CFrame.lookAt(newCFrame.Position + offset, newCFrame.Position)
			camera.FieldOfView = 40
		end
		table.insert(slotConnections[slotIndex], removBtn.MouseButton1Click:Connect(function()
			LoadoutSystem:InvokeServer("RemoveWeapon", slotIndex)
			RefreshUI()
		end))
	else
		addBtn.Visible = true
		titleLbl.Visible = true 
		titleLbl.Text = "Empty"

		table.insert(slotConnections[slotIndex], addBtn.MouseButton1Click:Connect(function()
			currentSelectingSlot = slotIndex
			OpenWeaponsMenu()
		end))
	end
end

function RefreshUI()
	local serverData = LoadoutSystem:InvokeServer("GetData")
	local loadout = serverData.Loadout
	local unlockedSlots = serverData.UnlockedSlots

	local prices = { [4]=100, [5]=150, [6]=200, [7]=350, [8]=500, [9]=750 }

	for i = 1, 9 do
		local isUnlocked = (i <= unlockedSlots)
		local weaponName = loadout[tostring(i)]
		UpdateSlot(i, isUnlocked, weaponName, prices[i])
	end
end

function OpenWeaponsMenu()
	WeaponsFrame.Visible = true

	for _, child in ipairs(WeaponsScroll:GetChildren()) do
		if child:IsA("Frame") and child ~= WeaponsTemplate then
			child:Destroy()
		end
	end

	local unlockedWeapons = LoadoutSystem:InvokeServer("GetUnlockedWeapons")
	local serverData = LoadoutSystem:InvokeServer("GetData")
	local currentLoadout = serverData.Loadout

	local equippedWeapons = {}
	for _, wName in pairs(currentLoadout) do
		equippedWeapons[wName] = true
	end

	for _, weaponName in ipairs(unlockedWeapons) do
		if not equippedWeapons[weaponName] then
			local newBtn = WeaponsTemplate:Clone()
			newBtn.Name = weaponName
			newBtn.Visible = true
			newBtn.Parent = WeaponsScroll

			local innerFrame = newBtn:WaitForChild("Frame")
			innerFrame:WaitForChild("TextLabel").Text = weaponName

			innerFrame:WaitForChild("Button").MouseButton1Click:Connect(function()
				if currentSelectingSlot then
					LoadoutSystem:InvokeServer("SaveWeapon", currentSelectingSlot, weaponName)
					WeaponsFrame.Visible = false
					RefreshUI()
				end
			end)
		end
	end
end

EquipBtn.MouseButton1Click:Connect(function()
	local succes = LoadoutSystem:InvokeServer("EquipLoadout")
	if succes then
		NotificationEvent:Fire("LoadoutEquipped")
	end
end)

ResetBtn.MouseButton1Click:Connect(function()
	local succes = LoadoutSystem:InvokeServer("ResetLoadout")
	if succes then
		RefreshUI()
		NotificationEvent:Fire("LoadoutReset")
	end
end)

CloseLoadoutBtn.MouseButton1Click:Connect(function()
	LoadoutFrame.Visible = false
end)

CloseWeaponsBtn.MouseButton1Click:Connect(function()
	WeaponsFrame.Visible = false
end)

LoadoutSystem.OnClientInvoke = function(action)
	if action == "OpenUI" then
		LoadoutFrame.Visible = true
		RefreshUI()
	end
end