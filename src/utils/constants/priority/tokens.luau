type Token = {
	read Name: string,
	read Icon: string,
	read Default: boolean?,
}

const ability: { Token } = {
	{ Name = "Bear Morph", Icon = "1472425802", Default = true },
	{ Name = "Rage", Icon = "1442700745" },
	{ Name = "Impale", Icon = "2319083910" },
	{ Name = "Festive Nymph Blessing", Icon = "6299503651" },
	{ Name = "Festive Blessing", Icon = "2652424740", Default = true },
	{ Name = "Beesmas Cheer", Icon = "2652364563", Default = true },
}

const loot: { Token } = {
	{ Name = "Ticket", Icon = "1674871631", Default = true },
	{ Name = "Cog", Icon = "11804999942", Default = true },
	{ Name = "Snowflake", Icon = "6087969886", Default = true },
	{ Name = "Gingerbread Bear", Icon = "6077173317", Default = true },

	{ Name = "Silver Egg", Icon = "1471848094", Default = true },
	{ Name = "Gold Egg", Icon = "1471849394", Default = true },
	{ Name = "Diamond Egg", Icon = "1471850677", Default = true },
	{ Name = "Mythic Egg", Icon = "4520739302", Default = true },

	{ Name = "Gifted Silver Egg", Icon = "1987253833", Default = true },
	{ Name = "Gifted Gold Egg", Icon = "1987255318", Default = true },
	{ Name = "Gifted Diamond Egg", Icon = "1987257040", Default = true },
	{ Name = "Gifted Mythic Egg", Icon = "6134473023", Default = true },

	{ Name = "Star Jelly", Icon = "2319943273", Default = true },
	{ Name = "Star Treat", Icon = "2028603146", Default = true },

	{ Name = "Hard Wax", Icon = "8277780065", Default = true },
	{ Name = "Caustic Wax", Icon = "8277781666", Default = true },
	{ Name = "Swirled Wax", Icon = "8277783113", Default = true },
	{ Name = "Turpentine", Icon = "8310376128", Default = true },

	{ Name = "Marshmallow Bee", Icon = "3027672238", Default = true },
	{ Name = "Red Extract", Icon = "2495935291", Default = true },
	{ Name = "Blue Extract", Icon = "2495936060", Default = true },
	{ Name = "Glue", Icon = "2504978518", Default = true },
	{ Name = "Oil", Icon = "2545746569", Default = true },
	{ Name = "Enzymes", Icon = "2584584968", Default = true },
	{ Name = "Glitter", Icon = "2542899798", Default = true },
	{ Name = "Magic Bean", Icon = "2529092020", Default = true },
	{ Name = "Cloud Vial", Icon = "3030569073", Default = true },
	{ Name = "Smooth Dice", Icon = "8054996680", Default = true },
}

const treats: { Token } = {
	{ Name = "Sunflower Seed", Icon = "1952682401" },
	{ Name = "Strawberry", Icon = "1952740625" },
	{ Name = "Pineapple", Icon = "1952796032" },
	{ Name = "Blueberry", Icon = "2028453802" },
	{ Name = "Coconut", Icon = "3012679515" },
	{ Name = "Neonberry", Icon = "4483267595" },
	{ Name = "Bitterberry", Icon = "4483236276" },
	{ Name = "Moon Charm", Icon = "2306224708" },
}

return {
	Ability = ability,
	Loot = loot,
	Treats = treats,
}
