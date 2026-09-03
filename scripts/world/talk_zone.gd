extends Area2D
## Sits on a ClientActor so the player's interaction probe (layer 4) can find it.
## Forwards to the parent client.

func get_prompt() -> String:
	return get_parent().get_prompt()

func interact() -> void:
	get_parent().interact()
