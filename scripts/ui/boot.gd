extends Control
## Boot screen. Process-wide one-time setup will live here as the game grows.
## For now it simply hands off to the main menu.

func _ready() -> void:
	call_deferred("_advance")

func _advance() -> void:
	get_tree().change_scene_to_file("res://scenes/main_menu/main_menu.tscn")
