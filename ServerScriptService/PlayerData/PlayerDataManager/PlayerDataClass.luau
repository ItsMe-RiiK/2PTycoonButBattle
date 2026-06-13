local ReplicatedStorage = game:GetService('ReplicatedStorage')
local DataStoreService = game:GetService('DataStoreService')
local BadgeService = game:GetService('BadgeService')
local ServerScriptService = game:GetService('ServerScriptService')

local PlayerDataFolder = ServerScriptService:WaitForChild('PlayerData')
local Modules = ReplicatedStorage:WaitForChild('Modules')
local Functions = require(Modules.Functions)
local UpgradeConfig = require(Modules.UpgradeConfig)
local IDs = require(Modules.IDs)
local DataStore2 = require(PlayerDataFolder.Datastore2.MainModule)

DataStore2.Combine("DATA ALPHA V0",
	"Cash", "Diamonds", "Life", "Points", "Kills", "Deaths", "TotalQuests",
	"HighestCash", "DailyStreak", "NextDailyClaim", "NextQuestReset",
	"AccumulatedPlaytime", "BoosterTime", "Upgrade_Health",
	"Upgrade_WalkSpeed", "Upgrade_Ammo", "Upgrade_Cash",
	"UnlockedSlots", "ForcefieldUpgrade", "ActiveQuests",
	"Gamepasses", "LoadoutData", "Permanent", "PlaytimeClaimed",
	"RedeemedCodes", "TycoonButtons", "SharedButtons"
)

local BADGE_IDS = {
	Welcome   = 1708319027504096,
	Kills_1K  = 3864587611419262,
	Kills_10K = 1170663795325354,
	Cash_1M   = 312121719386049,
	Cash_1T   = 2346967616471824,
}

local PlayerData = {}
PlayerData.__index = PlayerData

local DefaultData = {
	Cash = 0,
	Diamonds = 0,
	Life = 0,
	Points = 0,
	Kills = 0,
	Deaths = 0,
	TotalQuests = 0,
	HighestCash = 0,

	DailyStreak = 1,
	NextDailyClaim = 0,
	NextQuestReset = 0,
	AccumulatedPlaytime = 0,
	BoosterTime = 0,

	Upgrade_Health = 0,
	Upgrade_WalkSpeed = 0,
	Upgrade_Ammo = 0,
	Upgrade_Cash = 0,
	UnlockedSlots = 3,
	ForcefieldUpgrade = 0,
	
	ActiveQuests = {},
	Gamepasses = {},
	LoadoutData = {},
	Permanent = {},
	PlaytimeClaimed = {},
	RedeemedCodes = {},
	TycoonButtons = {},
	SharedButtons = {},
}

function PlayerData.new(player)
	local self = setmetatable({}, PlayerData)
	self.Player = player

	self.Stores = {}
	self.Connections = {}
	self.AwardedBadges = {}

	for key, defaultVal in pairs(DefaultData) do
		self.Stores[key] = DataStore2(key, player)
	end

	if BADGE_IDS.Welcome then
		self:AwardBadge(BADGE_IDS.Welcome)
	end

	self:SetupVisuals()

	local charAddedConn = self.Player.CharacterAdded:Connect(function(char)
		self:UpdateCharacterStats(char)
	end)
	table.insert(self.Connections, charAddedConn)

	if self.Player.Character then
		task.spawn(function()
			self:UpdateCharacterStats(self.Player.Character)
		end)
	end

	return self
end

function PlayerData:AwardBadge(badgeId)
	if self.AwardedBadges[badgeId] then
		return
	end
	self.AwardedBadges[badgeId] = true 

	task.spawn(function()
		local success, hasBadge = pcall(function()
			return BadgeService:UserHasBadgeAsync(self.Player.UserId, badgeId)
		end)
		if success and not hasBadge then
			pcall(function()
				BadgeService:AwardBadgeAsync(self.Player.UserId, badgeId) 
			end)
		elseif not success then
			self.AwardedBadges[badgeId] = nil 
		end
	end)
