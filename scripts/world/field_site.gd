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
	var label := str(s.get("prompt", "Examine"))
	# Say so from outside rather than making the player open the panel to find
	# out the place is shut. The panel still explains when it reopens.
	if not FieldSiteSystem.is_open(GameState.campaign, site_id):
		return label + "  (closed)"
	return label

func interact() -> void:
	EventBus.field_site_requested.emit(site_id)
