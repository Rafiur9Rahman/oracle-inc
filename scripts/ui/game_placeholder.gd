extends Control
## Stand-in for the office screen (arrives in Milestone 3). Confirms a campaign
## is live and offers a way back to the menu. Also the quickest manual check
## that New Game / Continue carried state across the scene change.

func _ready() -> void:
	%Info.text = _describe()
	%SaveButton.pressed.connect(_on_save)
	%MenuButton.pressed.connect(_on_menu)
	%MenuButton.grab_focus()

func _describe() -> String:
	if not GameState.active:
		return "No active campaign."
	return "Campaign active\nSeed: %d\nGame version: %s\nSchema: v%d" % [
		GameState.seed_value, GameState.game_version, GameState.SCHEMA_VERSION,
	]

func _on_save() -> void:
	var ok := SaveManager.write(SaveManager.MANUAL_SLOT, GameState.to_dict())
	%Info.text = _describe() + ("\n\nSaved." if ok else "\n\nSave failed.")

func _on_menu() -> void:
	GameState.reset()
	EventBus.returned_to_menu.emit()
	get_tree().change_scene_to_file("res://scenes/main_menu/main_menu.tscn")
