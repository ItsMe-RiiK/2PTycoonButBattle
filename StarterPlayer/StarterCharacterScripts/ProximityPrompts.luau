local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local TycoonsFolder = workspace:WaitForChild("Tycoons")

local LocalPlayer = Players.LocalPlayer

if not LocalPlayer.Character then
	LocalPlayer.CharacterAdded:Wait()
end

local function GetTycoonAncestor(obj)
	local current = obj
	while current and current.Parent do
		if current.Parent == TycoonsFolder then
			return current
		end
		current = current.Parent
	end
	return nil
end

local function SetupModelWithPrompts(model)
	local tycoon = GetTycoonAncestor(model)
	local attempts = 0
	while not tycoon and attempts < 50 do
		task.wait(0.1)
		tycoon = GetTycoonAncestor(model)
		attempts += 1
	end

	if not tycoon then
		return
	end

	local o1 = tycoon:WaitForChild("Owner1", 30)
	local o2 = tycoon:WaitForChild("Owner2", 30)
	local suffix = string.sub(model.Name, -3)

	local function CheckIsMine()
		local isO1 = (o1 and o1.Value == LocalPlayer)
		local isO2 = (o2 and o2.Value == LocalPlayer)

		if suffix == "_P1" then
			return isO1
		elseif suffix == "_P2" then
			return isO2
		else
			return (isO1 or isO2)
		end
	end

	local function EnforcePrompt(prompt)
		local isMine = CheckIsMine()

		if isMine then
			if prompt.Style == Enum.ProximityPromptStyle.Custom then
				prompt.Style = Enum.ProximityPromptStyle.Default
			end
		else
			prompt.Enabled = false
			prompt.Style = Enum.ProximityPromptStyle.Custom
		end
	end

	local function UpdateAllPrompts()
		for _, desc in ipairs(model:GetDescendants()) do
			if desc:IsA("ProximityPrompt") then
				EnforcePrompt(desc)
			end
		end
	end

	local function BindPrompt(prompt)
		EnforcePrompt(prompt)

		prompt:GetPropertyChangedSignal("Enabled"):Connect(function()
			local isMine = CheckIsMine()
			if prompt.Enabled and not isMine then
				prompt.Enabled = false
				prompt.Style = Enum.ProximityPromptStyle.Custom
			elseif prompt.Enabled and isMine then
				if prompt.Style == Enum.ProximityPromptStyle.Custom then
					prompt.Style = Enum.ProximityPromptStyle.Default
				end
			end
		end)

		prompt.AncestryChanged:Connect(function()
			task.defer(function()
				EnforcePrompt(prompt)
			end)
		end)
	end

	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("ProximityPrompt") then
			BindPrompt(desc)
		end
	end

	model.DescendantAdded:Connect(function(desc)
		if desc:IsA("ProximityPrompt") then
			BindPrompt(desc)
		end
	end)

	if o1 then
		o1.Changed:Connect(UpdateAllPrompts)
	end
	if o2 then
		o2.Changed:Connect(UpdateAllPrompts)
	end
end

local function SetupTycoonButtons(tycoon)
	local buttonsFolder = tycoon:WaitForChild("Buttons", 60)
	local o1 = tycoon:WaitForChild("Owner1", 60)
	local o2 = tycoon:WaitForChild("Owner2", 60)

	if not buttonsFolder then
		return
	end

	local initializedButtons = {}

	local function ApplyVisibilityToPart(part, canSee)
		if part:IsA("BasePart") then
			if not canSee then
				part.Transparency = 1 
				part.CanTouch = false
			else
				part.CanTouch = true
			end
		elseif part:IsA("BillboardGui") or part:IsA("SurfaceGui") then
			part.Enabled = canSee
		end
	end

	local function ProcessButton(button)
		local isO1 = (o1 and o1.Value == LocalPlayer)
		local isO2 = (o2 and o2.Value == LocalPlayer)
		local isShared = button:GetAttribute("IsShared") or false
		local suffix = string.sub(button.Name, -3)

		local canSee = false
		if isShared then
			canSee = (isO1 or isO2)
		elseif suffix == "_P1" then
			canSee = isO1
		elseif suffix == "_P2" then
			canSee = isO2
		else
			canSee = (isO1 or isO2)
		end

		ApplyVisibilityToPart(button, canSee)

		for _, part in ipairs(button:GetDescendants()) do
			ApplyVisibilityToPart(part, canSee)
		end
	end

	local function InitButton(button)
		if initializedButtons[button] then
			return
		end
		initializedButtons[button] = true

		ProcessButton(button)

		if button:IsA("Model") or button:IsA("Folder") then
			button.DescendantAdded:Connect(function(part)
				local isO1 = (o1 and o1.Value == LocalPlayer)
				local isO2 = (o2 and o2.Value == LocalPlayer)
				local isShared = button:GetAttribute("IsShared") or false
				local suffix = string.sub(button.Name, -3)

				local canSee = false
				if isShared then
					canSee = (isO1 or isO2)
				elseif suffix == "_P1" then
					canSee = isO1
				elseif suffix == "_P2" then
					canSee = isO2
				else
					canSee = (isO1 or isO2)
				end

				ApplyVisibilityToPart(part, canSee)
			end)
		end
	end

	local function RefreshAllButtons()
		for _, button in ipairs(buttonsFolder:GetChildren()) do
			ProcessButton(button)
		end
	end

	if o1 then
		o1.Changed:Connect(RefreshAllButtons)
	end
	if o2 then
		o2.Changed:Connect(RefreshAllButtons)
	end

	buttonsFolder.ChildAdded:Connect(InitButton)

	for _, btn in ipairs(buttonsFolder:GetChildren()) do
		InitButton(btn)
	end
end

for _, door in ipairs(CollectionService:GetTagged("LaserDoor")) do
	task.spawn(SetupModelWithPrompts, door)
end
CollectionService:GetInstanceAddedSignal("LaserDoor"):Connect(function(door)
	task.spawn(SetupModelWithPrompts, door)
end)

for _, turret in ipairs(CollectionService:GetTagged("Turret")) do
	task.spawn(SetupModelWithPrompts, turret)
end
CollectionService:GetInstanceAddedSignal("Turret"):Connect(function(turret)
	task.spawn(SetupModelWithPrompts, turret)
end)

for _, loadout in ipairs(CollectionService:GetTagged("LoadoutLocker")) do
	task.spawn(SetupModelWithPrompts, loadout)
end
CollectionService:GetInstanceAddedSignal("LoadoutLocker"):Connect(function(loadout)
	task.spawn(SetupModelWithPrompts, loadout)
end)

for _, booster in ipairs(CollectionService:GetTagged("CashBooster")) do
	task.spawn(SetupModelWithPrompts, booster)
end
CollectionService:GetInstanceAddedSignal("CashBooster"):Connect(function(booster)
	task.spawn(SetupModelWithPrompts, booster)
end)

for _, tycoon in ipairs(TycoonsFolder:GetChildren()) do
	task.spawn(SetupTycoonButtons, tycoon)
end

TycoonsFolder.ChildAdded:Connect(function(newTycoon)
	task.spawn(SetupTycoonButtons, newTycoon)
end)