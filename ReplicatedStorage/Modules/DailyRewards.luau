local DailyRewards = {}

DailyRewards.Login = {
	Day1 = 10,
	Day2 = 20,
	Day3 = 30,
	Day4 = 40,
	Day5 = 50,
	Day6 = 60,
	Day7 = 70,
}

DailyRewards.Playtime ={}
for i = 1, 24 do
	DailyRewards.Playtime[i] = {
		Seconds = i * 300,
		Reward = 5 + (math.floor(i/12) * 5),
	}
end

DailyRewards.Quest ={
	Quest1 ={
		type = "Kill",
		amount = 20,
		arg = "Shotgun",
		desc = "Kill 20 Enemy with Shotgun",
		reward = 20,
	},
	Quest2 ={
		type = "Kill",
		amount = 20,
		arg = "SMG",
		desc = "Kill 20 Enemy with SMG",
		reward = 20,
	},
	Quest3 ={
		type = "Kill",
		amount = 20,
		arg = "Rifle",
		desc = "Kill 20 Enemy with Rifle",
		reward = 20,
	},
	Quest4 ={
		type = "Kill",
		amount = 20,
		arg = "Pistol",
		desc = "Kill 20 Enemy with Pistol",
		reward = 20,
	},
	Quest5 ={
		type = "Kill",
		amount = 20,
		arg = "Sniper",
		desc = "Kill 20 Enemy with Sniper",
		reward = 20,
	},
	Quest6 ={
		type = "Kill",
		amount = 5,
		arg = "Grenade",
		desc = "Kill 5 Enemy with Grenade",
		reward = 20,
	},
	Quest7 ={
		type = "Killstreak",
		amount = 5,
		desc = "Get 5 Killstreak",
		reward = 20,
	},
	Quest8 ={
		type = "CaptureFlag",
		amount = 6,
		desc = "Capture Flag 6 times",
		reward = 20,
	},
	Quest9 ={
		type = "HoldFlag",
		amount = 300,
		desc = "Hold Flag for 300 seconds",
		reward = 20,
	},
	Quest10 ={
		type = "Heal",
		amount = 250,
		arg = "Medkit",
		desc = "Heal 250 health using medkit",
		reward = 20,
	},
	Quest11 ={
		type = "BuyStuff",
		amount = 10,
		desc = "Buy 10 Items",
		reward = 20,
	},
	Quest12 ={
		type = "Airdrop",
		amount = 1,
		desc = "Loot an Airdrop",
		reward = 20,
	}
}
return DailyRewards