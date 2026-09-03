extends Node
## GameState — the mutable campaign state container. DATA ONLY.
##
## RULES
##   - No simulation logic here. Rules live in scripts/systems/*. This node is
##     a bag of serialisable values plus a to_dict()/from_dict() round-trip.
##   - Everything reachable from to_dict() must be JSON-native (numbers, bools,
##     strings, arrays, string-keyed dictionaries). Model classes convert their
##     own StringName / enum / vector fields before handing them up.
##   - Systems read and write these fields; they do not subclass this node.
##
## In M0 the campaign body (company / world / prophecies / staff) is still
## empty. M1 and M2 fill it via dedicated model classes.

const SCHEMA_VERSION := 1

var active: bool = false          ## is a campaign currently in progress
var seed_value: int = 0           ## master RNG seed for this campaign
var game_version: String = ""     ## project version that created the campaign

## Filled by systems in later milestones. Kept as plain dictionaries here so the
## save layer never needs to know their shape.
var company: Dictionary = {}
var world: Dictionary = {}
var rng_snapshot: Dictionary = {} ## RngStreams.snapshot() — see scripts/utilities/rng_streams.gd

func _ready() -> void:
	reset()

func reset() -> void:
	active = false
	seed_value = 0
	game_version = ""
	company = {}
	world = {}
	rng_snapshot = {}

func new_game(with_seed: int) -> void:
	reset()
	active = true
	seed_value = with_seed
	game_version = project_version()

func project_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0.0.0"))

func to_dict() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"game_version": game_version,
		"seed": seed_value,
		"active": active,
		"company": company.duplicate(true),
		"world": world.duplicate(true),
		"rng": rng_snapshot.duplicate(true),
	}

func from_dict(data: Dictionary) -> void:
	seed_value = int(data.get("seed", 0))
	game_version = str(data.get("game_version", ""))
	active = bool(data.get("active", false))
	company = (data.get("company", {}) as Dictionary).duplicate(true)
	world = (data.get("world", {}) as Dictionary).duplicate(true)
	rng_snapshot = (data.get("rng", {}) as Dictionary).duplicate(true)
