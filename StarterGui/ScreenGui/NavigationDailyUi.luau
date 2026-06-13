local DailyContainer = script.Parent -- CanvasGroup
local NavigationFrame = DailyContainer:WaitForChild("Navigation")

local Tabs = {
	{Btn = NavigationFrame:WaitForChild("Login"),
		Frame = DailyContainer:WaitForChild("DailyLogin")},
	{Btn = NavigationFrame:WaitForChild("Quest"),
		Frame = DailyContainer:WaitForChild("DailyQuest")},
	{Btn = NavigationFrame:WaitForChild("Playtime"),
		Frame = DailyContainer:WaitForChild("DailyPlaytime")
	}
}

for _, tab in ipairs(Tabs) do
	tab.Frame.Visible = false
end

for _, tab in ipairs(Tabs) do
	tab.Btn.MouseButton1Click:Connect(function()
		if tab.Frame.Visible then
			return
		end

		for _, otherTab in ipairs(Tabs) do
			otherTab.Frame.Visible = false
		end
		tab.Frame.Visible = true
	end)
end