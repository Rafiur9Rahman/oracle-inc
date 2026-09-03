extends Node
## GameState — holds the live Campaign and the metadata around it. DATA ONLY:
## no simulation rules (those are in scripts/systems/*). Everything reachable
## from to_dict() is JSON-native once Serializer has run.

const SCHEMA_VERSION := 2

var active: bool = false
var seed_value: int = 0
var game_version: String = ""
var campaign: Campaign = null

func _ready() -> void:
	reset()

func reset() -> void:
	active = false
	seed_value = 0
	game_version = ""
	campaign = null

func new_game(with_seed: int) -> void:
	ContentDB.ensure_loaded()
	reset()
	if ContentDB.scenario == null:
		push_error("GameState.new_game: no scenario loaded; cannot start.")
		return
	seed_value = with_seed
	game_version = project_version()
	campaign = Campaign.new_from_scenario(ContentDB.scenario, with_seed)
	active = true

func project_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0.0.0"))

func to_dict() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"game_version": game_version,
		"seed": seed_value,
		"active": active,
		"campaign": campaign.to_dict() if campaign != null else {},
	}

func from_dict(data: Dictionary) -> void:
	seed_value = int(data.get("seed", 0))
	game_version = str(data.get("game_version", ""))
	active = bool(data.get("active", false))
	var c: Dictionary = data.get("campaign", {})
	campaign = Campaign.from_dict(c) if not c.is_empty() else null
	if campaign == null:
		active = false
