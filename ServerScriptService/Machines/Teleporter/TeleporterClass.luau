local Teleporter = {}
Teleporter.__index = Teleporter

local COOLDOWN = 1

function Teleporter.new(model)
	local self = setmetatable({}, Teleporter)

	self.Model = model
	self.IsActive = true
	self.Connections = {}
	self.Debounce = false

	self.TouchPart = model:WaitForChild("Touch", 5)
	self.TargetName = model:GetAttribute("TargetName")

	if not self.TargetName then
		warn("🚨 Teleporter rusak! Model: " .. self.Model.Name .. " tidak memiliki atribut 'TargetName'.")
		return self
	end


	local folder = self.Model:FindFirstAncestor("PurchasedObjects") or self.Model:FindFirstAncestor("Essentials")

	if folder then
		self.Tycoon = folder.Parent
	else
		warn("🚨 Teleporter: Tidak dapat menemukan folder PurchasedObjects atau Essentials untuk " .. self.Model.Name)
		return self
	end

	self:_SetupTrigger()

	local destroyConn
	destroyConn = self.Model.AncestryChanged:Connect(function(_, parent)
		if not parent or not self.Model:IsDescendantOf(workspace) then
			self:Cleanup()
		end
	end)
	table.insert(self.Connections, destroyConn)

	return self
end

function Teleporter:_SetupTrigger()
	-- Handler untuk mengeksekusi teleportasi
	local function handleTeleport(character)
		if self.Debounce or not character or not self.IsActive then
			return
		end

		local rootPart = character:FindFirstChild("HumanoidRootPart")
		local humanoid = character:FindFirstChild("Humanoid")

		-- Cek apakah karakter sedang dalam proses teleportasi lain
		if rootPart and humanoid and humanoid.Health > 0 and not character:GetAttribute("IsTeleporting") then
			self:_Teleport(character, rootPart)
		end
	end

	-- Cek apakah menggunakan tombol (Prompt) atau injakan (Touch) 
	local prompt = self.TouchPart:FindFirstChildWhichIsA("ProximityPrompt")
	if prompt then
		local promptConn = prompt.Triggered:Connect(function(player)
			handleTeleport(player.Character)
		end)
		table.insert(self.Connections, promptConn)
	else
		local touchConn = self.TouchPart.Touched:Connect(function(hit)
			handleTeleport(hit.Parent)
		end)
		table.insert(self.Connections, touchConn)
	end
end

function Teleporter:_Teleport(character, rootPart)
	if not self.Tycoon then
		return
	end

	local targetCFrame = nil

	if string.lower(tostring(self.TargetName)) == "spawn" then
		local essentials = self.Tycoon:FindFirstChild("Essentials")
		local spawnLoc = essentials and essentials:FindFirstChildWhichIsA("SpawnLocation", true)

		if spawnLoc then
			targetCFrame = spawnLoc.CFrame + Vector3.new(0, 4, 0)
		end
	else
		local targetModel = self.Tycoon:FindFirstChild(self.TargetName, true)

		if targetModel then
			local spawnAttachment = targetModel:FindFirstChild("TPPoint") or targetModel:FindFirstChild("Attachment")
			if spawnAttachment then
				targetCFrame = spawnAttachment.WorldCFrame
			else
				targetCFrame = targetModel:GetPivot() * CFrame.new(0, 0, -6) 
			end
		end
	end

	if targetCFrame then
		self.Debounce = true
		character:SetAttribute("IsTeleporting", true)
		character:PivotTo(targetCFrame)

		rootPart.AssemblyLinearVelocity = Vector3.zero
		rootPart.AssemblyAngularVelocity = Vector3.zero

		task.delay(0.75, function()
			if character and character.Parent then
				character:SetAttribute("IsTeleporting", nil)
			end
		end)

		-- Cooldown mesin
		task.delay(COOLDOWN, function()
			if self.IsActive then
				self.Debounce = false
			end
		end)
	else
		warn("Teleporter: Target '" .. tostring(self.TargetName) .. "' tidak ditemukan di Tycoon!")
	end
end

function Teleporter:Cleanup()
	if not self.IsActive then
		return
	end
	self.IsActive = false

	for _, conn in ipairs(self.Connections) do
		if conn and typeof(conn) == "RBXScriptConnection" and conn.Connected then
			conn:Disconnect()
		end
	end
	table.clear(self.Connections)

	self.Tycoon = nil
end

return Teleporter