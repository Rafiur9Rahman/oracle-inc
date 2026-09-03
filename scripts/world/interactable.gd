class_name Interactable
extends Area2D
## A world object the player can face and press interact on. On layer 4.
## For M11: an optional dialogue line. M12 routes `interacted` to the real
## ledger / lens / drawer / coin-box panels.

@export var prompt: String = "Examine"
@export var speaker: String = ""
@export_multiline var lines: String = ""

signal interacted

func get_prompt() -> String:
	return prompt

func interact() -> void:
	interacted.emit()
	if not lines.strip_edges().is_empty():
		EventBus.dialogue_requested.emit(PackedStringArray(lines.split("\n\n", false)), speaker)
