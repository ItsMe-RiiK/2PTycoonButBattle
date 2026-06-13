local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local ContextActionService = game:GetService("ContextActionService")

local Player = Players.LocalPlayer
local Camera = workspace.CurrentCamera
local PlayerGui = script.Parent 
local GunModules = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Guns"))

local ShootBtn = PlayerGui:WaitForChild("Shoot")
local ZoomBtn = PlayerGui:WaitForChild("Zoom")
local ReloadBtn = PlayerGui:WaitForChild("Reload")

ShootBtn.Active = false 
ZoomBtn.Active = true   
ZoomBtn.Modal = true    

local currentTool = nil
local Character = Player.Character or Player.CharacterAdded:Wait()
local Humanoid = Character:WaitForChild("Humanoid")
local RootPart = Character:WaitForChild("HumanoidRootPart")

local currentShootInput = nil
local wasHoldingGun = false

local OFFSET_TPS = Vector3.new(2.2, 0.5, 0) 
local OFFSET_FPS = Vector3.new(0, 0, 0)      

local ROTATION_SPEED = 20 
local isZoomed = false 

local charConnections = {}

local function isTouchDevice()
	return UserInputService.TouchEnabled
end

pcall(function()
	ContextActionService:UnbindAction("shootAction")
end)

local function toggleScopeMode(active)
	isZoomed = active
	local isSniper = false
	if currentTool and GunModules[currentTool.Name] then
		isSniper = GunModules[currentTool.Name].weaponType == "Sniper"
	end

	if active then
		Player.CameraMinZoomDistance = 0.5
		Player.CameraMaxZoomDistance = 0.5
		if isSniper and Humanoid then
			Humanoid.CameraOffset = Vector3.new(0, 0, 0)
		end
	else
		Player.CameraMinZoomDistance = 0.5 
		Player.CameraMaxZoomDistance = 128
	end
	if currentTool then
		currentTool:SetAttribute("MobileAim", active)
	end
end

local function updateButtons()
	if not isTouchDevice() then
		PlayerGui.Visible = false
		return
	end

	local tool = Character:FindFirstChildWhichIsA("Tool")
	currentTool = tool 

	if tool and GunModules[tool.Name] then
		wasHoldingGun = true
		local gunConfig = GunModules[tool.Name]
		PlayerGui.Visible = true
		ShootBtn.Visible = true
		ReloadBtn.Visible = true 
		ZoomBtn.Visible = (gunConfig.scope == true)

		if Humanoid then
			Humanoid.AutoRotate = false
		end

		tool:SetAttribute("MobileFiring", false)
		tool:SetAttribute("MobileReload", false)
		tool:SetAttribute("MobileAim", false)
		currentShootInput = nil
		ShootBtn.ImageTransparency = 0
	else
		PlayerGui.Visible = false
		toggleScopeMode(false) 
		currentShootInput = nil

		if wasHoldingGun then
			wasHoldingGun = false
			task.defer(function()
				if Humanoid and not Character:FindFirstChildWhichIsA("Tool") then
					Humanoid.AutoRotate = true 
					TweenService:Create(Humanoid, TweenInfo.new(0.5), {CameraOffset = Vector3.new(0,0,0)}):Play()
				end
			end)
		end
	end
end

local function setupCharacter(newChar)
	Character = newChar
	Humanoid = newChar:WaitForChild("Humanoid")
	RootPart = newChar:WaitForChild("HumanoidRootPart")
	isZoomed = false

	-- Bersihkan koneksi lama jika ada
	for _, conn in ipairs(charConnections) do
		conn:Disconnect()
	end
	table.clear(charConnections)

	-- Buat koneksi baru untuk karakter baru
	table.insert(charConnections, Character.ChildAdded:Connect(updateButtons))
	table.insert(charConnections, Character.ChildRemoved:Connect(updateButtons))

	-- Reset state senjata jika player mati saat menembak/reload
	table.insert(charConnections, Humanoid.Died:Connect(function()
		if currentTool then
			currentTool:SetAttribute("MobileFiring", false)
			currentTool:SetAttribute("MobileReload", false)
		end
		currentTool = nil
		wasHoldingGun = false
	end))

	updateButtons()
end

-- Inisialisasi awal karakter
setupCharacter(Character)
Player.CharacterAdded:Connect(setupCharacter)

UserInputService:GetPropertyChangedSignal("TouchEnabled"):Connect(updateButtons)

RunService:BindToRenderStep("MobileCameraLogic", Enum.RenderPriority.Camera.Value + 10, function(dt)
	if not PlayerGui.Visible or not Character or not Humanoid or not RootPart or not currentTool or Humanoid.Health <= 0 then
		return
	end

	local camDist = (Camera.CFrame.Position - Camera.Focus.Position).Magnitude
	local targetOffset
	if isZoomed or camDist < 1.0 then
		targetOffset = OFFSET_FPS 
		Humanoid.AutoRotate = false
	else
		targetOffset = OFFSET_TPS 
	end
	Humanoid.CameraOffset = Humanoid.CameraOffset:Lerp(targetOffset, 0.5)

	local camLook = Camera.CFrame.LookVector
	local lookTarget = CFrame.lookAt(RootPart.Position, RootPart.Position + Vector3.new(camLook.X, 0, camLook.Z))
	RootPart.CFrame = RootPart.CFrame:Lerp(lookTarget, dt * ROTATION_SPEED)
end)


ShootBtn.InputBegan:Connect(function(input)
	if (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) and currentTool then
		if currentShootInput == nil then
			currentShootInput = input 
			ShootBtn.ImageTransparency = 0.5
			currentTool:SetAttribute("MobileFiring", true)
		end
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input == currentShootInput then
		currentShootInput = nil 
		ShootBtn.ImageTransparency = 0
		if currentTool then
			currentTool:SetAttribute("MobileFiring", false)
		end
	end
end)


ReloadBtn.InputBegan:Connect(function(input)
	if (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) and currentTool then
		currentTool:SetAttribute("MobileReload", true)
	end
end)

ReloadBtn.InputEnded:Connect(function(input)
	if (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) and currentTool then
		currentTool:SetAttribute("MobileReload", false)
	end
end)

ZoomBtn.InputBegan:Connect(function(input)
	if (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) and currentTool then
		local newState = not isZoomed
		toggleScopeMode(newState) 
	end
end)

local function updateUiSize()
	if PlayerGui.Visible and PlayerGui.Parent then
		local viewportSize = Camera.ViewportSize
		local size = 120
		if viewportSize.X < 500 or viewportSize.Y < 500 then
			size = 70
		end
		PlayerGui.Size = UDim2.new(0, size, 0, size)
		PlayerGui.Position = UDim2.new(1, -(size * 1.5 + 20), 1, -(size * 1.5 + 20))
	end
end

local globalUiConnections = {}
table.insert(globalUiConnections, Camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateUiSize))
table.insert(globalUiConnections, PlayerGui:GetPropertyChangedSignal("Visible"):Connect(updateUiSize))
updateUiSize()

script.Destroying:Connect(function()
	for _, conn in ipairs(globalUiConnections) do
		if conn.Connected then
			conn:Disconnect()
		end
	end
	table.clear(globalUiConnections)
end)