class_name EventDef
extends Resource
## An authored narrative card. M1 defines the shape and one sample; the Rook
## chain and the EventSystem selector arrive in M7.

@export var id: StringName
@export var title: String
@export_multiline var body: String
@export var priority: int = 0
@export var cooldown_weeks: int = 0
@export var one_shot: bool = true
## Trigger clauses, ALL must hold. Each: {"key": "suspicion", "op": ">=", "value": 25}
@export var trigger_conditions: Array = []
## Choices. Each: {"id": "deflect", "label": "...", "effects": {"suspicion": 3}}
@export var choices: Array = []
