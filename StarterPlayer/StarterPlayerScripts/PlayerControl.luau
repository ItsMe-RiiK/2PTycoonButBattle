local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")
local Chat = game:GetService("Chat")
local Workspace = game:GetService("Workspace")
local Camera = Workspace.CurrentCamera

local LocalPlayer = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Fire = Remotes:WaitForChild("WujudAsli")
local Chat = Remotes:WaitForChild("Chat")

task.wait(2.5)
task.spawn(function()
	local Prefixes = {"/"} 
	local function IsCommand(text)
		for _, prefix in pairs(Prefixes) do
			if string.sub(text, 1, string.len(prefix)) == prefix then
				return true
			end
		end
		return false
	end

	if TextChatService.ChatVersion == Enum.ChatVersion.TextChatService then
		TextChatService.SendingMessage:Connect(function(textChatMessage)
			local msg = textChatMessage.Text
			if string.sub(string.lower(msg), 1, 6) == "/team " then
				local content = string.sub(msg, 7)
				if LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("Head") then
					game:GetService("Chat"):Chat(LocalPlayer.Character.Head, content, Enum.ChatColor.White)
				end
			end
			
			if IsCommand(msg) then
				Chat:FireServer(msg)
			end
		end)

	else
		LocalPlayer.Chatted:Connect(function(msg)
			if IsCommand(msg) then
				Chat:FireServer(msg)
			end
		end)
	end
end)

local PlayerModule = require(LocalPlayer:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule"))
local Controls = PlayerModule:GetControls()
local FLYING = false
local CurrentFlySpeed = 1
local BASE_SPEED = 50
local VERTICAL = 0 
local flyKeyDown, flyKeyUp, flyLoop
local BodyGyro, BodyVelocity

local function getRoot(char)
	return char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Torso")
end


local function Start()
	local char = LocalPlayer.Character
	if not char then
		return
	end
	
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	local root = getRoot(char)

	if not root or not humanoid then
		return
	end
	
	if FLYING then
		return
	end
	
	FLYING = true
	BodyGyro = Instance.new('BodyGyro')
	BodyVelocity = Instance.new('BodyVelocity')
	BodyGyro.P = 9e4
	BodyGyro.MaxTorque = Vector3.new(9e9, 9e9, 9e9)
	BodyGyro.CFrame = root.CFrame
	BodyGyro.Parent = root
	BodyVelocity.Velocity = Vector3.new(0, 0, 0)
	BodyVelocity.MaxForce = Vector3.new(9e9, 9e9, 9e9)
	BodyVelocity.Parent = root
	humanoid.PlatformStand = true
	
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		
		if input.KeyCode == Enum.KeyCode.Space then
			VERTICAL = 1
		elseif input.KeyCode == Enum.KeyCode.LeftControl then
			VERTICAL = -1
		end
	end)

	UserInputService.InputEnded:Connect(function(input, processed)
		if processed then
			return
		end
		
		if input.KeyCode == Enum.KeyCode.Space then
			if VERTICAL == 1 then
				VERTICAL = 0
			end
		elseif input.KeyCode == Enum.KeyCode.LeftControl then
			if VERTICAL == -1 then
				VERTICAL = 0
			end
		end
	end)
	
	flyLoop = RunService.RenderStepped:Connect(function()
		if not FLYING or not char or not root then
			return
		end
		
		local camera = Workspace.CurrentCamera
		local moveVector = Controls:GetMoveVector()
		local isMoving = (moveVector.Magnitude > 0) or (VERTICAL ~= 0)
		local finalSpeed = isMoving and (BASE_SPEED * CurrentFlySpeed) or 0
		if isMoving then
			local lookVector = camera.CFrame.LookVector
			local rightVector = camera.CFrame.RightVector
			local newVelocity = (lookVector * -moveVector.Z) + (rightVector * moveVector.X)
			newVelocity = newVelocity + (Vector3.new(0, 1, 0) * VERTICAL)
			BodyVelocity.Velocity = newVelocity * finalSpeed
		else
			BodyVelocity.Velocity = Vector3.new(0, 0, 0)
		end
		BodyGyro.CFrame = camera.CFrame
	end)
end

local function StopFly()
	FLYING = false
	if flyKeyDown then
		flyKeyDown:Disconnect()
		flyKeyDown = nil
	end
	
	if flyKeyUp then
		flyKeyUp:Disconnect()
		flyKeyUp = nil
	end
	
	if flyLoop then
		flyLoop:Disconnect()
		flyLoop = nil
	end
	
	if BodyGyro then
		BodyGyro:Destroy()
		BodyGyro = nil
	end
	
	if BodyVelocity then
		BodyVelocity:Destroy()
		BodyVelocity = nil
	end
	
	local char = LocalPlayer.Character
	if char then
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.PlatformStand = false
		end
	end
	
	VERTICAL = 0
end

local viewConnection = nil
local viewingTarget = nil

local function StopView()
	if viewConnection then
		viewConnection:Disconnect()
		viewConnection = nil 
	end
	
	viewingTarget = nil
	if LocalPlayer.Character then
		local hum = LocalPlayer.Character:FindFirstChild("Humanoid")
		if hum then
			Camera.CameraSubject = hum
		end
	end
end

local function StartView(targetPlayer)
	StopView()
	viewingTarget = targetPlayer
	local function updateCameraToTarget()
		if viewingTarget and viewingTarget.Character then
			local targetHum = viewingTarget.Character:FindFirstChild("Humanoid")
			if targetHum then
				Camera.CameraSubject = targetHum
			end
		end
	end
	updateCameraToTarget()
	viewConnection = viewingTarget.CharacterAdded:Connect(function(newChar)
		task.wait(0.5)
		updateCameraToTarget()
	end)
end

Fire.OnClientEvent:Connect(function(action, arg1)
	if action == "Fly" then
		if arg1 then
			CurrentFlySpeed = tonumber(arg1)
		else
			CurrentFlySpeed = 1
		end
		Start()
	elseif action == "Unfly" then
		StopFly()
	elseif action == "SetFlySpeed" then
		local newSpeed = tonumber(arg1)
		if newSpeed then
			CurrentFlySpeed = newSpeed
		end
	elseif	action == "View" then
		if arg1 then
			StartView(arg1)
		end
	elseif action == "Unview" then
		StopView()
	end
end)

LocalPlayer.CharacterAdded:Connect(function()
	StopFly()
	StopView()	
end)