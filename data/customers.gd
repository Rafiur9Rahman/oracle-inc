class_name Customers
extends RefCounted
## The entire content budget for 0.1. Same maths for everyone; only the words
## change. Add rows here freely - nothing else needs to know.

const ALL := [
	{
		"name": "Corvin, a merchant",
		"emoji": "⛵",
		"request": "My ships are a month overdue. Will they return before winter?",
		"nudge_label": "Bribe the harbourmaster",
		"force_label": "Send a fast sloop after them",
		"success_text": "The sails crest the horizon a week before the first frost.",
		"fail_text": "Winter seals the harbour. The ships are never seen again.",
	},
	{
		"name": "Old Marta, a farmer",
		"emoji": "\U0001F33E",
		"request": "The sky has been wrong all season. Will the harvest come in?",
		"nudge_label": "Send labourers to her fields",
		"force_label": "Divert the canal to her land",
		"success_text": "Her barns fill while her neighbours' stand half empty.",
		"fail_text": "The rain never breaks. The fields wither to straw.",
	},
	{
		"name": "Lady Aveline",
		"emoji": "\U0001F48D",
		"request": "My daughter is promised to a northern house. Will the match hold?",
		"nudge_label": "Spread flattering rumours",
		"force_label": "Pay off the groom's debts",
		"success_text": "The banns are read. The two houses are bound by spring.",
		"fail_text": "The groom's family withdraws without a word. Shame follows.",
	},
	{
		"name": "General Rufus",
		"emoji": "⚔️",
		"request": "We march on the hill fort at dawn. Do the omens favour us?",
		"nudge_label": "Misdirect the enemy scouts",
		"force_label": "Bribe the fort's gate captain",
		"success_text": "The fort falls by midday with barely a wall breached.",
		"fail_text": "The assault breaks on the walls. The general limps home.",
	},
	{
		"name": "Sena, a young mother",
		"emoji": "\U0001F476",
		"request": "Tell me my newborn son will grow strong and want for nothing.",
		"nudge_label": "Arrange a wet nurse quietly",
		"force_label": "Make the child a client's heir",
		"success_text": "The boy thrives, plump and loud, through his first hard winter.",
		"fail_text": "The fever season takes him before the almond trees flower.",
	},
	{
		"name": "Dax, a caravan master",
		"emoji": "\U0001F42B",
		"request": "The desert road has swallowed three caravans. Will mine cross safe?",
		"nudge_label": "Poach a rival's desert guide",
		"force_label": "Pay the dune tribes a toll",
		"success_text": "His camels walk in through the east gate, packs intact.",
		"fail_text": "Only a lame camel returns, and no man with it.",
	},
]

static func random_customer(rng: RandomNumberGenerator) -> Dictionary:
	return ALL[rng.randi() % ALL.size()]
