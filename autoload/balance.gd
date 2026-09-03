extends Node
## Every tunable number in the game lives here and nowhere else.
## Once the loop is playable you will be editing this file constantly.

# --- Prophecy boldness: base success chance (0..1) and the stat swing ---
const BOLDNESS := {
	"vague": {
		"label": "Vague",
		"base": 0.85,
		"win_gold": 20, "win_rep": 3,
		"loss_rep": -3,
	},
	"confident": {
		"label": "Confident",
		"base": 0.60,
		"win_gold": 40, "win_rep": 7,
		"loss_rep": -6,
	},
	"precise": {
		"label": "Precise",
		"base": 0.35,
		"win_gold": 80, "win_rep": 15,
		"loss_rep": -12,
	},
}

# --- Action: how hard you rig the outcome ---
const ACTION := {
	"nothing": { "label": "Do nothing", "bonus": 0.00, "cost": 0,  "suspicion": 0 },
	"nudge":   { "label": "Nudge",      "bonus": 0.20, "cost": 15, "suspicion": 5 },
	"force":   { "label": "Force",      "bonus": 0.40, "cost": 35, "suspicion": 12 },
}

const SUCCESS_CAP := 0.95   # no prophecy is ever a sure thing
const FAIL_SUSPICION := 10  # a wrong prophecy makes people talk

# --- Starting state ---
const START_REPUTATION := 20
const START_SUSPICION := 0
const START_WEALTH := 50
const TOTAL_ROUNDS := 10
const SUSPICION_LOSS := 100 # reach this and you are exposed as a fraud

# --- Endings: highest tier whose threshold reputation clears, wins ---
const ENDINGS := [
	[85, "Whispered advisor to kings"],
	[60, "Oracle to the merchant houses"],
	[30, "Respected local oracle"],
	[0,  "Forgotten street teller"],
]
