class_name TownRite
extends Area2D
## A place in town where a town rite can be performed (M20c). On layer 4, so the
## player's nearest-facing probe finds it like any Interactable.
##
## Sibling of FieldSite, deliberately kept separate: a field site runs an
## operation (coin, risk, evidence), a rite is social (no coin, no evidence,
## cannot fail). They share a shape but not a meaning, and folding rites into
## FieldSite would have meant an OperationDef that is not an operation.

@export var rite_id: StringName = &""

func get_prompt() -> String:
	return str(TownRiteSystem.rite(rite_id).get("prompt", "Examine"))

func interact() -> void:
	EventBus.town_rite_requested.emit(rite_id)
