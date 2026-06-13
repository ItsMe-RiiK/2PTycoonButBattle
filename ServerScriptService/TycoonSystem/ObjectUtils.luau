local ServerStorage = game:GetService("ServerStorage")

local ObjectUtils = {}

function ObjectUtils.InitializeButtons(buttonsFolder)
	local function SanitizeButton(buttonModel)
		task.wait()
		for _, desc in pairs(buttonModel:GetDescendants()) do
			if desc:IsA("BasePart") then
				desc.CanQuery = false
			end
		end
	end
	if buttonsFolder then
		for _, button in pairs(buttonsFolder:GetChildren()) do
			SanitizeButton(button)
		end
		buttonsFolder.ChildAdded:Connect(SanitizeButton)
	end
end

function ObjectUtils.UpdateButtons(workspaceTycoon, playerData)
	local serverTycoon = ServerStorage:FindFirstChild("Tycoons") and ServerStorage.Tycoons:FindFirstChild(workspaceTycoon.Name)
	if not serverTycoon then
		return
	end

	local serverButtons = serverTycoon:FindFirstChild("Buttons")
	local workspaceButtons = workspaceTycoon:FindFirstChild("Buttons")
	local purchasedFolder = workspaceTycoon:FindFirstChild("PurchasedObjects")

	if not serverButtons or not workspaceButtons or not purchasedFolder then
		return
	end

	local owner1 = workspaceTycoon:FindFirstChild("Owner1")
	local owner2 = workspaceTycoon:FindFirstChild("Owner2")
	local hasOwner1 = (owner1 and owner1.Value ~= nil)
	local hasOwner2 = (owner2 and owner2.Value ~= nil)

	for _, serverBtn in pairs(serverButtons:GetChildren()) do
		if not workspaceButtons:FindFirstChild(serverBtn.Name) then
			local btnName = serverBtn.Name
			local isShared = serverBtn:GetAttribute("IsShared") or false

			local targetSlot = 0
			if string.sub(btnName, -3) == "_P1" then
				targetSlot = 1
			elseif string.sub(btnName, -3) == "_P2" then
				targetSlot = 2
			end

			local canSee = false
			if isShared then
				canSee = true
			elseif targetSlot == 1 then
				canSee = hasOwner1
			elseif targetSlot == 2 then
				canSee = hasOwner2
			else
				canSee = true
			end

			if not canSee then
				continue
			end

			local objName = serverBtn:GetAttribute("Object") or btnName
			local depName = serverBtn:GetAttribute("Dependency")
			local isBought = purchasedFolder:FindFirstChild(objName) ~= nil

			if not isBought then
				local depMet = true
				if depName and depName ~= "" then
					depMet = purchasedFolder:FindFirstChild(depName) ~= nil

					if not depMet then
						local baseDep = depName
						if string.sub(depName, -3) == "_P1" or string.sub(depName, -3) == "_P2" then
							baseDep = string.sub(depName, 1, -4)
						end

						if targetSlot > 0 then
							depMet = purchasedFolder:FindFirstChild(baseDep .. "_P" .. targetSlot) ~= nil
						else
							depMet = purchasedFolder:FindFirstChild(baseDep .. "_P1") ~= nil or purchasedFolder:FindFirstChild(baseDep .. "_P2") ~= nil or purchasedFolder:FindFirstChild(baseDep) ~= nil
						end
					end
				end

				if depMet then
					serverBtn:Clone().Parent = workspaceButtons
				end
			end
		end
	end
end

return ObjectUtils