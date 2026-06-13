local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")
local Debris = game:GetService("Debris")
local Workspace = game:GetService("Workspace")

local Player = Players.LocalPlayer
local PlayerGui = Player:WaitForChild("PlayerGui")
local TycoonsFolder = Workspace:WaitForChild("Tycoons")

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local GlobalEvent = Remotes:WaitForChild("Fire")

local JUMP_HEIGHT = 1.5
local ANIM_DURATION = 0.5 
local BOUNCE_STYLE = Enum.EasingStyle.Bounce 
local BOUNCE_DIR = Enum.EasingDirection.Out

GlobalEvent.OnClientEvent:Connect(function(action, arg1)
	if action == "SnowBlind" then
		local existingGui = PlayerGui:FindFirstChild("SnowEffect")
		if existingGui then
			existingGui:Destroy()
		end

		local screen = Instance.new("ScreenGui")
		screen.Name = "Snow"
		screen.IgnoreGuiInset = true 
		screen.DisplayOrder = 100 
		screen.ResetOnSpawn = false
		screen.Parent = PlayerGui

		local img = Instance.new("ImageLabel")
		img.Name = "Overlay"
		img.AnchorPoint = Vector2.new(0.5, 0.5)

		local scale = math.random(70, 90) / 100
		img.Size = UDim2.new(scale, 0, scale, 0)
		img.SizeConstraint = Enum.SizeConstraint.RelativeXY

		img.Position = UDim2.new(math.random(20, 80) / 100, 0, math.random(20, 80) / 100, 0)
		img.Rotation = math.random(0, 360)
		img.BackgroundTransparency = 1
		img.Image = "rbxassetid://19003982" 
		img.ImageTransparency = 0 
		img.ScaleType = Enum.ScaleType.Fit
		img.ZIndex = 10 
		img.Parent = screen

		local sound = Instance.new("Sound")
		sound.Name = "FreezeSound"
		sound.SoundId = "rbxassetid://6455511884" 
		sound.Volume = 1
		sound.Parent = SoundService 
		sound:Play()
		Debris:AddItem(sound, 3)

		task.delay(1.5, function()
			if img and img.Parent then
				local tween = TweenService:Create(img, TweenInfo.new(1.5), {ImageTransparency = 1, Size = UDim2.new(scale * 1.2, 0, scale * 1.2, 0)})
				tween:Play()
				tween.Completed:Wait()
			end
			if screen then
				screen:Destroy()
			end
		end)
	end
end)

local currentPurchaseConnection = nil
local currentTycoon = nil

