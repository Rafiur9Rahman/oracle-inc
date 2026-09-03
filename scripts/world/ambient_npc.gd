class_name AmbientNpc
extends CharacterBody2D
## A nameless market-goer: strolls between random walkable points near a home
## anchor, pausing to idle in between. Pure flavour — not interactable, holds no
## campaign state. Collides with walls only (layer 16, mask 1) so it can never
## permanently block the player, exactly like ClientActor.
##
## DETERMINISM: wander uses a LOCAL RandomNumberGenerator seeded in setup(). It
## never touches campaign.rng — the sim's determinism contract must not depend on
## how many steps a background NPC happened to take.

const SPEED := 34.0            ## unhurried; below the player (62) and clients (58)
const IDLE_MIN := 1.4          ## seconds paused between strolls
const IDLE_MAX := 4.5
const FIRST_IDLE_MAX := 0.7    ## the crowd starts moving soon after the room loads
const WANDER_RADIUS := 3       ## cells from home a stroll target may fall
const STROLL_TRIES := 6        ## attempts to find a free target cell per stroll
const ARRIVE_DIST := 2.0       ## px: a waypoint counts as reached
const STUCK_TIME := 1.0        ## s shoving a wall before the stroll is abandoned
const ANIM_FPS := 8.0

enum St { IDLE, WALKING }

var _room: Room
var _home: Vector2i = Vector2i.ZERO
var _rng := RandomNumberGenerator.new()
var _state: int = St.IDLE
var _path: PackedVector2Array = PackedVector2Array()
var _leg := 0
var _idle_timer := 0.0
var _idle_for := 0.0
var _stuck := 0.0
var _anim_t := 0.0
var _row := 0
var _first_idle := true

@onready var _sprite: Sprite2D = $Sprite2D

func setup(room: Room, home_cell: Vector2i, seed_value: int, start_pos: Vector2 = Vector2.INF) -> void:
	_room = room
	_home = home_cell
	_rng.seed = seed_value
	global_position = start_pos if start_pos != Vector2.INF else room.world_of(home_cell)
	# No bespoke art yet: tint the placeholder sheet, low saturation so a few of
	# them read as background rather than as named characters (see ClientActor).
	_sprite.self_modulate = Color.from_hsv(_rng.randf(), 0.30, _rng.randf_range(0.78, 0.98))
	_face(Vector2.DOWN)
	_enter_idle()

func _physics_process(delta: float) -> void:
	_anim_t += delta
	match _state:
		St.IDLE:
			_idle_timer += delta
			if _idle_timer >= _idle_for:
				_pick_stroll()
		St.WALKING:
			_walk(delta)
	_animate()

# --- FSM --------------------------------------------------------------

func _enter_idle() -> void:
	_state = St.IDLE
	_path = PackedVector2Array()
	velocity = Vector2.ZERO
	_idle_timer = 0.0
	if _first_idle:
		_first_idle = false
		_idle_for = _rng.randf_range(0.1, FIRST_IDLE_MAX)
	else:
		_idle_for = _rng.randf_range(IDLE_MIN, IDLE_MAX)

func _pick_stroll() -> void:
	for _attempt in STROLL_TRIES:
		var c := _home + Vector2i(
			_rng.randi_range(-WANDER_RADIUS, WANDER_RADIUS),
			_rng.randi_range(-WANDER_RADIUS, WANDER_RADIUS))
		if c != _room.cell_of(global_position) and _room.is_walkable(c):
			_path = _room.nav_path(global_position, _room.world_of(c))
			_leg = 0
			_stuck = 0.0
			_state = St.WALKING
			return
	_enter_idle()  # boxed in this tick; pause and try again later

func _walk(delta: float) -> void:
	if _leg >= _path.size():
		_enter_idle()
		return
	var to := _path[_leg]
	var offset := to - global_position
	if offset.length() <= ARRIVE_DIST:
		_leg += 1
		velocity = Vector2.ZERO
		return
	velocity = offset.normalized() * SPEED
	move_and_slide()
	_face(offset)
	if get_slide_collision_count() > 0:
		_stuck += delta
		if _stuck > STUCK_TIME:
			_enter_idle()  # abandon this stroll rather than teleport (it's cosmetic)
	else:
		_stuck = 0.0

# --- presentation ----------------------------------------------------

func _face(v: Vector2) -> void:
	if absf(v.x) > absf(v.y):
		_row = 2 if v.x > 0.0 else 1
	else:
		_row = 0 if v.y >= 0.0 else 3

func _animate() -> void:
	var col := 1
	if velocity.length() > 1.0:
		col = int(_anim_t * ANIM_FPS) % 3
	_sprite.frame = _row * 3 + col
