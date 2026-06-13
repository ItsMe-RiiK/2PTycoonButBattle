local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local PhysicsService = game:GetService("PhysicsService")

local NoclipGroup = "AdminNoclip"

local DataStoreService = game:GetService("DataStoreService")
local CompensationStore = DataStoreService:GetDataStore("OfflineCompensation_V1")
local IDs = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("IDs"))

local RemoteAdmin = Remotes:WaitForChild("WujudAsli") 

local Admin = {}
Admin.__index = Admin

local SETTINGS = {
	Prefixes = {"/"},
	Admins = {
		[8145412664] = true,
		[10148208826] = true, 
	}
}

local ServerEvents = ServerStorage:WaitForChild("BindEvent")
local TriggerNuke = ServerEvents:WaitForChild("Nuke")
local TriggerAirdrop = ServerEvents:WaitForChild("Airdrop")
local TriggerDiamond = ServerEvents:WaitForChild('Diamond')

pcall(function()
	PhysicsService:RegisterCollisionGroup(NoclipGroup)
	PhysicsService:CollisionGroupSetCollidable(NoclipGroup, "Default", false)
	PhysicsService:CollisionGroupSetCollidable(NoclipGroup, NoclipGroup, false) 
end)

local function CheckOfflineCompensation(player)
	local success, pendingItems = pcall(function()
		return CompensationStore:GetAsync(tostring(player.UserId))
	end)

	if success and pendingItems then
		task.wait(4) 
		local data = _G.GetPlayerData(player)
		if data then
			local claimedAny = false
			for objName, _ in pairs(pendingItems) do
				data:SetPermanentOwned(objName, true)
				claimedAny = true
			end

			if claimedAny then
				pcall(function()
					CompensationStore:RemoveAsync(tostring(player.UserId))
				end)
				print("🎁 " .. player.Name .. " menerima item permanen kompensasi offline mereka.")
			end
		end
	end
end

Players.PlayerAdded:Connect(function(player)
	task.spawn(function()
		CheckOfflineCompensation(player)
	end)
end)

for _, p in ipairs(Players:GetPlayers()) do
	task.spawn(function()
		CheckOfflineCompensation(p)
	end)
end

Admin.Commands = {}
function Admin:FindPlayer(nameString, executor)
	if not nameString or nameString == "me" or nameString == "" then
		return executor
	end
	
	if nameString == "all" then
		return "all"
	end
	
	for _, p in pairs(Players:GetPlayers()) do
		if string.sub(string.lower(p.Name), 1, string.len(nameString)) == string.lower(nameString) then
			return p
		end
		if string.sub(string.lower(p.DisplayName), 1, string.len(nameString)) == string.lower(nameString) then
			return p
		end
	end
	return nil
end

function Admin:Register(name, aliases, func)
	local cmdData = {Func = func, Aliases = aliases}
	Admin.Commands[string.lower(name)] = cmdData
	for _, alias in pairs(aliases) do
		Admin.Commands[string.lower(alias)] = cmdData
	end
end