end

function PlayerData:SetupVisuals()
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	leaderstats.Parent = self.Player

	local function bindValue(name, storeKey, valueType, parent, formatter)
		local val = Instance.new(valueType)
		val.Name = name
		val.Parent = parent

		local store = self.Stores[storeKey]
		local default = DefaultData[storeKey]
		if type(default) == "number" then
			default = default or 0
		end

		local function updateValue(newValue)
			if formatter and valueType == "StringValue" then
				val.Value = formatter(newValue)
			else
				val.Value = newValue
			end
		end

		task.spawn(function()
			updateValue(store:Get(default))
		end)

		store:OnUpdate(function(newValue)
			updateValue(newValue)
			if string.find(storeKey, "Upgrade_") or storeKey == "ForcefieldUpgrade" then
				self:UpdateCharacterStats()
			end

			if storeKey == "Cash" then
				local currentHighest = self.Stores.HighestCash:Get(0)
				if newValue > currentHighest then
					self.Stores.HighestCash:Set(newValue)
				end

				if newValue >= 1000000 then
					self:AwardBadge(BADGE_IDS.Cash_1M)
				end
				
				if newValue >= 1000000000000 then
					self:AwardBadge(BADGE_IDS.Cash_1T)
				end
				
			elseif storeKey == "Kills" then
				if newValue >= 1000 then
					self:AwardBadge(BADGE_IDS.Kills_1K)
				end
				
				if newValue >= 10000 then
					self:AwardBadge(BADGE_IDS.Kills_10K)
				end
			end
		end)
		return val
	end

	self.PassesFolder = Instance.new("Folder", self.Player)
	self.PassesFolder.Name = "Passes"
	self.PurchasedFolder = Instance.new("Folder", self.Player)
	self.PurchasedFolder.Name = "PurchasedObjects"
	self.SharedFolder = Instance.new("Folder", self.Player)
	self.SharedFolder.Name = "SharedObjects"
	self.UpgradesFolder = Instance.new("Folder", self.Player)
	self.UpgradesFolder.Name = "Upgrades"
	self.PermFolder = Instance.new("Folder", self.Player)
	self.PermFolder.Name = "Permanent"

	local savedPerms = self.Stores.Permanent:Get({})
	for permName, _ in pairs(savedPerms) do
		local pVal = Instance.new("BoolValue")
		pVal.Name = permName
		pVal.Value = true
		pVal.Parent = self.PermFolder
	end

	self.CashDisplay = bindValue("Cash", "Cash", "StringValue", leaderstats, Functions.Format)
	self.LifeDisplay = bindValue("Life", "Life", "StringValue", leaderstats, Functions.Ordinal)
	self.KillsValue  = bindValue("Kills", "Kills", "IntValue", leaderstats) 
	self.DeathsValue = bindValue("Deaths", "Deaths", "IntValue", leaderstats)
	
	self.DiamondsValue = bindValue("Diamonds", "Diamonds", "IntValue", self.Player)
	self.TotalQuests   = bindValue("TotalQuests", "TotalQuests", "IntValue", self.Player)
	self.BoosterTime   = bindValue("Booster", "BoosterTime", "IntValue", self.Player)
	self.Forcefield    = bindValue("Forcefield", "ForcefieldUpgrade", "IntValue", self.Player)

	if IDs.Gamepasses then
		for passName, _ in pairs(IDs.Gamepasses) do
			local bool = Instance.new("BoolValue")
			bool.Name = passName
			bool.Value = false
			bool.Parent = self.PassesFolder
		end
	end
	
	if IDs.Subscriptions then
		for subName, _ in pairs(IDs.Subscriptions) do
			local bool = Instance.new("BoolValue")
			bool.Name = subName
			bool.Value = false
			bool.Parent = self.PassesFolder
		end
	end

	-- 5. Upgrades Folder
	self.UpgradeValues = {}
	self.UpgradeValues.Health 	  = bindValue("Health", "Upgrade_Health", "IntValue", self.UpgradesFolder)
	self.UpgradeValues.WalkSpeed  = bindValue("WalkSpeed", "Upgrade_WalkSpeed", "IntValue", self.UpgradesFolder)
	self.UpgradeValues.Ammo 	  = bindValue("Ammo", "Upgrade_Ammo", "IntValue", self.UpgradesFolder)
	self.UpgradeValues.Cash 	  = bindValue("Cash", "Upgrade_Cash", "IntValue", self.UpgradesFolder)
	self.UpgradesPointsValue	  = bindValue("Points", "Points", "IntValue", self.UpgradesFolder)


	self:LoadTycoonProgress()
	self:LoadGamepassesProgress()
