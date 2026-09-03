class_name ProphecyTemplateDef
extends Resource
## One of the supported prophecy combinations. Constrains which components can
## fill each slot, so the builder (M4) can only assemble authored shapes.

@export var id: StringName
@export var display: String
@export var subject_id: StringName          ## who/what the prophecy is about (concrete)
@export var outcome_id: StringName
@export var permitted_deadlines: Array[StringName] = []
@export var permitted_conditions: Array[StringName] = []    ## empty -> no condition allowed
@export var permitted_symbols: Array[StringName] = []       ## empty -> no symbol allowed
@export_range(0.0, 1.0) var base_difficulty: float = 0.5
@export_range(0.0, 1.0) var drama: float = 0.3
@export_multiline var sentence_pattern: String = "{subject}: {outcome} {deadline}{condition}{symbol}"
