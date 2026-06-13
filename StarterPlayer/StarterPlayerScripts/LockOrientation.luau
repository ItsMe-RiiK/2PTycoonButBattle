local Players = game:GetService("Players")
local PlayerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
PlayerGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
PlayerGui:GetPropertyChangedSignal("ScreenOrientation"):Connect(function()
	if PlayerGui.ScreenOrientation ~= Enum.ScreenOrientation.LandscapeSensor then
		PlayerGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
	end
end)