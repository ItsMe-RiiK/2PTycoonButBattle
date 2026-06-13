local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Modules = ReplicatedStorage:WaitForChild("Modules")

local AutoCollect = require(script.Parent.AutoCollect.AutoCollect)
local CashBooster = require(script.Parent.CashBooster.CashBoosterClass)
local CashGenerator = require(script.Parent.CashGenerator.CashGeneratorClass)
local ClickDropperClass = require(script.Parent.ClickDropper.ClickDropperClass)
local CollectorClass = require(script.Parent.Collector.CollectorClasses)
local Wall = require(script.Parent.Colorized.ObjectColor)
local ConveyorClass = require(script.Parent.Conveyor.ConveyorClass)
local DoorAnim = require(script.Parent.DoorAnimations.DoorAnim)
local BaseFF = require(script.Parent.ForcefieldBase.BaseFF)
local LaserDoorClass = require(script.Parent.LaserDoor.LaserDoorClass)
local LoadoutLocker = require(script.Parent.LoadoutLocker.LoadoutClass)
local PassiveDropperClass = require(script.Parent.PassiveDropper.PassiveDropperClass)
local ReceiverClass = require(script.Parent.Receiver.ReceiverClass)
local Statue = require(script.Parent.Statue.StatueClass)
local TeleporterClass = require(script.Parent.Teleporter.TeleporterClass)
local ToolGiverClass = require(script.Parent.ToolGiver.ToolGiverClass)
local TurretSystem = require(script.Parent.Turret.TurretSystem)
local UpgraderClass = require(script.Parent.Upgrader.UpgraderClass)

local DropLibrary = require(game.ServerScriptService.DropLibrary.DropTemplate)

local Formatter = require(Modules.Functions)

-- FUNGSI LOGIKA PER OBJEK (HANDLER)
local function HandlePassiveDropper(model)
	PassiveDropperClass.new(model)
end

local function HandleClickDropper(model)
	ClickDropperClass.new(model)
end

local function HandleConveyor(model)
	ConveyorClass.new(model)
	if model:FindFirstChild("Receiver") then
		ReceiverClass.new(model)
	end
end

local function HandleUpgrader(model)
	UpgraderClass.new(model)
end

local function HandleCollector(model)
	CollectorClass.new(model)
end

local function HandleLaserDoor(model)
	LaserDoorClass.new(model)
end

local function HandleColor(model)
	Wall.new(model)
end

local function HandleTurret(model)
	TurretSystem.new(model)
end

local function HandleToolGiver(model)
	local giverInstance = ToolGiverClass.new(model)
	giverInstance:Init()
	Wall.new(model) 
end

local function HandleTeleporter(model)
	TeleporterClass.new(model)
end

local function HandleCashGenerator(model)
	CashGenerator.new(model)
end

local function HandleAutoCollect(model)
	AutoCollect.new(model)
end

local function HandleCashBooster(model)
	CashBooster.new(model)
end

local function HandleLoadoutLocker(model)
	LoadoutLocker.new(model)
end

local function HandleDoorAnim(model)
	DoorAnim.new(model)
end

local function HandleStatue(model)
	Statue.new(model)
end

local function HandleForcefield(model)
	BaseFF.new(model)
end

-- [2] CENTRAL REGISTRY (DAFTAR TAG)
local TagHandlers = {
	["PassiveDropper"]  = HandlePassiveDropper,
	["SuperDropper"]    = HandlePassiveDropper,
	["PremiumDropper"]	= HandlePassiveDropper,
	["ClickDropper"]    = HandleClickDropper,
	["Conveyor"]        = HandleConveyor,
	["Upgrader"]        = HandleUpgrader,
	["PremiumUpgrader"]	= HandleUpgrader,
	["SuperUpgrader"]   = HandleUpgrader,
	["Collector"]       = HandleCollector,
	["LaserDoor"]       = HandleLaserDoor,
	["Turret"]          = HandleTurret,
	["ToolGiver"]		= HandleToolGiver,
	["Wall"]   		    = HandleColor,
	["Portal"]			= HandleTeleporter,
	["CashGenerator"]   = HandleCashGenerator,
	["AutoCollect"]		= HandleAutoCollect,
	["CashBooster"]		= HandleCashBooster,
	["LoadoutLocker"]	= HandleLoadoutLocker,
	["DoorAnim"]		= HandleDoorAnim,
	["Statue"]			= HandleStatue,
	["Forcefield"]		= HandleForcefield,
}

local function InitializeItem(instance, tag)
	local handler = TagHandlers[tag]
	if not handler then
		return
	end

	local function RunHandler()
		task.defer(function()
			local success, err = pcall(function()
				handler(instance)
			end)
			if not success then
				warn("❌ Error handling " .. instance.Name .. " ("..tag.."): " .. err)
			end
		end)
	end

	if instance:IsDescendantOf(workspace) then
		RunHandler()
	else
		-- Jika item baru saja di-clone tapi belum di-parent ke Workspace, tunggu sebentar.
		local connection
		connection = instance.AncestryChanged:Connect(function(_, parent)
			if instance:IsDescendantOf(workspace) then
				connection:Disconnect()
				RunHandler()
			end
		end)
	end
end

-- Loop melalui semua Tag yang terdaftar dan pasang Listener
for tag, _ in pairs(TagHandlers) do
	-- 1. Handle Item yang SUDAH ADA di game
	for _, instance in ipairs(CollectionService:GetTagged(tag)) do
		InitializeItem(instance, tag)
	end

	-- 2. Handle item yang BARU DI-CLONE dari ServerStorage ke Workspace
	CollectionService:GetInstanceAddedSignal(tag):Connect(function(instance)
		InitializeItem(instance, tag)
	end)
end