local TweenService = game:GetService("TweenService")

local DoorClass = {}
DoorClass.__index = DoorClass

function DoorClass.new(model)
	local self = setmetatable({}, DoorClass)
	self.Model = model
	self.Hinge = model.PrimaryPart

	self.IsActive = true
	self.Connections = {}
	self.Tween = nil
	self.DelayThread = nil
	self.CFrameValue = nil

	task.defer(function()
		self:_Init()
	end)

	local destroyConn
	destroyConn = self.Model.AncestryChanged:Connect(function(_, parent)
		if not parent or not self.Model:IsDescendantOf(workspace) then
			self:Cleanup()
		end
	end)
	table.insert(self.Connections, destroyConn)

	return self
end

function DoorClass:_Init()
	if not self.IsActive then
		return
	end

	if not self.Hinge then
		warn("DoorClass: Model Pintu '" .. self.Model.Name .. "' tidak memiliki PrimaryPart!")
		return
	end


	local purchasedFolder = self.Model:FindFirstAncestor("PurchasedObjects")
	if not purchasedFolder then
		return
	end

	local tycoon = purchasedFolder.Parent
	if not tycoon then
		return
	end

	-- Hapus pintu palsu (Fake Door)
	local parentName = self.Model.Parent.Name
	local targetFakeName = "Fake" .. parentName

	local fakeDoorModel = tycoon:FindFirstChild(targetFakeName, true)
	if fakeDoorModel then
		fakeDoorModel:Destroy()
	end

	-- [ESTAFET ANIMASI DARI LOCAL]
	local delayTime = (self.Model.Name == "ShipDoor") and 3 or 0.75

	-- Simpan thread agar bisa dibatalkan jika Rebirth terjadi di masa jeda ini
	self.DelayThread = task.delay(delayTime, function()
		self:_Open()
	end)
end

function DoorClass:_Open()
	if not self.IsActive or not self.Model or not self.Model.Parent then
		return
	end

	local tweenInfo = TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local startCFrame = self.Model:GetPivot()

	-- Mengambil data rotasi & posisi dari Atribut (atau nilai default)
	local angleX = self.Model:GetAttribute("AngleX") or 0
	local angleY = self.Model:GetAttribute("AngleY") or 0
	local angleZ = self.Model:GetAttribute("AngleZ")

	local moveX = self.Model:GetAttribute("MoveX") or 0
	local moveY = self.Model:GetAttribute("MoveY") or 0
	local moveZ = self.Model:GetAttribute("MoveZ") or 0

	-- Jika tidak ada atribut AngleZ dan tidak ada pergerakan posisi, default rotasi Z = 110 derajat
	if angleZ == nil then
		angleZ = (moveX == 0 and moveY == 0 and moveZ == 0) and 110 or 0
	end

	local targetCFrame = startCFrame 
		* CFrame.new(moveX, moveY, moveZ)
		* CFrame.Angles(math.rad(angleX), math.rad(angleY), math.rad(angleZ))

	-- Menggunakan CFrameValue untuk melakukan Tweening pada sebuah Model (Teknik Standar)
	self.CFrameValue = Instance.new("CFrameValue")
	self.CFrameValue.Value = startCFrame

	local tweenConn
	tweenConn = self.CFrameValue.Changed:Connect(function(newValue)
		if self.IsActive and self.Model and self.Model.Parent then
			self.Model:PivotTo(newValue)
		end
	end)
	table.insert(self.Connections, tweenConn)

	self.Tween = TweenService:Create(self.CFrameValue, tweenInfo, {Value = targetCFrame})

	local completeConn
	completeConn = self.Tween.Completed:Connect(function()
		if tweenConn then
			tweenConn:Disconnect()
		end
		if completeConn then
			completeConn:Disconnect()
		end
		if self.CFrameValue then
			self.CFrameValue:Destroy()
		end
		self.Tween = nil
	end)

	self.Tween:Play()
end


function DoorClass:Cleanup()
	if not self.IsActive then
		return
	end
	self.IsActive = false

	-- 1. Batalkan Jeda Tunggu
	if self.DelayThread then
		task.cancel(self.DelayThread)
		self.DelayThread = nil
	end

	-- 2. Batalkan Animasi Tweening yang sedang berjalan
	if self.Tween then
		self.Tween:Cancel()
		self.Tween = nil
	end

	-- 3. Hancurkan Value Rotasi
	if self.CFrameValue then
		self.CFrameValue:Destroy()
		self.CFrameValue = nil
	end

	-- 4. Putuskan semua event `.Changed`
	for _, conn in ipairs(self.Connections) do
		if conn and typeof(conn) == "RBXScriptConnection" and conn.Connected then
			conn:Disconnect()
		end
	end
	table.clear(self.Connections)
end

return DoorClass