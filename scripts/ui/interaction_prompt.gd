extends Control
## Small "[E] Examine" hint. Driven by EventBus.interaction_prompt_changed;
## hidden whenever movement is locked.

func _ready() -> void:
	%Label.text = ""
	%Label.visible = false
	EventBus.interaction_prompt_changed.connect(_set_prompt)
	EventBus.movement_lock_changed.connect(func(locked: bool) -> void:
		if locked:
			_set_prompt(""))

func _set_prompt(text: String) -> void:
	%Label.visible = not text.is_empty()
	%Label.text = "[ E ]   " + text if not text.is_empty() else ""
