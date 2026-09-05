class_name Player
extends CharacterBody2D
## The Oracle. Free movement with four-direction facing. Frozen whenever
## ExplorationSystem holds a lock (dialogue, menu, cutscene, transition).
##
## Collision layers: 1 world, 2 player, 4 interactables, 8 doors, 32 chairs.

const SPEED := 62.0
const STANDING_SPRITE_POSITION := Vector2(0, -15)
const SEATED_SPRITE_POSITION := Vector2(0, -11)
## Walk sheets are a strict 3-col x 4-row grid. Row order: down, left, right, up.
const ROW := {&"down": 0, &"left": 1, &"right": 2, &"up": 3}
const FACE_VEC := {
	&"down": Vector2(0, 1), &"up": Vector2(0, -1), &"left": Vector2(-1, 0), &"right": Vector2(1, 0),
}

var facing: StringName = &"down"
var _walk_time := 0.0
var _target: Node = null
var _seat: Seat = null

@onready var _sprite: Sprite2D = $Sprite2D
@onready var _probe: Area2D = $Probe

func _ready() -> void:
	add_to_group(&"player")
	_probe.area_entered.connect(func(_a: Area2D) -> void: _refresh_target())
	_probe.area_exited.connect(func(_a: Area2D) -> void: _refresh_target())
	_apply_frame()

func _physics_process(delta: float) -> void:
	if is_seated():
		velocity = Vector2.ZERO
		_walk_time = 0.0
		_apply_frame()
		return

	var dir := Vector2.ZERO
	if not ExplorationSystem.is_locked():
		dir = Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")

	velocity = dir * SPEED
	move_and_slide()

	if dir.length() > 0.1:
		facing = _facing_from(dir)
		_walk_time += delta
	else:
		_walk_time = 0.0

	_probe.position = FACE_VEC[facing] * 11.0
	_refresh_target()
	_apply_frame()

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"interact") or ExplorationSystem.is_locked():
		return
	if is_seated():
		_seat.interact_with(self)
		get_viewport().set_input_as_handled()
	elif _target != null:
		if _target.has_method(&"interact_with"):
			_target.interact_with(self)
		else:
			_target.interact()
		get_viewport().set_input_as_handled()

## The interactable currently in front of the player, or null.
func current_target() -> Node:
	return _target

func is_seated() -> bool:
	return is_instance_valid(_seat)

func sit_on(seat: Seat, pos: Vector2, face: StringName) -> void:
	_seat = seat
	global_position = pos.round()
	facing = face
	velocity = Vector2.ZERO
	_walk_time = 0.0
	_sprite.position = SEATED_SPRITE_POSITION
	_target = seat
	_apply_frame()
	EventBus.interaction_prompt_changed.emit(seat.get_prompt())

func stand_from_seat(pos: Vector2, face: StringName) -> void:
	_seat = null
	global_position = pos.round()
	facing = face
	velocity = Vector2.ZERO
	_walk_time = 0.0
	_sprite.position = STANDING_SPRITE_POSITION
	_target = null
	_apply_frame()
	EventBus.interaction_prompt_changed.emit("")

## Called when the occupied chair leaves the tree during a room transition.
func cancel_seat(seat: Seat) -> void:
	if _seat != seat:
		return
	_seat = null
	_sprite.position = STANDING_SPRITE_POSITION
	_target = null
	EventBus.interaction_prompt_changed.emit("")

## Of the areas overlapping the probe, the interactable closest to the probe
## point (which sits just ahead of the player in the facing direction). Static
## and pure so the pick is unit-testable without a physics frame. Ties break on
## iteration order, which is stable for a given frame.
static func nearest_interactable(probe_pos: Vector2, areas: Array) -> Node:
	var best: Node = null
	var best_d := INF
	for a in areas:
		if not (a is Node2D) or not a.has_method(&"interact"):
			continue
		var d := probe_pos.distance_squared_to((a as Node2D).global_position)
		if d < best_d:
			best_d = d
			best = a
	return best

func teleport(pos: Vector2, face: StringName) -> void:
	if is_instance_valid(_seat):
		var old_seat := _seat
		_seat = null
		old_seat.release_occupant(self)
	global_position = pos.round()
	facing = face
	velocity = Vector2.ZERO
	_walk_time = 0.0
	_sprite.position = STANDING_SPRITE_POSITION
	_apply_frame()

# --- internals --------------------------------------------------------

func _facing_from(dir: Vector2) -> StringName:
	if absf(dir.x) > absf(dir.y):
		return &"right" if dir.x > 0.0 else &"left"
	return &"down" if dir.y > 0.0 else &"up"

func _apply_frame() -> void:
	var col := 1
	if _walk_time > 0.0:
		col = int(_walk_time * 8.0) % 3
	_sprite.frame = int(ROW[facing]) * 3 + col

func _refresh_target() -> void:
	if is_seated():
		return
	var best := nearest_interactable(_probe.global_position, _probe.get_overlapping_areas())
	if best == _target:
		return
	_target = best
	var prompt := ""
	if _target != null and _target.has_method("get_prompt"):
		prompt = _target.get_prompt()
	EventBus.interaction_prompt_changed.emit(prompt)
