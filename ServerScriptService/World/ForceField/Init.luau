local Players = game:GetService("Players")
local ForceFieldScript = require(script:WaitForChild("FFClass"))

local CONFIG = {
	FirstJoin = {
		Duration = 60, --Detik
		MaxDistance = 500-- Studs
	},
	Respawn = {
		Duration = 25,
		MaxDistance = 100
	}
}

local PlayerStates = {}

local function HandleCharacterSpawn(player, character)
	if not character then
		return
	end
	if not player:HasAppearanceLoaded() then
		player.CharacterAppearanceLoaded:Wait()
	end
	if not character.Parent then
		character:GetPropertyChangedSignal("Parent"):Wait()
	end

	local selectedConfig
	local state = PlayerStates[player.UserId]

	if state.IsFirstSpawn then
		selectedConfig = CONFIG.FirstJoin
		state.IsFirstSpawn = false
	else
		selectedConfig = CONFIG.Respawn
	end

	local newForceField = ForceFieldScript.new(player, character, selectedConfig)
	newForceField:Activate()
end

local function OnPlayerAdded(player)
	PlayerStates[player.UserId] = {
		IsFirstSpawn = true
	}

	player.CharacterAdded:Connect(function(character)
		HandleCharacterSpawn(player, character)
	end)
end

local function OnPlayerRemoving(player)
	PlayerStates[player.UserId] = nil
end

Players.PlayerAdded:Connect(OnPlayerAdded)
Players.PlayerRemoving:Connect(OnPlayerRemoving)

for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(OnPlayerAdded, player)
	if player.Character then
		task.spawn(HandleCharacterSpawn, player, player.Character)
	end
end