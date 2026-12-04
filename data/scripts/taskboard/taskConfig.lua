local taskTokenItemId = 64465

local dailyFinishedTasksLimit = 3

local taskDifficulties = {
	easy = { rewardLevels = 2, minimumLevel = 0, rewardMultiplier = 1, tokenChance = 50, tokenCount = 1 },
	medium = { rewardLevels = 5, minimumLevel = 200, rewardMultiplier = 1, tokenChance = 85, tokenCount = 1 },
	hard = { rewardLevels = 8, minimumLevel = 500, rewardMultiplier = 6, tokenChance = 100, tokenCount = 2 }
}

local primalBagBonusReward = { itemIds = { 39546 }, chance = 1 }
local soulWarBagBonusReward = { itemIds = { 34109 }, chance = 1 }

local configMonsterTasks = {
	{
		id = 15,
		displayName = "Minotaur",
		monsterNames = { "Minotaur", "Minotaur Guard", "Minotaur Archer", "Minotaur Mage" },
		difficulties = { "easy" },
		baseKillsRequired = 300,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 3 }
			}
		}
	},
	{
		id = 14,
		displayName = "Kongra",
		monsterNames = { "Kongra", "Sibang", "Merlkin" },
		difficulties = { "easy" },
		baseKillsRequired = 300,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 5 }
			}
		}
	},
	{
		id = 46,
		displayName = "Orc Warrior",
		monsterNames = { "Orc Warrior", "Orc Berserker", "Orc Leader", "Orc Shaman", "Orc Spearman", "Orc Warlord", "Orc" },
		difficulties = { "easy" },
		baseKillsRequired = 300,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 3 }
			}
		}
	},
	{
		id = 18,
		displayName = "Rotworm",
		monsterNames = { "Rotworm", "Carrion Worm" },
		difficulties = { "easy" },
		baseKillsRequired = 300,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 2 }
			}
		}
	},
	{
		id = 10,
		displayName = "Ghoul",
		monsterNames = { "Ghoul" },
		difficulties = { "easy" },
		baseKillsRequired = 200,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 3 }
			}
		}
	},
	{
		id = 17,
		displayName = "Nomad",
		monsterNames = { "Nomad" },
		difficulties = { "easy" },
		baseKillsRequired = 200,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 5 }
			}
		}
	},
	{
		id = 3,
		displayName = "Cyclops",
		monsterNames = { "Cyclops", "Cyclops Drone", "Cyclops Smith" },
		difficulties = { "easy" },
		baseKillsRequired = 300,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 3 }
			}
		}
	},
	{
		id = 7,
		displayName = "Elf",
		monsterNames = { "Elf", "Elf Arcanist", "Elf Scout" },
		difficulties = { "easy" },
		baseKillsRequired = 300,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 3 }
			}
		}
	},
	{
		id = 6,
		displayName = "Dragon",
		monsterNames = { "Dragon", "Dragon Hatchling" },
		difficulties = { "easy" },
		baseKillsRequired = 200,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 10 },
				{ itemId = 3322, count = 3 },
				{ itemId = 3416, count = 3 }
			}
		}
	},
	{
		id = 4,
		displayName = "Deepling Warrior",
		monsterNames = { "Deepling Warrior", "Deepling Scout", "Deepling Spellsinger" },
		difficulties = { "easy" },
		baseKillsRequired = 300,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 5 }
			}
		}
	},
	{
		id = 47,
		displayName = "Dragon Lord",
		monsterNames = { "Dragon Lord", "Dragon Lord Hatchling" },
		difficulties = { "easy" },
		baseKillsRequired = 150,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 10 }
			}
		}
	},
	{
		id = 2,
		displayName = "Barbarian Headsplitter",
		monsterNames = { "Barbarian Headsplitter", "Barbarian Skullhunter" },
		difficulties = { "easy" },
		baseKillsRequired = 300,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 5 }
			}
		}
	},
	{
		id = 9,
		displayName = "Frost Dragon",
		monsterNames = { "Frost Dragon", "Frost Dragon Hatchling" },
		difficulties = { "easy" },
		baseKillsRequired = 200,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 10 }
			}
		}
	},
	{
		id = 12,
		displayName = "Hero",
		monsterNames = { "Hero", "Vicious Squire", "Renegade Knight", "Blood Priest", "Vile Grandmaster" },
		difficulties = { "easy" },
		baseKillsRequired = 250,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 15 },
				{ itemId = 3385, count = 1 },
				{ itemId = 3381, count = 1 },
				{ itemId = 3382, count = 1 }
			}
		}
	},
	{
		id = 23,
		displayName = "Wyrm",
		monsterNames = { "Wyrm", "Elder Wyrm" },
		difficulties = { "easy" },
		baseKillsRequired = 250,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 10 }
			}
		}
	},
	{
		id = 13,
		displayName = "Hydra",
		monsterNames = { "Hydra" },
		difficulties = { "easy" },
		baseKillsRequired = 150,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 15 },
				{ itemId = 3079, count = 1 }
			}
		}
	},
	{
		id = 21,
		displayName = "Stonerefiner",
		monsterNames = { "Stonerefiner" },
		difficulties = { "easy" },
		baseKillsRequired = 200,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 15 }
			}
		}
	},
	{
		id = 11,
		displayName = "Glooth Bandit",
		monsterNames = { "Glooth Bandit", "Glooth Brigand" },
		difficulties = { "easy" },
		baseKillsRequired = 300,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 12 }
			}
		}
	},
	{
		id = 19,
		displayName = "Skeleton Warrior",
		monsterNames = { "Skeleton Warrior" },
		difficulties = { "easy" },
		baseKillsRequired = 300,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 15 }
			}
		}
	},
	{
		id = 16,
		displayName = "Nightmare",
		monsterNames = { "Nightmare", "Nightmare Scion" },
		difficulties = { "easy" },
		baseKillsRequired = 200,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 20 }
			}
		}
	},
	{
		id = 8,
		displayName = "Frazzlemaw",
		monsterNames = { "Frazzlemaw", "Silencer" },
		difficulties = { "easy" },
		baseKillsRequired = 200,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 10 }
			}
		}
	},
	{
		id = 5,
		displayName = "Demon",
		monsterNames = { "Demon" },
		difficulties = { "easy" },
		baseKillsRequired = 100,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 50 },
				{ itemId = 3388, count = 1 }
			}
		}
	},
	{
		id = 22,
		displayName = "Werehyaena",
		monsterNames = { "Werehyaena", "Werehyaena Shaman" },
		difficulties = { "easy" },
		baseKillsRequired = 250,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 30 }
			}
		}
	},
	{
		id = 20,
		displayName = "Spiky Carnivor",
		monsterNames = { "Spiky Carnivor", "Lumbering Carnivor" },
		difficulties = { "easy" },
		baseKillsRequired = 200,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 20 }
			}
		}
	},
	{
		id = 48,
		displayName = "Menacing Carnivor",
		monsterNames = { "Menacing Carnivor" },
		difficulties = { "easy" },
		baseKillsRequired = 200,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 20 }
			}
		}
	},
	{
		id = 49,
		displayName = "Nightstalker",
		monsterNames = { "Nightstalker" },
		difficulties = { "easy" },
		baseKillsRequired = 200,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 15 }
			}
		}
	},
	{
		id = 33,
		displayName = "Girtablilu Warrior",
		monsterNames = { "Girtablilu Warrior", "Venerable Girtablilu" },
		difficulties = { "medium" },
		baseKillsRequired = 500,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 30 }
			}
		}
	},
	{
		id = 30,
		displayName = "Burning Book",
		monsterNames = { "Burning Book" },
		difficulties = { "medium" },
		baseKillsRequired = 400,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 40 }
			}
		}
	},
	{
		id = 32,
		displayName = "Crazed Winter Rearguard",
		monsterNames = { "Crazed Winter Rearguard", "Crazed Winter Vanguard" },
		difficulties = { "medium" },
		baseKillsRequired = 500,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 50 }
			}
		}
	},
	{
		id = 50,
		displayName = "Energetic Book",
		monsterNames = { "Energetic Book" },
		difficulties = { "medium" },
		baseKillsRequired = 400,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 40 }
			}
		}
	},
	{
		id = 31,
		displayName = "Crazed Summer Vanguard",
		monsterNames = { "Crazed Summer Vanguard", "Crazed Summer Rearguard" },
		difficulties = { "medium" },
		baseKillsRequired = 500,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 50 }
			}
		}
	},
	{
		id = 51,
		displayName = "Icecold Book",
		monsterNames = { "Icecold Book" },
		difficulties = { "medium" },
		baseKillsRequired = 400,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 40 }
			}
		}
	},
	{
		id = 52,
		displayName = "Guzzlemaw",
		monsterNames = { "Guzzlemaw" },
		difficulties = { "medium" },
		baseKillsRequired = 500,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 40 }
			}
		}
	},
	{
		id = 53,
		displayName = "Cursed Book",
		monsterNames = { "Cursed Book" },
		difficulties = { "medium" },
		baseKillsRequired = 400,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 40 }
			}
		}
	},
	{
		id = 24,
		displayName = "Dawnfire Asura",
		monsterNames = { "Dawnfire Asura", "Midnight Asura" },
		difficulties = { "medium" },
		baseKillsRequired = 600,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 50 }
			}
		}
	},
	{
		id = 54,
		displayName = "Priestess of the Wild Sun",
		monsterNames = { "Priestess of the Wild Sun" },
		difficulties = { "medium" },
		baseKillsRequired = 500,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 50 }
			}
		}
	},
	{
		id = 25,
		displayName = "Falcon Knight",
		monsterNames = { "Falcon Knight", "Falcon Paladin" },
		difficulties = { "medium" },
		baseKillsRequired = 600,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 50 }
			}
		}
	},
	{
		id = 55,
		displayName = "Lizard High Guard",
		monsterNames = { "Lizard High Guard", "Lizard Legionnaire", "Lizard Dragon Priest" },
		difficulties = { "medium" },
		baseKillsRequired = 600,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 30 }
			}
		}
	},
	{
		id = 26,
		displayName = "Cobra Scout",
		monsterNames = { "Cobra Scout", "Cobra Assassin", "Cobra Vizier" },
		difficulties = { "medium" },
		baseKillsRequired = 600,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 50 }
			}
		}
	},
	{
		id = 29,
		displayName = "Gorger Inferniarch",
		monsterNames = { "Gorger Inferniarch", "Broodrider Inferniarch", "Sineater Inferniarch" },
		difficulties = { "medium" },
		baseKillsRequired = 500,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 60 }
			}
		}
	},
	{
		id = 56,
		displayName = "Ancient Lion Knight",
		monsterNames = { "Ancient Lion Knight" },
		difficulties = { "medium" },
		baseKillsRequired = 400,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 40 }
			}
		}
	},
	{
		id = 28,
		displayName = "Werelion",
		monsterNames = { "Werelion", "White Lion", "Werelioness" },
		difficulties = { "medium" },
		baseKillsRequired = 600,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 60 }
			}
		}
	},
	{
		id = 57,
		displayName = "True Dawnfire Asura",
		monsterNames = { "True Dawnfire Asura", "True Midnight Asura", "True Frost Flower Asura" },
		difficulties = { "medium" },
		baseKillsRequired = 600,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 60 }
			}
		}
	},
	{
		id = 58,
		displayName = "Naga Warrior",
		monsterNames = { "Naga Warrior", "Naga Archer" },
		difficulties = { "medium" },
		baseKillsRequired = 600,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 50 }
			}
		}
	},
	{
		id = 59,
		displayName = "Juggernaut",
		monsterNames = { "Juggernaut" },
		difficulties = { "medium" },
		baseKillsRequired = 300,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 50 }
			}
		}
	},
	{
		id = 60,
		displayName = "Vexclaw",
		monsterNames = { "Vexclaw", "Hellflayer", "Grimeleech" },
		difficulties = { "medium" },
		baseKillsRequired = 500,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 50 }
			}
		}
	},
	{
		id = 61,
		displayName = "Dark Torturer",
		monsterNames = { "Dark Torturer" },
		difficulties = { "medium" },
		baseKillsRequired = 400,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 50 }
			}
		}
	},
	{
		id = 62,
		displayName = "Weretiger",
		monsterNames = { "Weretiger", "White Weretiger" },
		difficulties = { "medium" },
		baseKillsRequired = 500,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 50 }
			}
		}
	},
	{
		id = 63,
		displayName = "Diremaw",
		monsterNames = { "Diremaw" },
		difficulties = { "medium" },
		baseKillsRequired = 500,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 40 }
			}
		}
	},
	{
		id = 64,
		displayName = "Sphinx",
		monsterNames = { "Sphinx" },
		difficulties = { "medium" },
		baseKillsRequired = 400,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 40 }
			}
		}
	},
	{
		id = 65,
		displayName = "Crypt Construct",
		monsterNames = { "Crypt Construct" },
		difficulties = { "medium" },
		baseKillsRequired = 400,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 40 }
			}
		}
	},
	{
		id = 66,
		displayName = "Crypt Fiend",
		monsterNames = { "Crypt Fiend" },
		difficulties = { "medium" },
		baseKillsRequired = 400,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 40 }
			}
		}
	},
	{
		id = 67,
		displayName = "Juvenile Bashmu",
		monsterNames = { "Juvenile Bashmu", "Bashmu" },
		difficulties = { "medium" },
		baseKillsRequired = 600,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 40 }
			}
		}
	},
	{
		id = 68,
		displayName = "Young Goanna",
		monsterNames = { "Young Goanna", "Adult Goanna" },
		difficulties = { "medium" },
		baseKillsRequired = 600,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 40 }
			}
		}
	},
	{
		id = 69,
		displayName = "Candy Floss Elemental",
		monsterNames = { "Candy Floss Elemental" },
		difficulties = { "medium" },
		baseKillsRequired = 500,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 40 }
			}
		}
	},
	{
		id = 70,
		displayName = "Hulking Carnisylvan",
		monsterNames = { "Hulking Carnisylvan", "Dark Carnisylvan", "Poisonous Carnisylvan" },
		difficulties = { "medium" },
		baseKillsRequired = 600,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 50 }
			}
		}
	},
	{
		id = 71,
		displayName = "Mega Dragon",
		monsterNames = { "Mega Dragon" },
		difficulties = { "medium" },
		baseKillsRequired = 300,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 60 }
			}
		}
	},
	{
		id = 72,
		displayName = "Iks Chuka",
		monsterNames = { "Iks Chuka", "Iks Yapunac", "Iks Ahpututu" },
		difficulties = { "medium" },
		baseKillsRequired = 600,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 40 }
			}
		}
	},
	{
		id = 43,
		displayName = "Hideous Fungus",
		monsterNames = { "Hideous Fungus", "Stone Devourer", "Humongous Fungus", "Armadile" },
		difficulties = { "hard" },
		baseKillsRequired = 2000,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 30 }
			}
		}
	},
	{
		id = 40,
		displayName = "Many Faces",
		monsterNames = { "Many Faces", "Mirror Image" },
		difficulties = { "hard" },
		baseKillsRequired = 3000,
		bonusReward = soulWarBagBonusReward,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 50 }
			}
		}
	},
	{
		id = 44,
		displayName = "Magma Crawler",
		monsterNames = { "Magma Crawler", "Lost Berserker", "Weeper", "Lava Golem" },
		difficulties = { "hard" },
		baseKillsRequired = 2000,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 30 }
			}
		}
	},
	{
		id = 41,
		displayName = "Cloak of Terror",
		monsterNames = { "Cloak of Terror", "Vibrant Phantom", "Courage Leech" },
		difficulties = { "hard" },
		baseKillsRequired = 3000,
		bonusReward = soulWarBagBonusReward,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 50 }
			}
		}
	},
	{
		id = 45,
		displayName = "Orewalker",
		monsterNames = { "Orewalker", "Ironblight", "Cliff Strider", "Lost Berserker" },
		difficulties = { "hard" },
		baseKillsRequired = 2000,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 30 }
			}
		}
	},
	{
		id = 73,
		displayName = "Blemished Spawn",
		monsterNames = { "Blemished Spawn", "Afflicted Strider", "Eyeless Devourer" },
		difficulties = { "hard" },
		baseKillsRequired = 2000,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 50 }
			}
		}
	},
	{
		id = 74,
		displayName = "Rotten Golem",
		monsterNames = { "Rotten Golem", "Branchy Crawler", "Mould Phantom" },
		difficulties = { "hard" },
		baseKillsRequired = 3000,
		bonusReward = soulWarBagBonusReward,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 50 }
			}
		}
	},
	{
		id = 79,
		displayName = "Brachiodemon",
		monsterNames = { "Brachiodemon", "Infernal Demon", "Infernal Phantom" },
		difficulties = { "hard" },
		baseKillsRequired = 3000,
		bonusReward = soulWarBagBonusReward,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 50 }
			}
		}
	},
	{
		id = 36,
		displayName = "Sulphider",
		monsterNames = { "Sulphider", "Undertaker", "Sulphur Spouter", "Nighthunter" },
		difficulties = { "hard" },
		baseKillsRequired = 3000,
		bonusReward = primalBagBonusReward,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 50 }
			}
		}
	},
	{
		id = 39,
		displayName = "Bony Sea Devil",
		monsterNames = { "Bony Sea Devil", "Turbulent Elemental", "Capricious Phantom", "Hazardous Phantom" },
		difficulties = { "hard" },
		baseKillsRequired = 3000,
		bonusReward = soulWarBagBonusReward,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 50 }
			}
		}
	},
	{
		id = 35,
		displayName = "Noxious Ripptor",
		monsterNames = { "Noxious Ripptor", "Mercurial Menace", "Mantosaurus", "Shrieking Cry-Stal" },
		difficulties = { "hard" },
		baseKillsRequired = 3000,
		bonusReward = primalBagBonusReward,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 50 }
			}
		}
	},
	{
		id = 38,
		displayName = "Rotten Man-Maggot",
		monsterNames = { "Rotten Man-Maggot", "Oozing Carcass", "Sopping Carcass", "Meandering Mushroom" },
		difficulties = { "hard" },
		baseKillsRequired = 3000,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 50 }
			}
		}
	},
	{
		id = 34,
		displayName = "Emerald Tortoise",
		monsterNames = { "Emerald Tortoise", "Gore Horn", "Hulking Prehemoth", "Gorerilla", "Sabretooth" },
		difficulties = { "hard" },
		baseKillsRequired = 3000,
		bonusReward = primalBagBonusReward,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 50 }
			}
		}
	},
	{
		id = 37,
		displayName = "Darklight Source",
		monsterNames = { "Darklight Source", "Darklight Striker", "Darklight Matter", "Walking Pillar" },
		difficulties = { "hard" },
		baseKillsRequired = 3000,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 50 }
			}
		}
	},
	{
		id = 75,
		displayName = "Hulking Prehemoth",
		monsterNames = { "Hulking Prehemoth", "Gore Horn", "Emerald Tortoise", "Gorerilla", "Sabretooth" },
		difficulties = { "hard" },
		baseKillsRequired = 3000,
		bonusReward = primalBagBonusReward,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 50 }
			}
		}
	},
	{
		id = 76,
		displayName = "Darklight Emitter",
		monsterNames = { "Darklight Emitter", "Darklight Construct", "Wandering Pillar", "Converter" },
		difficulties = { "hard" },
		baseKillsRequired = 3000,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 50 }
			}
		}
	},
	{
		id = 77,
		displayName = "Brinebrute Inferniarch",
		monsterNames = { "Brinebrute Inferniarch" },
		difficulties = { "hard" },
		baseKillsRequired = 800,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 50 }
			}
		}
	},
	{
		id = 78,
		displayName = "Bloated Man-Maggot",
		monsterNames = { "Bloated Man-Maggot", "Mycobiontic Beetle", "Oozing Corpus" },
		difficulties = { "hard" },
		baseKillsRequired = 3000,
		baseRewards = {
			itemRewards = {
				{ itemId = 3043, count = 50 }
			}
		}
	}
}

return {
	taskTokenItemId = taskTokenItemId,
	dailyFinishedTasksLimit = dailyFinishedTasksLimit,
	taskDifficulties = taskDifficulties,
	configMonsterTasks = configMonsterTasks
}
