extends Node2D
## The explorable town. Walk to the Oracle stall and press E / Space / Enter to
## consult her - that opens the prophecy overlay for one customer.

const PROPHECY_OVERLAY := preload("res://scenes/prophecy_overlay.tscn")

var _in_range: bool = false
var _overlay: CanvasLayer = null

@onready var _player: CharacterBody2D = $Player
@onready var _hint: Label = $UI/InteractHint
@onready var _stats: Label = $UI/WorldStats

func _ready() -> void:
	$OracleStall.body_entered.connect(_on_stall_entered)
	$OracleStall.body_exited.connect(_on_stall_exited)
	GameState.stats_changed.connect(_refresh_stats)
	_hint.hide()
	_refresh_stats()

func _on_stall_entered(body: Node) -> void:
	if body == _player:
		_in_range = true
		_refresh_hint()

func _on_stall_exited(body: Node) -> void:
	if body == _player:
		_in_range = false
		_refresh_hint()

func _refresh_hint() -> void:
	_hint.visible = _in_range and _overlay == null

func _refresh_stats() -> void:
	_stats.text = "Rep %d    Susp %d    Gold %d    Customer %d / %d" % [
		GameState.reputation, GameState.suspicion, GameState.wealth,
		GameState.round_number, Balance.TOTAL_ROUNDS,
	]

func _unhandled_input(event: InputEvent) -> void:
	if _overlay != null or not _in_range:
		return
	var wants := event.is_action_pressed("ui_accept")
	if event is InputEventKey and event.pressed and not event.echo \
			and event.physical_keycode == KEY_E:
		wants = true
	if wants:
		_open_prophecy()

func _open_prophecy() -> void:
	_overlay = PROPHECY_OVERLAY.instantiate()
	_overlay.closed.connect(_on_prophecy_closed)
	add_child(_overlay)
	_player.frozen = true
	_refresh_hint()

func _on_prophecy_closed() -> void:
	_overlay = null
	_player.frozen = false
	_refresh_hint()
