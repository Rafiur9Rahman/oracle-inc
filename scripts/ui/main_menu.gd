extends Control
## Main menu. New Game seeds a fresh campaign; Continue restores the newest save.

func _ready() -> void:
	%NewGameButton.pressed.connect(_on_new_game)
	%ContinueButton.pressed.connect(_on_continue)
	%SettingsButton.pressed.connect(_on_settings)
	%QuitButton.pressed.connect(_on_quit)

	%ContinueButton.disabled = not SaveManager.has_any_save()
	%SettingsNote.visible = false
	Fx.fade_in(self)
	%NewGameButton.grab_focus()

func _on_new_game() -> void:
	GameState.new_game(_fresh_seed())
	if not GameState.active:
		%SettingsNote.text = "Could not start — content failed to load. See console."
		%SettingsNote.visible = true
		return
	EventBus.game_started.emit(GameState.seed_value)
	get_tree().change_scene_to_file("res://scenes/world/game_root.tscn")

func _on_continue() -> void:
	var slot := SaveManager.newest_slot()
	if String(slot).is_empty():
		return
	var save_data := SaveManager.read(slot)
	if save_data.is_empty():
		push_warning("Continue: newest save could not be read.")
		return
	GameState.from_dict(save_data)
	if GameState.campaign == null:
		push_warning("Continue: save had no campaign.")
		return
	GameState.active = true
	EventBus.game_loaded.emit(slot)
	get_tree().change_scene_to_file("res://scenes/world/game_root.tscn")

func _on_settings() -> void:
	SettingsScreen.return_to = "res://scenes/main_menu/main_menu.tscn"
	get_tree().change_scene_to_file("res://scenes/settings/settings_screen.tscn")

func _on_quit() -> void:
	get_tree().quit()

func _fresh_seed() -> int:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return int(rng.randi()) | (int(rng.randi()) << 32)
