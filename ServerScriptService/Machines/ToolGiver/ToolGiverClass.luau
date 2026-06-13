local ServerStorage = game:GetService("ServerStorage")
local ToolsFolder = ServerStorage:WaitForChild("Tools")

local ToolGiver = {}
ToolGiver.__index = ToolGiver

function ToolGiver.new(model)
	local self = setmetatable({}, ToolGiver)
	self.Model = model

	-- Flags & Storage
	self.IsBusy = false
	self.IsActive = true
	self.Connections = {}

	self.ToolName = self.Model:GetAttribute("Tool") 
	self.ArmorValue = tonumber(self.Model:GetAttribute("ArmorValue")) or 0

	self.Button = self.Model:WaitForChild("Button", 5)
	self.PromptPart = self.Model:WaitForChild("Part", 5)

	if not self.Button or not self.PromptPart then
		return self
	end

	self.OriginalColor = self.Button.Color
	self.OriginalMaterial = self.Button.Material

	self:_SetupPrompt()

	local destroyConn
	destroyConn = self.Model.AncestryChanged:Connect(function(_, parent)
		if not parent or not self.Model:IsDescendantOf(workspace) then
			self:Cleanup()
		end
	end)
	table.insert(self.Connections, destroyConn)

	return self
end

function ToolGiver:_SetupPrompt()
	self.Prompt = self.PromptPart:FindFirstChildOfClass("ProximityPrompt") or Instance.new("ProximityPrompt", self.PromptPart)

	-- Deteksi pintar: Apakah ini Armor atau Senjata?
	if self.ArmorValue > 0 then
		self.Prompt.ActionText = "Equip"
		self.Prompt.ObjectText = "Armor (+" .. tostring(self.ArmorValue) .. " Max HP)"
	else
		self.Prompt.ActionText = "Equip" 
		self.Prompt.ObjectText = self.ToolName or "Weapon"
	end

	self.Prompt.HoldDuration = 0.25
	self.Prompt.MaxActivationDistance = 8
	self.Prompt.Enabled = true

	local promptConn = self.Prompt.Triggered:Connect(function(player)
		self:_OnTriggered(player)
	end)
	table.insert(self.Connections, promptConn)
end

function ToolGiver:Init()
end

function ToolGiver:_OnTriggered(player)
	if self.IsBusy or not self.IsActive then
		return
	end

	local char = player.Character
	if not char then
		return
	end

	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return
	end

	if self.ArmorValue > 0 then
		local currentArmor = tonumber(char:GetAttribute("TempArmor")) or 0

		if currentArmor < self.ArmorValue then
			char:SetAttribute("TempArmor", self.ArmorValue)

			if _G.GetPlayerData then
				local playerData = _G.GetPlayerData(player)
				if playerData and playerData.UpdateCharacterStats then
					playerData:UpdateCharacterStats(char)
				end
			end
			self:_PlaySuccessEffect()
		end
		return
	end

	if not self.ToolName then
		return
	end

	local toolTemplate = ToolsFolder:FindFirstChild(self.ToolName)
	if not toolTemplate then
		return
	end

	local hasTool = player.Backpack:FindFirstChild(self.ToolName) or char:FindFirstChild(self.ToolName)

	if not hasTool then
		local newTool = toolTemplate:Clone()
		newTool.Parent = player.Backpack
		self:_PlaySuccessEffect()
	end
end

function ToolGiver:_PlaySuccessEffect()
	if not self.Button or not self.IsActive then
		return
	end

	self.IsBusy = true
	if self.Prompt then
		self.Prompt.Enabled = false
	end

	self.Button.Color = Color3.fromRGB(255, 0, 0)
	self.Button.Material = Enum.Material.Neon

	task.delay(0.5, function()
		if self.IsActive and self.Button then
			self.Button.Color = self.OriginalColor
			self.Button.Material = self.OriginalMaterial
			if self.Prompt then
				self.Prompt.Enabled = true
			end
			self.IsBusy = false
		end
	end)
end

function ToolGiver:Cleanup()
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
end

return ToolGiver