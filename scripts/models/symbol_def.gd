class_name SymbolDef
extends Resource
## An optional poetic clause ("a red bird will mark the hour"). Adds interpretive
## flexibility and drama; carries no probability effect of its own.

@export var id: StringName
@export var display: String
@export_range(0.0, 1.0) var flexibility_add: float = 0.25
@export_range(0.0, 1.0) var drama_add: float = 0.15
