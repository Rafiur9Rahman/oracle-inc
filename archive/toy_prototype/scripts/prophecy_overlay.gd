extends CanvasLayer
## One customer, shown on top of the world. Pick boldness, pick action, resolve,
## then either close (back to the world) or jump to the end screen.

signal closed

var _rng := RandomNumberGenerator.new()
var _customer: Dictionary
var _boldness: String = ""

@onready var _boldness_buttons := {
	"vague": %VagueButton,
	"confident": %ConfidentButton,
	"precise": %PreciseButton,
}
@onready var _action_buttons := {
	"nothing": %NothingButton,
	"nudge": %NudgeButton,
	"force": %ForceButton,
}

func _ready() -> void:
	_rng.randomize()
	for key in _boldness_buttons:
		_boldness_buttons[key].pressed.connect(_on_boldness.bind(key))
	for key in _action_buttons:
		_action_buttons[key].pressed.connect(_on_action.bind(key))
	%ContinueButton.pressed.connect(_on_continue)

	%ResolutionPanel.hide()
	_load_customer()
	_refresh_stats()

func _load_customer() -> void:
	_customer = Customers.random_customer(_rng)
	%CustomerEmoji.text = _customer["emoji"]
	%CustomerName.text = _customer["name"]
	%CustomerRequest.text = _customer["request"]
	for key in _boldness_buttons:
		_boldness_buttons[key].button_pressed = false
	_update_affordability()
	_update_prompt()

func _on_boldness(key: String) -> void:
	_boldness = key
	for k in _boldness_buttons:
		_boldness_buttons[k].button_pressed = (k == key)
	_update_prompt()

func _on_action(key: String) -> void:
	if _boldness == "":
		return
	if not GameState.can_afford(key):
		return
	_resolve(key)

func _update_prompt() -> void:
	if _boldness == "":
		%Prompt.text = "How bold is your prophecy?"
	else:
		%Prompt.text = "A %s prophecy. Now choose how to make it come true." % \
			String(Balance.BOLDNESS[_boldness]["label"]).to_lower()

func _update_affordability() -> void:
	for key in _action_buttons:
		var cost := int(Balance.ACTION[key]["cost"])
		var label := String(Balance.ACTION[key]["label"])
		if key == "nudge":
			label = _customer["nudge_label"]
		elif key == "force":
			label = _customer["force_label"]
		_action_buttons[key].text = label if cost == 0 else "%s  (%d g)" % [label, cost]
		_action_buttons[key].disabled = not GameState.can_afford(key)

func _resolve(action_key: String) -> void:
	var result := Resolve.run(_boldness, action_key, _rng)
	GameState.apply_result(result)
	_show_resolution(result)

func _show_resolution(result: Dictionary) -> void:
	var won: bool = result["success"]
	%ResultTitle.text = "The prophecy holds." if won else "The prophecy fails."
	%ResultFlavour.text = _customer["success_text"] if won else _customer["fail_text"]
	%ResultStats.text = "Reputation %+d     Gold %+d     Suspicion %+d" % [
		int(result["rep_delta"]), int(result["gold_delta"]), int(result["suspicion_delta"]),
	]
	%ResolutionPanel.show()

func _on_continue() -> void:
	%ResolutionPanel.hide()
	if GameState.is_exposed():
		GameState.last_won = false
		get_tree().change_scene_to_file("res://scenes/end.tscn")
	elif GameState.is_final_round():
		GameState.last_won = true
		get_tree().change_scene_to_file("res://scenes/end.tscn")
	else:
		GameState.next_round()
		closed.emit()
		queue_free()

func _refresh_stats() -> void:
	%StatBar.text = "Rep %d   Susp %d   Gold %d   Customer %d/%d" % [
		GameState.reputation, GameState.suspicion, GameState.wealth,
		GameState.round_number, Balance.TOTAL_ROUNDS,
	]
