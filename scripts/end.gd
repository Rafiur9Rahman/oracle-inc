extends Control

func _ready() -> void:
	%PlayAgainButton.pressed.connect(_on_play_again)

	if GameState.last_won:
		%EndingTitle.text = GameState.ending_title()
		%EndingSub.text = "After ten prophecies, this is what the city calls you."
	else:
		%EndingTitle.text = "Exposed as a fraud"
		%EndingSub.text = "Suspicion reached %d. They came for you before the tenth round." % GameState.suspicion

	%FinalStats.text = "Reputation %d      Gold %d      Suspicion %d" % [
		GameState.reputation, GameState.wealth, GameState.suspicion,
	]

func _on_play_again() -> void:
	GameState.reset()
	get_tree().change_scene_to_file("res://scenes/world.tscn")
