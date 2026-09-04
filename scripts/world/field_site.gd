class_name FieldSite
extends Area2D
## A place in town where an operation can be run by hand (M20). On layer 4, so
## the player's existing nearest-facing probe finds it like any Interactable.
##
## The node carries only its authored id; everything about what the site does
## lives in FieldSiteSystem.SITES. Interacting opens the field-site panel — the
## work itself goes through OperationSystem exactly as the ledger's City tab does.

@export var site_id: StringName = &""

func get_prompt() -> String:
	var s := FieldSiteSystem.site(site_id)
	return str(s.get("prompt", "Examine"))

func interact() -> void:
	EventBus.field_site_requested.emit(site_id)
