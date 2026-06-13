local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Player = Players.LocalPlayer
local Character = script.Parent
local Humanoid = Character:WaitForChild("Humanoid")

local MAX_JUMPS = 5
local REGEN_DELAY = 1.7
local REGEN_SPEED = 0.25

local PlayerGui = Player:WaitForChild("PlayerGui")
local screenGui = PlayerGui:WaitForChild("ScreenGui") 
local staminaUI = screenGui:WaitForChild("Stamina") 

local barYellow = staminaUI:WaitForChild("Bar")  
local barWhite = staminaUI:WaitForChild("Bar2")  

barYellow.Size = UDim2.fromScale(1, 1)
staminaUI.Visible = false 

local currentJumps = MAX_JUMPS
local lastJumpTime = 0

local regenTimer = 0 
local heartbeatConnection

local function updateUI(isRegen)
	local percentage = currentJumps / MAX_JUMPS
	local tweenTime = 0.15
	local easingStyle = Enum.EasingStyle.Quad

	if isRegen then
		tweenTime = REGEN_SPEED 
		easingStyle = Enum.EasingStyle.Linear 
	end

	local tweenInfo = TweenInfo.new(
		tweenTime,
		easingStyle,
		Enum.EasingDirection.Out
	)

	local targetProperty = {
		Size = UDim2.fromScale(percentage, 1)
	}

	local tween = TweenService:Create(barYellow, tweenInfo, targetProperty)
	tween:Play()

	if currentJumps < MAX_JUMPS then
		staminaUI.Visible = true
	else
		task.delay(0.5, function()
			if currentJumps >= MAX_JUMPS then
				staminaUI.Visible = false
			end
		end)
	end
end

local function toggleJumping(state)
	Humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, state)
end

Humanoid.StateChanged:Connect(function(oldState, newState)
	if newState == Enum.HumanoidStateType.Jumping then
		staminaUI.Visible = true 
		if currentJumps > 0 then
			currentJumps -= 1
			lastJumpTime = os.clock()
			updateUI(false) 
		end
		if currentJumps <= 0 then
			toggleJumping(false)
		end
	end
end)

heartbeatConnection = RunService.Heartbeat:Connect(function(dt)
	if os.clock() - lastJumpTime > REGEN_DELAY then
		if currentJumps < MAX_JUMPS then
			regenTimer += dt

			if regenTimer >= REGEN_SPEED then
				regenTimer = 0
				currentJumps = math.min(MAX_JUMPS, currentJumps + 1)
				updateUI(true) 

				if currentJumps > 0 then
					toggleJumping(true)
				end
			end
		else
			regenTimer = 0
		end
	else
		regenTimer = 0
	end
end)

Humanoid.Died:Connect(function()
	if heartbeatConnection then
		heartbeatConnection:Disconnect()
	end
end)

toggleJumping(true)
staminaUI.Visible = false