end

function PlayerData:Get(key)
	if self.Stores[key] then
		return self.Stores[key]:Get(DefaultData[key])
	end
	return 0
end

function PlayerData:SaveTycoonButton(buttonName, isShared)
	local storeName = isShared and "SharedButtons" or "TycoonButtons"
	local targetFolder = isShared and self.SharedFolder or self.PurchasedFolder

	local currentData = self.Stores[storeName]:Get({})
	if not currentData[buttonName] then
		local newData = {}
		for k, v in pairs(currentData) do
			newData[k] = v
		end
		newData[buttonName] = true 
		self.Stores[storeName]:Set(newData)
	end

	if not targetFolder:FindFirstChild(buttonName) then
		local bVal = Instance.new("BoolValue")
		bVal.Name = buttonName
		bVal.Value = true
		bVal.Parent = targetFolder
	end
end

function PlayerData:LoadTycoonProgress()
	local function loadButtons(storeName, targetFolder)
		targetFolder:SetAttribute("IsLoaded", false)
		local savedButtons = self.Stores[storeName]:Get({})
		for btnName, _ in pairs(savedButtons) do
			if not targetFolder:FindFirstChild(btnName) then
				local bVal = Instance.new("BoolValue")
				bVal.Name = btnName
				bVal.Value = true
				bVal.Parent = targetFolder
			end
		end
		targetFolder:SetAttribute("IsLoaded", true)
	end

	loadButtons("TycoonButtons", self.PurchasedFolder)
	loadButtons("SharedButtons", self.SharedFolder)
end

function PlayerData:SetPassOwned(passName, isOwned)
	local passValue = self.PassesFolder:FindFirstChild(passName)
	if passValue then
		passValue.Value = isOwned
		self:UpdateCharacterStats()
	end
	if isOwned then
		local store = self.Stores.Gamepasses
		local history = store:Get({})
		if not history[passName] then
			local newHistory = {}
			for k,v in pairs(history) do
				newHistory[k] = v
			end
			newHistory[passName] = true
			store:Set(newHistory)
		end
	end
end

function PlayerData:LoadGamepassesProgress()
	local history = self.Stores.Gamepasses:Get({})
	for passName, _ in pairs(history) do
		self:SetPassOwned(passName, true)
	end
end

function PlayerData:SetPermanentOwned(itemName, isOwned)
	if isOwned then
		local store = self.Stores.Permanent
		local history = store:Get({})
		local newHistory = {}

		for k, v in pairs(history) do
			newHistory[k] = v
		end
		newHistory[itemName] = true
		store:Set(newHistory)

		if self.PermFolder and not self.PermFolder:FindFirstChild(itemName) then
			local pVal = Instance.new("BoolValue")
			pVal.Name = itemName
			pVal.Value = true
			pVal.Parent = self.PermFolder
		end
	end
end

function PlayerData:AddCash(amount)
	self.Stores.Cash:Increment(amount)
end

function PlayerData:AddDiamond(amount)
	self.Stores.Diamonds:Increment(amount)
end

function PlayerData:AddKills(amount)
	self.Stores.Kills:Increment(amount)
