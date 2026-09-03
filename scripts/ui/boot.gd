extends Control
## Boot screen. One-time process setup, then hand off to the main menu.

func _ready() -> void:
	ContentDB.ensure_loaded()
	if not ContentDB.errors.is_empty():
		for e in ContentDB.errors:
			push_error("ContentDB: " + e)
		%Status.text = "Content problems (%d) — see console" % ContentDB.errors.size()
		%Status.visible = true
	call_deferred("_advance")

func _advance() -> void:
	get_tree().change_scene_to_file("res://scenes/main_menu/main_menu.tscn")