local function animateShipEmergence(shipModel)
	local finalPivot = shipModel:GetPivot()
	-- Set posisi awal 20 stud di bawah air
	local startPivot = finalPivot * CFrame.new(0, -20, 0)

	shipModel:PivotTo(startPivot)

	local cframeValue = Instance.new("CFrameValue")
	cframeValue.Value = startPivot
	cframeValue.Parent = shipModel

	local connection = cframeValue.Changed:Connect(function(newValue)
		if shipModel and shipModel.Parent then
			shipModel:PivotTo(newValue)
		end
	end)

	local tween = TweenService:Create(cframeValue, TweenInfo.new(2.5, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {Value = finalPivot})
	tween.Completed:Connect(function()
		if connection then
			connection:Disconnect()
		end
		cframeValue:Destroy()
	end)
	tween:Play()
end

local function animateTemple(templeModel)
	local primaryPart = templeModel.PrimaryPart
	if not primaryPart then
		primaryPart = templeModel:FindFirstChildWhichIsA("BasePart", true)
		templeModel.PrimaryPart = primaryPart
	end

	if not primaryPart then
		return
	end

	local tempWelds = {}
	for _, part in ipairs(templeModel:GetDescendants()) do
		if part:IsA("BasePart") and part ~= primaryPart then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = primaryPart
			weld.Part1 = part
			weld.Parent = primaryPart
			table.insert(tempWelds, weld)
			part.Anchored = false 
		end
	end
	primaryPart.Anchored = true

	local finalCFrame = primaryPart.CFrame
	local startCFrame = finalCFrame * CFrame.new(0, -20, 0)

	primaryPart.CFrame = startCFrame

	local cframeValue = Instance.new("CFrameValue")
	cframeValue.Value = startCFrame
	cframeValue.Parent = templeModel

	local shakeIntensity = 0.15 
	local rotationIntensity = 0.005 
	local shakeSpeed = 15 

	local connection = cframeValue.Changed:Connect(function(newValue)
		if primaryPart and primaryPart.Parent then
			local t = os.clock() * shakeSpeed

			local shakeX = math.noise(t, 10, 10) * shakeIntensity
			local shakeZ = math.noise(t, 50, 50) * shakeIntensity
			local tiltX = math.noise(10, 10, t) * rotationIntensity
			local tiltZ = math.noise(50, 50, t) * rotationIntensity
			local shakeOffset = CFrame.new(shakeX, 0, shakeZ) * CFrame.Angles(tiltX, 0, tiltZ)

			primaryPart.CFrame = newValue * shakeOffset
		end
	end)

	local tween = TweenService:Create(cframeValue, TweenInfo.new(3, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {Value = finalCFrame})

	tween.Completed:Connect(function()
		if connection then
			connection:Disconnect()
		end
		cframeValue:Destroy()

		if primaryPart and primaryPart.Parent then
			primaryPart.CFrame = finalCFrame

			for _, part in ipairs(templeModel:GetDescendants()) do
				if part:IsA("BasePart") then
					part.Anchored = true
				end
			end
			for _, weld in ipairs(tempWelds) do
				weld:Destroy()
			end
		end
	end)

	tween:Play()
end

local function playSpawnAnimation(model)
	if not model then
		return
	end

	-- [ANIMASI KHUSUS] Cegat model bernama Submarine dan Temple
	if model.Name == "Submarine" then
		animateShipEmergence(model)
		return
	end
	
	if model.Name == "Temple" then
		animateTemple(model)
		return
	end
	
	if model:HasTag("LaserDoor") or
		model:HasTag("Turret") or
		model:HasTag("ExpandArea") or
		model:HasTag("Statue") then
		return
	end

	if not model.PrimaryPart then
		local p = model:FindFirstChildWhichIsA("BasePart", true)
		if p then
			model.PrimaryPart = p
		else
			return
		end
	end

	local targetCFrame = model:GetPivot()
	local startCFrame = targetCFrame + Vector3.new(0, JUMP_HEIGHT, 0)

	model:PivotTo(startCFrame)

	local cframeValue = Instance.new("CFrameValue")
	cframeValue.Value = startCFrame
	cframeValue.Parent = model

	local connection
	connection = cframeValue.Changed:Connect(function(newValue)
		if model and model.Parent then
			model:PivotTo(newValue)
		else
			if connection then
				connection:Disconnect()
			end
		end
	end)

	local tween = TweenService:Create(cframeValue, TweenInfo.new(ANIM_DURATION, BOUNCE_STYLE, BOUNCE_DIR), {Value = targetCFrame})

	tween.Completed:Connect(function()
		if connection then
			connection:Disconnect()
		end
		cframeValue:Destroy()
		if model and model.Parent then
			model:PivotTo(targetCFrame)
		end
	end)

	tween:Play()
end

local function HookTycoon(tycoon)
	if currentTycoon == tycoon then
		return
	end

	if currentPurchaseConnection then
		currentPurchaseConnection:Disconnect()
		currentPurchaseConnection = nil
	end

	currentTycoon = tycoon

	local purchasedFolder = tycoon:WaitForChild("PurchasedObjects", 10)
	if purchasedFolder then
		currentPurchaseConnection = purchasedFolder.ChildAdded:Connect(function(child)
			task.wait()
			if child:IsA("Model") or child:IsA("BasePart") then
				playSpawnAnimation(child)
			end
		end)
	end
end

local function CheckTycoonOwner(tycoon)
	local owner1Val = tycoon:WaitForChild("Owner1", 10)
	local owner2Val = tycoon:WaitForChild("Owner2", 10)

	local function checkAndHook()
		if (owner1Val and owner1Val.Value == Player) or (owner2Val and owner2Val.Value == Player) then
			HookTycoon(tycoon)
		end
	end

	checkAndHook()

	if owner1Val then
		owner1Val.Changed:Connect(checkAndHook)
	end
	if owner2Val then
		owner2Val.Changed:Connect(checkAndHook)
	end
end

for _, t in pairs(TycoonsFolder:GetChildren()) do
	task.spawn(function()
		CheckTycoonOwner(t)
	end)
end

TycoonsFolder.ChildAdded:Connect(function(newTycoon)
	task.wait(0.5)
	CheckTycoonOwner(newTycoon)
end)