-- [DAFTAR COMMAND]
function Admin:LoadCommands()
	-- 1. Check Stats (/check [player])
	self:Register("check", {"stats", "info"}, function(sender, args)
		local target = self:FindPlayer(args[1], sender)
		if target and target ~= "all" then
			local data = _G.GetPlayerData(target)
			if data then
				print("=== STATS FOR "..target.Name.." ===")
				print("Cash:", data:Get("Cash")) 
				print("Diamonds:", data:Get("Diamonds"))
				print("Life:", data:Get("Life"))
				warn("Cek output console (F9) untuk melihat stats.")
			end
		end
	end)

	-- 2. Add Cash (/cash <amount> [player])
	self:Register("cash", {"money", "cs"}, function(sender, args)
		local amount = tonumber(args[1])
		if not amount or amount < 0 then
			return
		end

		local target = self:FindPlayer(args[2], sender)

		local function doCash(p)
			local data = _G.GetPlayerData(p)
			if data then
				data:AddCash(amount)
			end
		end

		if target == "all" then
			for _, p in pairs(Players:GetPlayers()) do
				doCash(p)
			end
		elseif target then
			doCash(target)
		end
	end)

	-- 3. Add Diamond (/diamond <amount> [player])
	self:Register("diamond", {"dm"}, function(sender, args)
		local amount = tonumber(args[1])
		if not amount or amount < 0 then
			return
		end
		local target = self:FindPlayer(args[2], sender)

		if target and target ~= "all" then
			local data = _G.GetPlayerData(target)
			if data then
				data:AddDiamond(amount)
			end
		end
	end)

	-- 4. WalkSpeed (/speed <amount> [player])
	self:Register("speed", {"ws"}, function(sender, args)
		local amount = tonumber(args[1]) or 16
		amount = math.max(0, amount) 
		local target = self:FindPlayer(args[2], sender)

		if target and target ~= "all" and target.Character then
			local hum = target.Character:FindFirstChild("Humanoid")
			if hum then
				if not target:GetAttribute("OriginalWalkSpeed") then
					target:SetAttribute("OriginalWalkSpeed", hum.WalkSpeed)
				end

				target:SetAttribute("IsAdminSpeed", true)
				hum.WalkSpeed = amount
				if amount > 20 then
					target.Character:SetAttribute("AdminSpeed", true) 
				else
					target.Character:SetAttribute("AdminSpeed", nil)
				end
			end
		end	
	end)

	-- 5. Trigger Nuke (/nuke)
	self:Register("nuke", {"boom"}, function(sender, args)
		if TriggerNuke then
			TriggerNuke:Fire(sender)
		end
	end)

	-- 6. Trigger Airdrop
	self:Register("airdrop", {"rain"}, function(sender, args)
		if TriggerAirdrop then
			TriggerAirdrop:Fire(sender.Name)
		end
	end)

	-- 7. Kick Player (/kick <player> [reason])
	self:Register("kick", {}, function(sender, args)
		local target = self:FindPlayer(args[1])
		if target and target ~= "all" then
			local reason = table.concat(args, " ", 2)
			if reason == "" then
				reason = "You have been kicked by developer."
			end
			target:Kick(reason)
		end
	end)

	-- 8. Ban (/Ban <player> [reason] [hours]/[Permanent (blank)])
	self:Register("ban", {"banned", "bann"}, function(sender, args)
		local input = args[1]
		if not input then
			return
		end

		local hours = tonumber(args[2])
		local reasonIndex = hours and 3 or 2
		local reason = table.concat(args, " ", reasonIndex)
		if reason == "" then
			reason = "Violation of rules"
		end

		local targetUserId = nil
		local targetPlayer = self:FindPlayer(input, sender)

		if targetPlayer and targetPlayer ~= "all" then
			targetUserId = targetPlayer.UserId
		else
			if tonumber(input) then
				targetUserId = tonumber(input)
			else
				local success, id = pcall(function()
					return Players:GetUserIdFromNameAsync(input)
				end)
				if success then
					targetUserId = id
				else
					warn("❌ User tidak ditemukan.")
					return
				end
			end
		end

		if targetUserId then
			local banConfig = {
				UserIds = {targetUserId},
				Duration = (hours and hours > 0) and (hours * 3600) or -1, -- -1 berarti Permanen
				DisplayReason = reason,
				PrivateReason = "Banned by Admin: " .. sender.Name,
				ExcludeAltAccounts = false, -- PENTING: Set false agar akun ALT juga ikut di-ban!
				ApplyToUniverse = true
			}

			local success, err = pcall(function()
				Players:BanAsync(banConfig)
			end)

			if success then
				local banType = (hours and hours > 0) and ("Temporary ("..hours.." Hours)") or "Permanent"
				print("✅ SUCCESS: " .. banType .. " Ban applied to ID " .. targetUserId .. " (Beserta Alt-nya)")
			else
				warn("❌ ERROR: Gagal melakukan ban via Roblox API. " .. tostring(err))
			end
		end
	end)

	-- 9. Unban Player (/unban <username/id>)
	self:Register("unban", {"pardon"}, function(sender, args)
		local input = args[1]
		if not input then
			return
		end

		local targetUserId = nil
		if tonumber(input) then
			targetUserId = tonumber(input)
		else
			local success, id = pcall(function()
				return Players:GetUserIdFromNameAsync(input)
			end)
			if success then
				targetUserId = id
			else
				warn("❌ Username tidak ditemukan di database Roblox.")
				return
			end
		end

		if targetUserId then
			local unbanConfig = {
				UserIds = {targetUserId},
				ApplyToUniverse = true
			}

			local success, err = pcall(function()
				Players:UnbanAsync(unbanConfig)
			end)

			if success then
				print("✅ SUCCESS: Unbanned ID " .. targetUserId .. " (Beserta Alt-nya)")
			else
				warn("❌ ERROR: Gagal melakukan unban via Roblox API. " .. tostring(err))
			end
		end
	end)

	-- 10. Give Gamepass (/givepass <PassName> [player])
	self:Register("givepass", {"grantpass", "gp"}, function(sender, args)
		local passName = args[1]
		local target = self:FindPlayer(args[2], sender)
		if passName and target and target ~= "all" then
			local data = _G.GetPlayerData(target)
			if data then
				data:SetPassOwned(passName, true)
			end
		end
	end)

	-- 11. Reset (/reset [player])
	self:Register("reset", {"wipe"}, function(sender, args)
		local target = self:FindPlayer(args[1], sender)
		if target and target ~= "all" then
			local data = _G.GetPlayerData(target)
			if data and data.Stores then

				-- 1. Reset Stats Dasar
				if data.Stores.Cash then data.Stores.Cash:Set(0) end
				if data.Stores.Diamonds then data.Stores.Diamonds:Set(0) end
				if data.Stores.Life then data.Stores.Life:Set(0) end
				if data.Stores.Points then data.Stores.Points:Set(0) end
				if data.Stores.Kills then data.Stores.Kills:Set(0) end
				if data.Stores.Deaths then data.Stores.Deaths:Set(0) end

				-- 2. Reset Progress, Rekor, & Waktu (Data Baru yang ditambahkan)
				if data.Stores.TotalQuests then data.Stores.TotalQuests:Set(0) end
				if data.Stores.HighestCash then data.Stores.HighestCash:Set(0) end
				if data.Stores.DailyStreak then data.Stores.DailyStreak:Set(1) end
				if data.Stores.NextDailyClaim then data.Stores.NextDailyClaim:Set(0) end
				if data.Stores.NextQuestReset then data.Stores.NextQuestReset:Set(0) end
				if data.Stores.AccumulatedPlaytime then data.Stores.AccumulatedPlaytime:Set(0) end
				if data.Stores.BoosterTime then data.Stores.BoosterTime:Set(0) end

				-- 3. Reset Upgrade & Slot
				if data.Stores.Upgrade_Health then data.Stores.Upgrade_Health:Set(0) end
				if data.Stores.Upgrade_WalkSpeed then data.Stores.Upgrade_WalkSpeed:Set(0) end
				if data.Stores.Upgrade_Ammo then data.Stores.Upgrade_Ammo:Set(0) end
				if data.Stores.Upgrade_Cash then data.Stores.Upgrade_Cash:Set(0) end
				if data.Stores.UnlockedSlots then data.Stores.UnlockedSlots:Set(3) end -- Default 3
				if data.Stores.ForcefieldUpgrade then data.Stores.ForcefieldUpgrade:Set(0) end

				-- 4. Reset Array/Table Data
				if data.Stores.TycoonButtons then data.Stores.TycoonButtons:Set({}) end
				if data.Stores.SharedButtons then data.Stores.SharedButtons:Set({}) end
				if data.Stores.Permanent then data.Stores.Permanent:Set({}) end
				if data.Stores.ActiveQuests then data.Stores.ActiveQuests:Set({}) end
				if data.Stores.Gamepasses then data.Stores.Gamepasses:Set({}) end
				if data.Stores.LoadoutData then data.Stores.LoadoutData:Set({}) end
				if data.Stores.PlaytimeClaimed then data.Stores.PlaytimeClaimed:Set({}) end
				if data.Stores.RedeemedCodes then data.Stores.RedeemedCodes:Set({}) end

				-- 5. Bersihkan Folder Visual/Fisik di Player
				if data.PurchasedFolder then data.PurchasedFolder:ClearAllChildren() end
				if data.SharedFolder then data.SharedFolder:ClearAllChildren() end
				if data.PermFolder then data.PermFolder:ClearAllChildren() end

				-- 6. Reset Gamepasses/Subscriptions BoolValues di dalam PassesFolder
				if data.PassesFolder then
					for _, passVal in ipairs(data.PassesFolder:GetChildren()) do
						if passVal:IsA("BoolValue") then
							passVal.Value = false
						end
					end
				end

				-- 7. Update Status Karakter (Karena Upgrade dan Gamepass telah direset)
				data:UpdateCharacterStats()
			end

			if _G.RegenerateTycoonForRebirth then
				_G.RegenerateTycoonForRebirth(target)
			end
			print("✅ Data Wipe sukses (Total) untuk: " .. target.Name)
		end
	end)

	-- 12. Fly
	self:Register("fly", {"fl", "f"}, function(sender, args)
		local speed = 1
		local targetName = nil

		if args[1] then
			if tonumber(args[1]) then
				speed = tonumber(args[1])
				if args[2] then
					targetName = args[2]
				end
			else
				targetName = args[1]
			end
		end

		local target = self:FindPlayer(targetName, sender)

		local function applyFly(p)
			if p.Character then
				local hum = p.Character:FindFirstChild("Humanoid")
				if hum then
					if not p:GetAttribute("OriginalWalkSpeed") then
						p:SetAttribute("OriginalWalkSpeed", hum.WalkSpeed)
					end
					p:SetAttribute("IsAdminSpeed", true)
				end

				p.Character:SetAttribute("AdminFly", true)
			end
			RemoteAdmin:FireClient(p, "Fly", speed)
		end

		if target == "all" then
			for _, p in pairs(Players:GetPlayers()) do
				applyFly(p)
			end
		elseif target then
			applyFly(target)
		end
	end)

	-- 13. Unfly (/unfly [player])
	self:Register("unfly", {"nf", "uf"}, function(sender, args)
		local target = self:FindPlayer(args[1], sender)

		local function removeFly(p)
			RemoteAdmin:FireClient(p, "Unfly")

			if p.Character then
				p.Character:SetAttribute("AdminFly", nil)

				local hum = p.Character:FindFirstChild("Humanoid")
				local originalSpeed = p:GetAttribute("OriginalWalkSpeed")

				if hum and originalSpeed then
					hum.WalkSpeed = originalSpeed
					p:SetAttribute("OriginalWalkSpeed", nil)
					p:SetAttribute("IsAdminSpeed", nil)
				elseif hum then
					hum.WalkSpeed = 16
				end
			end
		end

		if target == "all" then
			for _, p in pairs(Players:GetPlayers()) do
				removeFly(p)
			end
		elseif target then
			removeFly(target)
		end
	end)

	-- 14. Bring
	self:Register("bring", {"tphe"}, function(sender, args)
		local target = self:FindPlayer(args[1], sender)
		if not target or not target.Character or not sender.Character then
			return
		end

		local targetChar = target.Character
		local targetRoot = targetChar:FindFirstChild("HumanoidRootPart")
		local adminRoot = sender.Character:FindFirstChild("HumanoidRootPart")

		if targetRoot and adminRoot then
			targetChar:SetAttribute("AdminTeleport", true)
			targetRoot.CFrame = adminRoot.CFrame * CFrame.new(0, 0, -5)
			targetRoot.AssemblyLinearVelocity = Vector3.zero
			task.delay(1, function()
				if targetChar and targetChar.Parent then
					targetChar:SetAttribute("AdminTeleport", nil)
				end
			end)
		end
	end)

	-- 15. tp to
	self:Register("tpto", {"tpme"}, function(sender, args)
		local target = self:FindPlayer(args[1], sender)
		if not target or not target.Character or not sender.Character then
			return
		end

		local adminChar = sender.Character
		local adminRoot = adminChar:FindFirstChild("HumanoidRootPart")
		local targetRoot = target.Character:FindFirstChild("HumanoidRootPart")

		if adminRoot and targetRoot then
			adminChar:SetAttribute("AdminTeleport", true)
			adminRoot.CFrame = targetRoot.CFrame * CFrame.new(0, 0, -5)
			adminRoot.AssemblyLinearVelocity = Vector3.zero
			adminRoot.AssemblyAngularVelocity = Vector3.zero

			task.delay(1, function()
				if adminChar and adminChar.Parent then
					adminChar:SetAttribute("AdminTeleport", nil)
				end
			end)
		end
	end)

	-- 16. Invisible
	self:Register("invisible", {"invis"}, function(sender, args)
		local target = self:FindPlayer(args[1], sender)

		local function hideParts(container)
			for _, part in pairs(container:GetDescendants()) do
				if part:IsA("BasePart") or part:IsA("Decal") or part:IsA("Texture") then
					if part:GetAttribute("OrigTrans") == nil then
						part:SetAttribute("OrigTrans", part.Transparency)
					end

					if part.Name ~= "HumanoidRootPart" then
						part.Transparency = 1
					end

				elseif part:IsA("ParticleEmitter") or part:IsA("Trail") or part:IsA("Beam") or part:IsA("Light") or part:IsA("Fire") or part:IsA("Sparkles") then
					if part:GetAttribute("OrigEnabled") == nil then
						part:SetAttribute("OrigEnabled", part.Enabled)
					end

					part.Enabled = false
				end
			end
		end

		local function makeInvisible(player)
			if player.Character then
				hideParts(player.Character)
			end
			
			local backpack = player:FindFirstChild("Backpack")
			if backpack then
				hideParts(backpack)
			end
		end

		if target == "all" then
			for _, p in pairs(game.Players:GetPlayers()) do
				makeInvisible(p)
			end
		elseif target then
			makeInvisible(target)
		end
	end)

	-- 17. Visible
	self:Register("visible", {"vis"}, function(sender, args)
		local target = self:FindPlayer(args[1], sender)

		local function showParts(container)
			for _, part in pairs(container:GetDescendants()) do
				if part:IsA("BasePart") or part:IsA("Decal") or part:IsA("Texture") then
					local origTrans = part:GetAttribute("OrigTrans")
					if origTrans ~= nil then
						part.Transparency = origTrans
						part:SetAttribute("OrigTrans", nil)
					end

				elseif part:IsA("ParticleEmitter") or part:IsA("Trail") or part:IsA("Beam") or part:IsA("Light") or part:IsA("Fire") or part:IsA("Sparkles") then
					local origEnabled = part:GetAttribute("OrigEnabled")
					if origEnabled ~= nil then
						part.Enabled = origEnabled
						part:SetAttribute("OrigEnabled", nil)
					end
				end
			end
		end

		local function makeVisible(player)
			if player.Character then
				showParts(player.Character)
			end
			local backpack = player:FindFirstChild("Backpack")
			if backpack then
				showParts(backpack)
			end
		end

		if target == "all" then
			for _, p in pairs(game.Players:GetPlayers()) do
				makeVisible(p)
			end
		elseif target then
			makeVisible(target)
		end
	end)

	-- 18. Freeze
	self:Register("freeze", {"stop", "fz"}, function(sender, args)
		local target = self:FindPlayer(args[1], sender)
		local function freezeChar(char)
			local root = char:FindFirstChild("HumanoidRootPart")
			if root then
				root.Anchored = true
			end
		end
		if target == "all" then
			for _, p in pairs(game.Players:GetPlayers()) do
				if p.Character then
					freezeChar(p.Character)
				end
			end
		elseif target and target.Character then
			freezeChar(target.Character)
		end
	end)

	-- 19. Unfreeze
	self:Register("unfreeze", {"move", "unfz"}, function(sender, args)
		local target = self:FindPlayer(args[1], sender)
		local function unfreezeChar(char)
			local root = char:FindFirstChild("HumanoidRootPart")
			if root then
				root.Anchored = false
			end
		end
		if target == "all" then
			for _, p in pairs(game.Players:GetPlayers()) do
				if p.Character then
					unfreezeChar(p.Character)
				end
			end
		elseif target and target.Character then
			unfreezeChar(target.Character)
		end
	end)

	-- 20. Add kill
	self:Register("addkill", {"givekill", "gk"}, function(sender, args)
		local amount = tonumber(args[1]) or 1
		if amount < 0 then
			return
		end
		local targetName = args[2]
		local target = self:FindPlayer(targetName, sender)

		if target then
			local data = _G.GetPlayerData(target)
			if data then
				data:AddKills(amount)
			end
		end
	end)

	-- 21. Add Death
	self:Register("adddeath", {"givedeath", "gd"}, function(sender, args)
		local amount = tonumber(args[1]) or 1
		if amount < 0 then
			return
		end
		local targetName = args[2]
		local target = self:FindPlayer(targetName, sender)

		if target then
			local data = _G.GetPlayerData(target)
			if data then
				data:AddDeaths(amount)
			end
		end
	end)

	-- 22. Add Rebirth
	self:Register("rebirth", {"addrebirth", "rbr"}, function(sender, args)
		local amount = tonumber(args[1]) or 1
		if amount < 0 then
			return
		end
		local target = self:FindPlayer(args[2], sender)

		local function executeRebirth(p)
			if _G.PerformRebirth then
				_G.PerformRebirth(p, true, amount)
			end
		end

		if target == "all" then
			for _, p in pairs(game.Players:GetPlayers()) do
				executeRebirth(p)
			end
		elseif target then
			executeRebirth(target)
		end
	end)

	-- 23. View / Spectate (/view <player>)
	self:Register("view", {"spectate", "vw"}, function(sender, args)
		local target = self:FindPlayer(args[1], sender)
		if target and target ~= "all" then
			RemoteAdmin:FireClient(sender, "View", target)
		end
	end)

	-- 24. Unview / Unspectate (/unview)
	self:Register("unview", {"stopview", "unvw"}, function(sender, args)
		RemoteAdmin:FireClient(sender, "Unview")
	end)

	-- 25. Give Tool (/givetool <toolname> [player])
	self:Register("givetool", {"granttool", "gt"}, function(sender, args)
		local searchName = args[1]
		local target = self:FindPlayer(args[2], sender)

		if not searchName then
			return
		end

		local toolsFolder = ServerStorage:FindFirstChild("Tools")
		if not toolsFolder then
			warn("❌ Folder 'Tools' tidak ditemukan di ServerStorage!") 
			return 
		end
		
		local toolSource = nil
		local lowerSearch = string.lower(searchName)

		for _, tool in pairs(toolsFolder:GetChildren()) do
			if string.find(string.lower(tool.Name), lowerSearch, 1, true) then
				toolSource = tool
				break
			end
		end

		if toolSource then
			local function give(p)
				local newTool = toolSource:Clone()
				newTool.Parent = p.Backpack
			end

			if target == "all" then
				for _, p in pairs(Players:GetPlayers()) do
					give(p)
				end
			elseif target then
				give(target)
			end
			print("✅ Berhasil memberikan: " .. toolSource.Name)
		else
			warn("❌ Tool dengan kata kunci '"..tostring(searchName).."' tidak ditemukan.")
		end
	end)

	-- 26. Ungive Tool (/ungivetool <toolname> [player])
	self:Register("ungivetool", {"removetool", "rt"}, function(sender, args)
		local searchName = args[1]
		local target = self:FindPlayer(args[2], sender)

		if not searchName then
			return
		end

		local lowerSearch = string.lower(searchName)

		local function removeTool(p)
			-- Hapus dari Backpack
			if p.Backpack then
				for _, tool in pairs(p.Backpack:GetChildren()) do
					if string.find(string.lower(tool.Name), lowerSearch, 1, true) then
						tool:Destroy()
					end
				end
			end
			-- Hapus dari Character (jika tool sedang dipegang)
			if p.Character then
				for _, tool in pairs(p.Character:GetChildren()) do
					if tool:IsA("Tool") and string.find(string.lower(tool.Name), lowerSearch, 1, true) then
						tool:Destroy()
					end
				end
			end
		end

		if target == "all" then
			for _, p in pairs(Players:GetPlayers()) do
				removeTool(p)
			end
		elseif target then
			removeTool(target)
		end
	end)

	-- 27. Noclip
	self:Register("noclip", {"nc"}, function(sender, args)
		local target = self:FindPlayer(args[1], sender)
		local function startNoclip(p)
			if p.Character then
				p.Character:SetAttribute("IsNoclip", true)
				for _, part in pairs(p.Character:GetDescendants()) do
					if part:IsA("BasePart") then
						part.CollisionGroup = NoclipGroup
					end
				end
			end
		end

		if target == "all" then
			for _, p in pairs(Players:GetPlayers()) do
				startNoclip(p)
			end
		elseif target then
			startNoclip(target)
		end
	end)

	-- 28. Clip / Un-noclip
	self:Register("clip", {"cli"}, function(sender, args)
		local target = self:FindPlayer(args[1], sender)

		local function stopNoclip(p)
			if p.Character then
				p.Character:SetAttribute("IsNoclip", nil)
				if p.Character:FindFirstChild("NoclipIndicator") then
					p.Character.NoclipIndicator:Destroy()
				end
				for _, part in pairs(p.Character:GetDescendants()) do
					if part:IsA("BasePart") then
						part.CollisionGroup = "Default"
						part.CanCollide = true
					end
				end

				local hum = p.Character:FindFirstChild("Humanoid")
				if hum then
					hum:ChangeState(Enum.HumanoidStateType.GettingUp)
				end
			end
		end

		if target == "all" then
			for _, p in pairs(Players:GetPlayers()) do
				stopNoclip(p)
			end
		elseif target then
			stopNoclip(target)
		end
	end)

	-- 29. Godmode
	self:Register("god", {"g"}, function(sender, args)
		local target = self:FindPlayer(args[1], sender)

		local function applyGod(p)
			if p.Character then
				local hum = p.Character:FindFirstChild("Humanoid")
				if hum then
					if not p:GetAttribute("OriginalMaxHealth") then
						p:SetAttribute("OriginalMaxHealth", hum.MaxHealth)
					end

					p:SetAttribute("IsGod", true)
					hum.MaxHealth = math.huge
					hum.Health = math.huge
				end
			end
		end

		if target == "all" then
			for _, p in pairs(Players:GetPlayers()) do
				applyGod(p)
			end
		elseif target then
			applyGod(target)
		end
	end)

	-- 30. Ungod
	self:Register("ungod", {"ug"}, function(sender, args)
		local target = self:FindPlayer(args[1], sender)
		local function removeGod(p)
			if p.Character then
				local hum = p.Character:FindFirstChild("Humanoid")
				if hum then
					local original = p:GetAttribute("OriginalMaxHealth")
					if original then
						hum.MaxHealth = original
						hum.Health = original
					else
						hum.MaxHealth = 100
						hum.Health = 100
					end

					p:SetAttribute("IsGod", nil)
					p:SetAttribute("OriginalMaxHealth", nil)
				end
			end
		end

		if target == "all" then
			for _, p in pairs(Players:GetPlayers()) do
				removeGod(p)
			end
		elseif target then
			removeGod(target)
		end
	end)
	
	-- 31. Give permanent item (compensation for data wiped)
	self:Register("giveperm", {"grantperm", "gpo"}, function(sender, args)
		local targetInput = args[1]
		local objectName = args[2]

		if not targetInput or not objectName then
			warn("❌ Penggunaan: /giveperm <Username/UserId> <ObjectName>")
			return
		end

		local isValid = false
		if (IDs.Buttons and IDs.Buttons[objectName]) or (IDs.DiamondButtons and IDs.DiamondButtons[objectName]) then
			isValid = true
		end

		if not isValid then
			warn("❌ ERROR: Objek '" .. objectName .. "' bukan item permanen yang valid di modul IDs.")
			return
		end

		local targetUserId = nil
		local targetName = targetInput
		local targetPlayer = self:FindPlayer(targetInput, sender)

		-- Mencari UserId (Baik online maupun offline)
		if targetPlayer and targetPlayer ~= "all" then
			targetUserId = targetPlayer.UserId
			targetName = targetPlayer.Name
		else
			if tonumber(targetInput) then
				targetUserId = tonumber(targetInput)
			else
				local success, id = pcall(function()
					return Players:GetUserIdFromNameAsync(targetInput)
				end)
				if success then
					targetUserId = id
				else
					warn("❌ ERROR: User dengan nama '" .. targetInput .. "' tidak ditemukan.")
					return
				end
			end
		end

		if targetUserId then
			if targetPlayer and targetPlayer ~= "all" then
				local data = _G.GetPlayerData(targetPlayer)
				if data then
					data:SetPermanentOwned(objectName, true)
					print("✅ SUKSES: Memberikan " .. objectName .. " ke " .. targetName .. " (Online)")
				end
			else
				-- JIKA PLAYER OFFLINE: Simpan ke CompensationStore
				local success, err = pcall(function()
					local pending = CompensationStore:GetAsync(tostring(targetUserId)) or {}
					pending[objectName] = true
					CompensationStore:SetAsync(tostring(targetUserId), pending)
				end)

				if success then
					print("✅ SUKSES: Memberikan " .. objectName .. " ke ID " .. targetUserId .. " (Offline/Pending). Akan diterima saat login.")
				else
					warn("❌ ERROR: Gagal menyimpan data kompensasi offline. " .. tostring(err))
				end
			end
		end
	end)
	-- 32. ESP (/esp [player/all]) (double toggle on/off esp)
	self:Register("esp", {"wallhack", "wh"}, function(sender, args)
		local playerGui = sender:FindFirstChild("PlayerGui")
		if not playerGui then
			return
		end

		-- Cek apakah ESP sudah menyala
		local existingEsp = playerGui:FindFirstChild("AdminESP_UI")
		if existingEsp then
			existingEsp:Destroy()

			-- Jika admin hanya mengetik /esp (tanpa nama), berarti dia murni ingin mematikan ESP
			if not args[1] then
				print("⚪ ESP Dinonaktifkan")
				return
			end
		end

		-- Menentukan Target
		local targetInput = args[1]
		local target

		if not targetInput or targetInput == "all" then
			target = "all"
		else
			target = self:FindPlayer(targetInput, sender)
			-- Cegah error jika player tidak ditemukan atau admin mencoba ESP dirinya sendiri
			if not target or target == sender then
				warn("❌ Player tidak ditemukan atau tidak valid!")
				return
			end
		end

		print("🟢 ESP Diaktifkan untuk: " .. (target == "all" and "Semua Player" or target.Name))

		-- Setup UI Wadah ESP
		local espUI = Instance.new("ScreenGui")
		espUI.Name = "AdminESP_UI"
		espUI.ResetOnSpawn = false
		espUI.Parent = playerGui

		local connections = {}

		local function createESP(targetPlayer)
			if targetPlayer == sender then
				return
			end

			local function setupChar(char)
				local head = char:WaitForChild("Head", 5)
				local hum = char:WaitForChild("Humanoid", 5)
				if not head or not hum then
					return
				end

				-- 1. Membuat Teks Nama & HP (BillboardGui)
				local bg = Instance.new("BillboardGui")
				bg.Name = targetPlayer.Name .. "_Text"
				bg.Adornee = head
				bg.AlwaysOnTop = true 
				bg.Size = UDim2.new(0, 100, 0, 40)
				bg.StudsOffset = Vector3.new(0, 3, 0)
				bg.Parent = espUI

				local label = Instance.new("TextLabel")
				label.Size = UDim2.new(1, 0, 1, 0)
				label.BackgroundTransparency = 1
				label.Font = Enum.Font.GothamBold
				label.TextSize = 12
				label.TextStrokeTransparency = 0 
				label.Parent = bg

				-- 2. Membuat Highlight Seluruh Badan
				local highlight = Instance.new("Highlight")
				highlight.Name = targetPlayer.Name .. "_Highlight"
				highlight.Adornee = char
				highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
				highlight.FillTransparency = 0.5
				highlight.OutlineTransparency = 0
				highlight.Parent = espUI

				-- Fungsi pewarnaan warna tim (Berlaku untuk Teks & Highlight)
				local function updateColor()
					pcall(function()
						local teamColor = Color3.fromRGB(95, 95, 95)
						if targetPlayer.Team then
							teamColor = targetPlayer.Team.TeamColor.Color
						end

						label.TextColor3 = teamColor
						highlight.FillColor = teamColor
						highlight.OutlineColor = teamColor
					end)
				end

				-- Fungsi update HP & Status Hidup
				local function updateText()
					if hum.Health > 0 then
						label.Text = targetPlayer.Name .. "\n[" .. math.floor(hum.Health) .. " HP]"
						highlight.Enabled = true
						updateColor()
					else
						label.Text = targetPlayer.Name .. "\n[DEAD]"
						label.TextColor3 = Color3.fromRGB(150, 150, 150)
						highlight.Enabled = false
					end
				end

				updateText()

				local hpConn = hum.HealthChanged:Connect(updateText)
				local teamConn = targetPlayer:GetPropertyChangedSignal("TeamColor"):Connect(updateColor)

				table.insert(connections, hpConn)
				table.insert(connections, teamConn)
			end

			-- Terapkan ke karakter yang hidup sekarang
			if targetPlayer.Character then
				task.spawn(setupChar, targetPlayer.Character)
			end

			-- Tangkap karakter jika dia mati dan respawn
			local charConn = targetPlayer.CharacterAdded:Connect(function(char)
				-- Hapus UI & Highlight lama
				local oldBg = espUI:FindFirstChild(targetPlayer.Name .. "_Text")
				local oldHl = espUI:FindFirstChild(targetPlayer.Name .. "_Highlight")
				if oldBg then
					oldBg:Destroy()
				end
				if oldHl then
					oldHl:Destroy()
				end

				setupChar(char)
			end)
			table.insert(connections, charConn)
		end

		-- Eksekusi berdasarkan target
		if target == "all" then
			for _, p in pairs(Players:GetPlayers()) do
				createESP(p)
			end
			local pAddedConn = Players.PlayerAdded:Connect(createESP)
			table.insert(connections, pAddedConn)
		else
			createESP(target)
		end

		-- Hapus ESP jika player keluar dari game (bersih-bersih)
		local pRemovedConn = Players.PlayerRemoving:Connect(function(p)
			local bg = espUI:FindFirstChild(p.Name .. "_Text")
			local hl = espUI:FindFirstChild(p.Name .. "_Highlight")
			if bg then
				bg:Destroy()
			end
			if hl then
				hl:Destroy()
			end
		end)
		table.insert(connections, pRemovedConn)

		-- Anti Memory-Leak
		espUI.Destroying:Connect(function()
			for _, conn in ipairs(connections) do
				if conn.Connected then
					conn:Disconnect()
				end
			end
			table.clear(connections)
		end)
	end)
	-- 33. DiamondSpawn
	self:Register("diamondspawn", {"ds", "spawndiamond"}, function(sender, args)
		if TriggerDiamond then
			print("💎 Admin " .. sender.Name .. " menembakkan BindableEvent Diamond!")
			TriggerDiamond:Fire(sender.Name)
		else
			warn("❌ ERROR: BindableEvent 'Diamond' tidak ditemukan di ServerStorage.BindEvent!")
		end
	end)
end

function Admin:ProcessChat(player, message)
	if not SETTINGS.Admins[player.UserId] then
		return
	end

	local prefixMatch = nil
	for _, prefix in ipairs(SETTINGS.Prefixes) do
		if message:sub(1, #prefix) == prefix then
			prefixMatch = prefix
			break
		end
	end

	if not prefixMatch then
		return
	end

	local cleanMsg = message:sub(#prefixMatch + 1)
	local args = cleanMsg:split(" ")
	local commandName = table.remove(args, 1):lower()

	local cmd = Admin.Commands[commandName]
	if cmd then
		task.spawn(cmd.Func, player, args)
	end
end

return Admin