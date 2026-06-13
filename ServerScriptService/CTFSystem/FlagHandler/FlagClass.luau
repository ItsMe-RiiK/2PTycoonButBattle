local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Flag = {}
Flag.__index = Flag

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local FlagEvent = Remotes:WaitForChild("Flag") 

function Flag.new(model)
	local self = setmetatable({}, Flag)

	self.Model = model
	self.Root = model.PrimaryPart or model:FindFirstChild("Part") 
	self.Zone = model:WaitForChild("Zone")
	self.Cloth = model:WaitForChild("Flag")
	self.Area = model:WaitForChild("Area")

	local billboard = self.Area:FindFirstChildOfClass("BillboardGui")
	self.ImageLabel = billboard and billboard:FindFirstChildOfClass("ImageLabel")

	self.BASE_CFRAME = self.Root.CFrame
	self.JARAK_TURUN = 13

	self.BASE_SPEED = 0.060 -- Speed Default (Sendiri atau sedang menang jumlah 2v1)
	self.COOP_SPEED = 0.085 -- Speed Co-op (Berdua tanpa gangguan musuh)

	self.RADIUS = math.max(self.Area.Size.Y, self.Area.Size.Z) / 2

	self.OwnerTeam = nil
	self.ContestingTeam = nil
	self.Progress = 1 
	self.PlayersInZone = {}
	self.Timer = 0 

	self.FullyCaptured = true 

	return self
end

function Flag:ScanPlayers()
	self.PlayersInZone = {}

	local areaPos = self.Area.Position
	local radius = math.max(self.Area.Size.Y, self.Area.Size.Z) / 2
	local halfHeight = self.Area.Size.X / 2
	local areaBottomY = areaPos.Y - halfHeight
	local areaTopY = areaPos.Y + halfHeight

	for _, player in ipairs(game.Players:GetPlayers()) do
		local character = player.Character
		if character then
			local humanoid = character:FindFirstChild("Humanoid")
			local rootPart = character:FindFirstChild("HumanoidRootPart")

			if humanoid and rootPart and humanoid.Health > 0 then
				local charPos = rootPart.Position
				local horizontalDistance = (Vector3.new(charPos.X, 0, charPos.Z) - Vector3.new(areaPos.X, 0, areaPos.Z)).Magnitude

				-- Jika pemain berada di dalam radius zona bendera
				if horizontalDistance <= radius and charPos.Y >= areaBottomY and charPos.Y <= areaTopY then
					self.PlayersInZone[player] = true

					-- ====================================================
					-- [FITUR BARU] CEK JIKA PEMAIN MASIH NETRAL (BELUM CLAIM TYCOON)
					-- ====================================================
					if player.Neutral or not player.Team then
						local lastWarning = player:GetAttribute("LastFlagWarning") or 0

						-- Gunakan jeda (cooldown) 5 detik agar tidak spam RemoteEvent
						if os.clock() - lastWarning > 5 then
							player:SetAttribute("LastFlagWarning", os.clock())

							-- Kirim sinyal khusus ke pemain tersebut
							FlagEvent:FireClient(player, "ClaimFirst")
						end
					end
					-- ====================================================
				end
			end
		end
	end
end

-- [LOGIKA BARU] Menghitung Dominasi Pemain di Zona
function Flag:GetDominantTeam()
	local teamPlayerCount = {}
	local totalTeamsInZone = 0

	-- Hitung jumlah pemain per tim di dalam zona
	for player in pairs(self.PlayersInZone) do
		if player.Team then
			if not teamPlayerCount[player.Team] then
				totalTeamsInZone = totalTeamsInZone + 1
				teamPlayerCount[player.Team] = 0
			end
			teamPlayerCount[player.Team] = teamPlayerCount[player.Team] + 1
		end
	end

	local maxPlayers = 0
	local dominantTeam = nil
	local isTie = false

	-- Cari tahu tim mana yang paling banyak pemainnya
	for team, count in pairs(teamPlayerCount) do
		if count > maxPlayers then
			maxPlayers = count
			dominantTeam = team
			isTie = false
		elseif count == maxPlayers then
			isTie = true -- Jika ada 1v1 atau 2v2
		end
	end

	return dominantTeam, isTie, maxPlayers, totalTeamsInZone
