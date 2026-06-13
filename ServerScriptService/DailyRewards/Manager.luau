local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")

local DailyLogin = require(script:WaitForChild("DailyLogin"))
local DailyPlaytime = require(script:WaitForChild("DailyPlaytime"))
local DailyQuest = require(script:WaitForChild("DailyQuest"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local DailyEvent = Remotes:WaitForChild("Daily")

local Events = ServerStorage:WaitForChild("BindEvent")
local PlayerSystems = {}
local PlayerDebounce = {}

local function GetPlayerSystem(player)
	if PlayerSystems[player] then
		return PlayerSystems[player]
	end

	if type(_G.GetPlayerData) == "function" then
		local data = _G.GetPlayerData(player)
		if data then
			PlayerSystems[player] = {
				Login = DailyLogin.new(player, data),
				Playtime = DailyPlaytime.new(player, data),
				Quest = DailyQuest.new(player, data)
			}
			return PlayerSystems[player]
		end
	end
	return nil
end

Players.PlayerRemoving:Connect(function(player)
	if PlayerSystems[player] then
		PlayerSystems[player].Playtime:SaveSession()
		PlayerSystems[player] = nil
	end
	PlayerDebounce[player] = nil
end)

-- EXPOSE GLOBAL FUNGSI TRACK QUEST
_G.TrackQuest = function(player, actionType, arg, customAmount)
	local sys = GetPlayerSystem(player)
	if sys then
		sys.Quest:Track(actionType, arg, customAmount)
	end
end

DailyEvent.OnServerEvent:Connect(function(player, action, arg1)
	if string.find(action, "Claim") then
		if PlayerDebounce[player] and os.clock() - PlayerDebounce[player] < 0.3 then
			return
		end
		PlayerDebounce[player] = os.clock()
	end

	local sys = GetPlayerSystem(player)
	local retries = 0
	while not sys and retries < 10 do
		task.wait(0.5)
		sys = GetPlayerSystem(player)
		retries += 1
	end

	if not sys then
		warn("⚠️ [DAILY REWARDS] Sistem gagal memuat. Data pemain belum siap:", player.Name)
		return 
	end

	-- ROUTING OOP
	if action == "RequestData" then
		DailyEvent:FireClient(player, "Sync", sys.Login:GetState())
	elseif action == "Claim" then
		DailyEvent:FireClient(player, "Sync", sys.Login:Claim())

	elseif action == "RequestPlaytimeData" then
		DailyEvent:FireClient(player, "SyncPlaytime", sys.Playtime:GetState())
	elseif action == "ClaimPlaytime" then
		DailyEvent:FireClient(player, "SyncPlaytime", sys.Playtime:Claim(tonumber(arg1)))
	elseif action == "ClaimAllPlaytime" then
		DailyEvent:FireClient(player, "SyncPlaytime", sys.Playtime:ClaimAll())

	elseif action == "RequestQuestData" then
		DailyEvent:FireClient(player, "SyncQuestData", sys.Quest:GetState())
	end
end)

-- INTEGRASI DEV PRODUCTS BINDEVENT
Events:WaitForChild("SkipDaily").Event:Connect(function(player)
	local sys = GetPlayerSystem(player)
	if sys then
		DailyEvent:FireClient(player, "Sync", sys.Login:Skip())
	end
end)

Events:WaitForChild("RefreshQuest").Event:Connect(function(player)
	local sys = GetPlayerSystem(player)
	if sys then
		DailyEvent:FireClient(player, "SyncQuestData", sys.Quest:Refresh())
	end
end)

Events:WaitForChild("InstantPlayTime").Event:Connect(function(player)
	local sys = GetPlayerSystem(player)
	if sys then
		sys.Playtime.IsInstant = true
		DailyEvent:FireClient(player, "InstantPlaytimeUnlocked")
	end
end)