class_name ScenarioDef
extends Resource
## The seven-week Lantern Market scenario: starting state, weekly cadence,
## win / lose thresholds and which clients appear when. Thresholds are
## provisional until the loop is playable (M7).

@export var id: StringName
@export var display: String
@export var weeks: int = 7

@export_group("Starting resources")
@export var start_coin: int = 40
@export var start_insight: int = 0
@export var start_action_points: int = 3
@export var start_credibility: int = 20
@export var start_suspicion: int = 0

@export_group("Weekly")
@export var action_points_per_week: int = 3

@export_group("Endings")
@export var win_credibility: int = 45
@export var win_max_suspicion: int = 60
@export var lose_suspicion: int = 100

## [{ "week": 1, "clients": [&"mara_venn", &"toma_scrivener"] }, ...]
@export var appearance_schedule: Array = []
