class_name OperationDef
extends Resource
## A manipulation the player can spend on to bend a prophecy's odds. M1 uses the
## cost / effect / evidence fields for scoring and the sim harness; scheduling,
## delayed resolution and failure situations arrive in M5.

@export var id: StringName
@export var display: String
@export var coin_cost: int = 10
@export var action_cost: int = 1
@export var duration_phases: int = 0
@export var required_access: Array[StringName] = []
@export_range(0.0, 1.0) var base_success_chance: float = 0.8
@export var evidence_type: StringName = &"rumour"
@export_range(0.0, 1.0) var suspicion_risk: float = 0.10
@export_range(0.0, 0.5) var probability_effect: float = 0.15  ## odds shift to the targeted prophecy on success
@export var relevant_skill: StringName = &""
