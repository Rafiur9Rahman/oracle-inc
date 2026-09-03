extends Control

func _ready() -> void:
	%StartButton.pressed.connect(_on_start)

func _on_start() -> void:
	GameState.reset()
	get_tree().change_scene_to_file("res://scenes/world.tscn")
