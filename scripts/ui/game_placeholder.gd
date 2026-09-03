extends Control
## Stand-in for the office screen (arrives in M3). For M2 it is a bare campaign
## dashboard: advance the phase clock, watch resources, save, return to menu.

func _ready() -> void:
	%AdvanceButton.pressed.connect(_on_advance)
	%SaveButton.pressed.connect(_on_save)
	%MenuButton.pressed.connect(_on_menu)
	EventBus.phase_advanced.connect(func(_w: int, _p: int) -> void: _refresh())
	EventBus.scenario_ended.connect(func(_id: StringName) -> void: _refresh())
	EventBus.resources_changed.connect(func(_snap: Dictionary) -> void: _refresh())
	_refresh()
	%AdvanceButton.grab_focus()

func _on_advance() -> void:
	if GameState.campaign != null and not GameState.campaign.ended:
		TimeSystem.advance_phase(GameState.campaign)

func _on_save() -> void:
	var ok := SaveManager.write(SaveManager.MANUAL_SLOT, GameState.to_dict())
	%Note.text = "Saved." if ok else "Save failed."
	%Note.visible = true

func _on_menu() -> void:
	GameState.reset()
	EventBus.returned_to_menu.emit()
	get_tree().change_scene_to_file("res://scenes/main_menu/main_menu.tscn")

func _refresh() -> void:
	var c := GameState.campaign
	if c == null:
		%Info.text = "No active campaign."
		%AdvanceButton.disabled = true
		return
	var co := c.company
	var lines := [
		"Week %d of %d   —   %s" % [c.week, c.total_weeks, TimeSystem.phase_name(c.phase)],
		"",
		"Coin %d      Insight %d      Action points %d" % [co.coin, co.insight, co.action_points],
		"Credibility %d      Suspicion %d" % [co.credibility, co.suspicion],
		"",
		"Seed %d" % GameState.seed_value,
	]
	if c.ended:
		lines.append("")
		lines.append("SCENARIO ENDED  —  %s" % c.ending_id)
	%Info.text = "\n".join(lines)
	%AdvanceButton.disabled = c.ended
