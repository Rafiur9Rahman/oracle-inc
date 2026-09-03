extends CanvasLayer
## In-office pause menu (design doc §15: pause time on a decision panel). Toggled
## by the `pause_menu` key. Resume / Save / Settings / Main menu.

func _ready() -> void:
	%Root.hide()
	%Resume.pressed.connect(close)
	%Save.pressed.connect(_on_save)
	%SettingsButton.pressed.connect(_on_settings)
	%Menu.pressed.connect(_on_menu)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_menu"):
		_toggle()
		get_viewport().set_input_as_handled()

func _toggle() -> void:
	if %Root.visible:
		close()
	else:
		open()

func open() -> void:
	%SaveNote.visible = false
	%Root.show()
	get_tree().paused = true
	%Resume.grab_focus()

func close() -> void:
	%Root.hide()
	get_tree().paused = false

func _on_save() -> void:
	var ok := SaveManager.write(SaveManager.MANUAL_SLOT, GameState.to_dict())
	%SaveNote.text = "Saved." if ok else "Save failed."
	%SaveNote.visible = true

func _on_settings() -> void:
	get_tree().paused = false
	SettingsScreen.return_to = "res://scenes/world/game_root.tscn"
	get_tree().change_scene_to_file("res://scenes/settings/settings_screen.tscn")

func _on_menu() -> void:
	get_tree().paused = false
	GameState.reset()
	EventBus.returned_to_menu.emit()
	get_tree().change_scene_to_file("res://scenes/main_menu/main_menu.tscn")
