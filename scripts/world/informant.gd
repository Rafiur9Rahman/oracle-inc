class_name Informant
extends Area2D
## The nameless street informant loitering in the Lantern Market. Interactable
## (layer 4, found by the player's probe like any Interactable). Talking opens
## the informant panel — the trade itself is InformantSystem's job.
##
## Deliberately not Captain Orso Vale: he is a scheduled client in the
## lantern_market scenario (weeks 2/3/6) and can't also be standing here.

func get_prompt() -> String:
	return "Speak to the informant"

func interact() -> void:
	EventBus.informant_requested.emit()
