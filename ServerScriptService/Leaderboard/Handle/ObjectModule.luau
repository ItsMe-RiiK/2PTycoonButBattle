local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Functions = require(ReplicatedStorage.Modules.Functions)

local LeaderboardClass = {}
LeaderboardClass.__index = LeaderboardClass

local MAX_ITEMS = 100
local UsernameCache = {}

function LeaderboardClass.new(model, statName, storeKey, isLogScale)
	local self = setmetatable({}, LeaderboardClass)

	self.Model = model
	self.StatName = statName
	self.StoreKey = storeKey 
	self.IsLogScale = isLogScale

	self.ODS = DataStoreService:GetOrderedDataStore(self.StoreKey)

	self.SurfaceGui = self.Model:FindFirstChildWhichIsA("SurfaceGui", true)
	if not self.SurfaceGui then
		warn("GUI Missing: "..model.Name)
		return
	end

	self.ScrollFrame = self.SurfaceGui:FindFirstChild("ScrollingFrame", true)
	self.Template = self.ScrollFrame:FindFirstChild("Template") or self.ScrollFrame:FindFirstChild("Frame")

	if self.Template then
		self.Template.Size = UDim2.new(1, 0, 0, 50)
		self.TemplateClone = self.Template:Clone()
		self.Template.Parent = nil 
	end

	for _, child in pairs(self.ScrollFrame:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end

	return self
end

function LeaderboardClass:Update()
	local success, pages = pcall(function()
		return self.ODS:GetSortedAsync(false, MAX_ITEMS)
	end)

	if not success or not pages then
		return
	end

	local dataPage = pages:GetCurrentPage()
	local updatedRanks = {}

	for rank, dataItem in ipairs(dataPage) do
		local userId = dataItem.key
		local val = dataItem.value

		if self.IsLogScale and val > 0 then
			val = 10 ^ (val / 1000000)
		end

		updatedRanks[rank] = true

		local frameName = tostring(rank)
		local frame = self.ScrollFrame:FindFirstChild(frameName)

		if not frame then
			frame = self.TemplateClone:Clone()
			frame.Name = frameName
			frame.LayoutOrder = rank
			frame.Parent = self.ScrollFrame
		end

		frame.Visible = true

		local rankLabel = frame:FindFirstChild("Rank")
		local userLabel = frame:FindFirstChild("Username")
		local valLabel  = frame:FindFirstChild("Value")

		if rankLabel then
			rankLabel.Text = rank
		end

		if valLabel then
			valLabel.Text = Functions.Format(val)
		end

		if userLabel then
			if UsernameCache[userId] then
				userLabel.Text = UsernameCache[userId]
			else
				task.spawn(function()
					task.wait(math.random() * 2)
					local s, name = pcall(function()
						return Players:GetNameFromUserIdAsync(tonumber(userId))
					end)
					if s and name and frame.Parent then
						UsernameCache[userId] = name
						userLabel.Text = name 
					end
				end)
			end
		end
	end

	for _, child in pairs(self.ScrollFrame:GetChildren()) do
		if child:IsA("Frame") and child.Name ~= "Template" then
			local frameRank = tonumber(child.Name)
			if not frameRank or not updatedRanks[frameRank] then
				child:Destroy()
			end
		end
	end
end

function LeaderboardClass:SaveValue(player, value)
	if not value then
		return
	end

	local saveVal = math.floor(tonumber(value) or 0)
	if saveVal < 0 then
		saveVal = 0
	end

	local s, err = pcall(function()
		self.ODS:SetAsync(player.UserId, saveVal)
	end)

	if s then
	else
	end
end

return LeaderboardClass