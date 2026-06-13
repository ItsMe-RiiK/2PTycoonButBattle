local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")

local player = Players.LocalPlayer
local Remote = ReplicatedStorage:WaitForChild("Remotes")
local Code = Remote:WaitForChild("Code")

local ScreenGui = script.Parent.Parent
local MenuControlEvent = ScreenGui:WaitForChild("MenuControlEvent", 5)
local SettingsFrame = ScreenGui:WaitForChild("Settings")
local CloseButton = SettingsFrame:WaitForChild("Close")
local CanvasGroup = SettingsFrame:WaitForChild("CanvasGroup")
local Content = CanvasGroup:WaitForChild("Content")

local MultiplierFrame = Content:WaitForChild("Multiplier")
local TextMultiplier = MultiplierFrame:WaitForChild("TextLabel")

local MusicFrame = Content:WaitForChild("Music")
local ToggleMusic = MusicFrame:WaitForChild("Button")

local PathfindingFrame = Content:WaitForChild("Pathfinding")
local TogglePathfinding = PathfindingFrame:WaitForChild("Button")

local CodeFrame = Content:WaitForChild("Code")
local TextCode = CodeFrame:WaitForChild("TextBox")
local RedeemButton = CodeFrame:WaitForChild("Redeem")

local MultiplierModule = ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Functions")
local FunctionLibrary = require(MultiplierModule)

local function FormatNumber(n)
	return string.format("%.2f", n):gsub("%.?0+$", "")
end

local function updateToggleVisual(button, isOn)
	local color = isOn and Color3.fromRGB(90, 230, 90) or Color3.fromRGB(230, 90, 90)
	TweenService:Create(button, TweenInfo.new(0.2), {BackgroundColor3 = color}):Play()
	button.Text = isOn and "ON" or "OFF"
end

local MusicTarget = ReplicatedStorage:WaitForChild("Sounds"):WaitForChild("Music") 
local MUSIC_NAME = "Music"
local currentTrack = nil
local isMusicOn = true

local function SetupMusic()
	local template = MusicTarget:IsA("Sound") and MusicTarget or MusicTarget:FindFirstChildWhichIsA("Sound")
	if not template then
		return
	end

	local existingSound = SoundService:FindFirstChild(MUSIC_NAME)
	if existingSound then
		currentTrack = existingSound
	else
		currentTrack = template:Clone()
		currentTrack.Name = MUSIC_NAME
		currentTrack.Parent = SoundService
		currentTrack.Looped = true
		currentTrack.Volume = 0.75
	end

	if isMusicOn then
		currentTrack:Play()
	else
		currentTrack:Stop()
	end
	updateToggleVisual(ToggleMusic, isMusicOn)
end

ToggleMusic.MouseButton1Click:Connect(function()
	isMusicOn = not isMusicOn
	updateToggleVisual(ToggleMusic, isMusicOn)
	if currentTrack then
		if isMusicOn then
			currentTrack:Play()
		else
			currentTrack:Stop()
		end
	end
end)

local isPathfindingOn = player:GetAttribute("PathfindingEnabled")
if isPathfindingOn == nil then
	isPathfindingOn = true
	player:SetAttribute("PathfindingEnabled", true)
end

updateToggleVisual(TogglePathfinding, isPathfindingOn)

TogglePathfinding.MouseButton1Click:Connect(function()
	isPathfindingOn = not isPathfindingOn
	updateToggleVisual(TogglePathfinding, isPathfindingOn)
	player:SetAttribute("PathfindingEnabled", isPathfindingOn)
end)

-- LOGIKA REDEEM CODE
local isRedeeming = false
local function processRedeem()
	local txt = TextCode.Text
	if txt == "" or isRedeeming then
		return
	end

	isRedeeming = true
	TextCode.Text = "Checking..."
	Code:FireServer(txt)

	task.wait(1.5)
	TextCode.Text = ""
	isRedeeming = false
end

RedeemButton.MouseButton1Click:Connect(processRedeem)
TextCode.FocusLost:Connect(function(enterPressed)
	if enterPressed then
		processRedeem()
	end
end)

Code.OnClientEvent:Connect(function(msg, success)
	if success then
		TextCode.PlaceholderText = "Success!"
		TextCode.PlaceholderColor3 = Color3.fromRGB(90, 230, 90)
		if FunctionLibrary.getMulti then
			TextMultiplier.Text = FormatNumber(FunctionLibrary.getMulti(player) or 1) .. "%"
		end
	else
		TextCode.PlaceholderText = "Invalid!"
		TextCode.PlaceholderColor3 = Color3.fromRGB(230, 90, 90)
	end

	task.wait(2)
	TextCode.PlaceholderText = "Enter Code..."
	TextCode.PlaceholderColor3 = Color3.fromRGB(200, 200, 200)
end)

CloseButton.MouseButton1Click:Connect(function()
	if MenuControlEvent then
		MenuControlEvent:Fire("Close", "Settings")
	else
		SettingsFrame.Visible = false
	end
end)

SettingsFrame:GetPropertyChangedSignal("Visible"):Connect(function()
	if SettingsFrame.Visible and FunctionLibrary.getMulti then
		TextMultiplier.Text = FormatNumber(FunctionLibrary.getMulti(player) or 1) .. "%"
	end
end)

task.spawn(function()
	task.wait(0.5)
	SetupMusic()
end)