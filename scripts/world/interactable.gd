class_name Interactable
extends Area2D
## A world object the player faces and presses interact on. On layer 4.
##
## kind:
##   "panel"        — opens the ledger overlay on `route` (one of the 5 tabs),
##                    or just shows `lines` if no route.
##   "advance_time" — rest / close up: fades and advances the phase.
##   "toggle_shop"  — flips campaign.flags.shop_open (M13 uses it for arrivals).

@export var prompt: String = "Examine"
@export_enum("panel", "advance_time", "toggle_shop") var kind: String = "panel"
@export var route: StringName = &""
@export var speaker: String = ""
@export_multiline var lines: String = ""

signal interacted

func get_prompt() -> String:
	if kind == "toggle_shop":
		var open := GameState.campaign != null and bool(GameState.campaign.flags.get("shop_open", false))
		return "Turn the sign to CLOSED" if open else "Turn the sign to OPEN"
	return prompt

func interact() -> void:
	interacted.emit()
	match kind:
		"advance_time":
			EventBus.rest_requested.emit()
		"toggle_shop":
			if GameState.campaign != null:
				var now := bool(GameState.campaign.flags.get("shop_open", false))
				GameState.campaign.flags["shop_open"] = not now
				EventBus.shop_open_changed.emit(not now)
		_:
			if not String(route).is_empty():
				EventBus.ledger_requested.emit(route)
			elif not lines.strip_edges().is_empty():
				EventBus.dialogue_requested.emit(PackedStringArray(lines.split("\n\n", false)), speaker)