end

function PlayerData:AddDeaths(amount)
	self.Stores.Deaths:Increment(amount)
end

function PlayerData:IsCodeRedeemed(code)
	local history = self.Stores.RedeemedCodes:Get({})
	return history[code] == true
end

function PlayerData:MarkCodeRedeemed(code)
	local store = self.Stores.RedeemedCodes
	local history = store:Get({})
	local newHistory = {}

	for k, v in pairs(history) do
		newHistory[k] = v
	end

	newHistory[code] = true
	store:Set(newHistory)
end

function PlayerData:DoRebirth()
	self.Stores.Life:Increment(1)
	self.Stores.Points:Increment(1)
	self.Stores.Cash:Set(0)
	self.Stores.TycoonButtons:Set({}) -- tombol pribadi
	self.Stores.SharedButtons:Set({}) 
	self.PurchasedFolder:ClearAllChildren()
	self.SharedFolder:ClearAllChildren()
end

function PlayerData:UpdateCharacterStats(character)
	if not character then
		character = self.Player.Character
	end
	if not character then
		return
	end

	local humanoid = character:WaitForChild("Humanoid", 5) 
	if not humanoid then
		return
	end

	local baseHP = 100
	if self.PassesFolder and self.PassesFolder:FindFirstChild("X2_Health") and self.PassesFolder.X2_Health.Value then
		baseHP = baseHP * 2
	end

	local hpLevel = self.UpgradeValues.Health.Value
	local hpPerLevel = UpgradeConfig.Health.amount or 4

	local permanentHP = baseHP + (hpLevel * hpPerLevel)

	if self.PassesFolder and self.PassesFolder:FindFirstChild("ArmorBody") and self.PassesFolder.ArmorBody.Value then
		permanentHP = permanentHP + 50
	end

	local tempArmor = character:GetAttribute("TempArmor") or 0
	local totalHP = permanentHP + tempArmor

	if humanoid.MaxHealth ~= totalHP then
		local oldMax = humanoid.MaxHealth
		humanoid.MaxHealth = totalHP

		if tempArmor == 0 then
			humanoid.Health = totalHP
		elseif oldMax == permanentHP then
		end
	end

	if not character:GetAttribute("CoilSpeed") then
		local baseSpeed = 16
		local speedLevel = self.UpgradeValues.WalkSpeed.Value
		local speedPerLevel = UpgradeConfig.WalkSpeed.amount or 1
		humanoid.WalkSpeed = baseSpeed + (speedLevel * speedPerLevel)
	end
end

function PlayerData:SaveToGlobalLeaderboard()
	local function safeSave(key, value, isLogScale)
		task.spawn(function()
			local valToSave = tonumber(value) or 0

			if valToSave <= 0 then
				valToSave = 0
			elseif isLogScale then
				valToSave = math.floor(math.log10(valToSave) * 1000000)
			else
				valToSave = math.floor(valToSave)
				local MAX_ODS_VALUE = 9000000000000000000
				if valToSave > MAX_ODS_VALUE then
					valToSave = MAX_ODS_VALUE
				end
			end

			local ods = DataStoreService:GetOrderedDataStore(key)
			local retries = 3
			while retries > 0 do
				local success = pcall(function()
					ods:SetAsync(self.Player.UserId, valToSave)
				end)
				if success then
					break
				end
				retries = retries - 1
				task.wait(1)
			end
		end)
	end

	safeSave("TopCash", self:Get("HighestCash"), true)
	safeSave("TopKills", self:Get("Kills"), false)
	safeSave("TopQuests", self:Get("TotalQuests"), false)
	safeSave("TopRebirths", self:Get("Life"), false)
end

function PlayerData:Destroy()
	for _, conn in ipairs(self.Connections) do
		if conn.Connected then
			conn:Disconnect()
		end
	end
	table.clear(self.Connections)
	self.AwardedBadges = nil
end

return PlayerData