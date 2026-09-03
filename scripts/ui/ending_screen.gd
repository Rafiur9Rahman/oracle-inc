extends Control

func _ready() -> void:
	var id := &"forgotten_street_teller"
	if GameState.campaign != null and not String(GameState.campaign.ending_id).is_empty():
		id = GameState.campaign.ending_id
	var e := ContentDB.ending(id)

	%Title.text = e.title if e != null else String(id)
	%Body.text = e.body if e != null else ""
	%Verdict.text = "A run to remember." if (e != null and e.is_success) else "The company did not survive intact."
	%Verdict.add_theme_color_override("font_color",
		Color(0.3059, 0.5451, 0.4471) if (e != null and e.is_success) else Color(0.6196, 0.2471, 0.298))

	if GameState.campaign != null:
		var co := GameState.campaign.company
		%Stats.text = "Final  —  Credibility %d      Suspicion %d      Coin %d      Insight %d" % [
			co.credibility, co.suspicion, co.coin, co.insight,
		]

	%MenuButton.pressed.connect(_to_menu)
	%NewGameButton.pressed.connect(_new_game)
	Fx.fade_in(self)
	%MenuButton.grab_focus()

func _to_menu() -> void:
	GameState.reset()
	EventBus.returned_to_menu.emit()
	get_tree().change_scene_to_file("res://scenes/main_menu/main_menu.tscn")

func _new_game() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	GameState.new_game(int(rng.randi()) | (int(rng.randi()) << 32))
	if GameState.active:
		EventBus.game_started.emit(GameState.seed_value)
		get_tree().change_scene_to_file("res://scenes/world/game_root.tscn")
	else:
		_to_menu()
