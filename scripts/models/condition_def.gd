class_name ConditionDef
extends Resource
## An optional precondition clause ("after a sign comes from the harbour").
## Makes the prophecy more specific and dramatic and gives the player a hook to
## engineer, but lowers the natural probability.

@export var id: StringName
@export var display: String
@export_range(0.0, 1.0) var specificity_add: float = 0.15
@export_range(0.0, 1.0) var drama_add: float = 0.10
@export_range(0.0, 1.0) var flexibility_add: float = 0.10
@export_range(-0.3, 0.3) var probability_mod: float = -0.10