end

function Flag:ApplyTeamColor(team)
	if not team then
		return
	end
	
	self.Cloth.Color = team.TeamColor.Color
	self.Zone.Color = team.TeamColor.Color
	self.Zone.UsePartColor = true 
	if self.ImageLabel then
		self.ImageLabel.ImageColor3 = team.TeamColor.Color
	end
end

function Flag:Update(dt)
	self:ScanPlayers()

	-- Panggil hasil pemindaian zona
	local dominantTeam, isTie, maxPlayers, totalTeamsInZone = self:GetDominantTeam()

	self.Timer = self.Timer + dt

	-- Jika kosong ATAU jumlah pemain musuh seimbang (1v1, 2v2) -> Progress Macet Total!
	if totalTeamsInZone == 0 or isTie then
		-- Tidak ada perubahan progress
	else
		-- Ada tim yang mendominasi jumlah (Bisa 1v0, 2v0, atau 2v1)
		self.Model:SetAttribute("Progress", self.Progress)
		self.Model:SetAttribute("OwnerTeam", self.OwnerTeam and self.OwnerTeam.Name or "")

		self.ContestingTeam = dominantTeam
		local direction = (self.OwnerTeam == dominantTeam) and 1 or -1

		-- [PENENTUAN KECEPATAN SESUAI SKENARIO]
		local currentSpeed = self.BASE_SPEED

		if totalTeamsInZone == 1 and maxPlayers > 1 then
			-- Hanya 1 tim di zona DAN mereka berdua (2v0) -> Dapat Co-op Buff!
			currentSpeed = self.COOP_SPEED
		elseif totalTeamsInZone > 1 then
			-- Ada tim musuh di zona TAPI kita menang jumlah (2v1) -> Speed turun ke Normal!
			currentSpeed = self.BASE_SPEED
		end

		local newProgress = self.Progress + direction * currentSpeed * dt
		self.Progress = math.clamp(newProgress, 0, 1)

		-- Bendera Berpindah Tangan!
		if self.Progress <= 0 and self.OwnerTeam ~= dominantTeam then
			self.OwnerTeam = dominantTeam
			self.FullyCaptured = false
			self:ApplyTeamColor(dominantTeam)
			FlagEvent:FireAllClients("Lost", self.Model.Name)

			if _G.TrackQuest and dominantTeam then
				for player in pairs(self.PlayersInZone) do
					if player.Team == dominantTeam then
						_G.TrackQuest(player, "CaptureFlag")
					end
				end
			end
		end

		-- Bendera Terekam Sempurna
		if self.Progress >= 1 and self.OwnerTeam == dominantTeam and not self.FullyCaptured then
			self.FullyCaptured = true 
			if dominantTeam then
				FlagEvent:FireAllClients("Captured", self.Model.Name, dominantTeam.Name, dominantTeam.TeamColor)
			end
		end

		if self.Progress < 1 then
			self.FullyCaptured = false
		end

		-- Animasi Bendera Naik/Turun
		local offsetY = -self.JARAK_TURUN * (1 - self.Progress)
		self.Root.CFrame = self.BASE_CFRAME * CFrame.new(0, offsetY, 0)
	end

	-- Sistem Poin Pertahanan (HoldFlag)
	if self.Timer >= 1 then
		self.Timer = 0
		if self.OwnerTeam and self.OwnerTeam.Parent == game:GetService("Teams") then
			if _G.TrackQuest then
				local teamMembers = self.OwnerTeam:GetPlayers()
				local now = tick()

				for _, player in ipairs(teamMembers) do
					local lastHold = player:GetAttribute("LastHoldFlagTime") or 0
					if now - lastHold >= 0.8 then
						player:SetAttribute("LastHoldFlagTime", now)
						_G.TrackQuest(player, "HoldFlag")
					end
				end
			end
		end
	end
end

return Flag