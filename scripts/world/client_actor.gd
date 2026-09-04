class_name ClientActor
extends CharacterBody2D
## A client, physically present in the shop. Walks the AStarGrid2D path for its
## current sub-target and runs the lifecycle FSM. Collides with walls only
## (layer 16, mask 1) so it can never permanently block the player.

const SPEED := 58.0
const STANDING_SPRITE_POSITION := Vector2(0, -15)
const SEATED_SPRITE_POSITION := Vector2(0, -11)

## Per-client walk sheets (3-col x 4-row: down, left, right, up).
const SHEETS := {
	&"mara_venn": "res://art/characters/mara_sheet.png",
	&"elian_rook": "res://art/characters/rook_sheet.png",
	&"sister_calyx": "res://art/characters/calyx_sheet.png",
}

enum St { ENTERING, TO_WAIT, WAITING, TO_DESK, CONSULTING, REACTING, LEAVING, DONE }
const NAMES := ["ENTERING", "TO_WAIT", "WAITING", "TO_DESK", "CONSULTING", "REACTING", "LEAVING", "DONE"]

var client_id: StringName = &""
var state: int = St.ENTERING

var _room: Room
var _path: PackedVector2Array = PackedVector2Array()
var _leg := 0
var _seat := Vector2i(-1, -1)
var _cell := Vector2i(-999, -999)
var _stuck := 0.0
var _timer := 0.0
var _greeted := false

@onready var _sprite: Sprite2D = $Sprite2D

func setup(room: Room, cid: StringName, start_state: int = St.ENTERING, seat: Vector2i = Vector2i(-1, -1)) -> void:
	_room = room
	client_id = cid
	_seat = seat
	var cd := ContentDB.client(cid)
	var sheet: String = SHEETS.get(cid, "")
	if sheet != "" and ResourceLoader.exists(sheet):
		_sprite.texture = load(sheet)
		_sprite.self_modulate = Color.WHITE
	elif cd != null:
		# no bespoke art yet: tint the default sheet so clients stay distinct
		_sprite.self_modulate = Color.from_hsv(float(absi(hash(cd.display_name)) % 360) / 360.0, 0.35, 1.0)
	if start_state in [St.WAITING, St.TO_DESK] and _seat.x >= 0:
		global_position = _room.world_of(_seat)
		_room.claim_seat(_seat)
	elif start_state in [St.CONSULTING, St.REACTING, St.LEAVING]:
		global_position = _room.desk_world()
	else:
		global_position = _room.entrance_world() + Vector2(0, 12)
	_enter(start_state)

func _ready() -> void:
	EventBus.prophecy_sealed.connect(_on_sealed)
	EventBus.dialogue_dismissed.connect(_on_dialogue_dismissed)

# --- interaction (via the TalkZone child on layer 4) ------------------

func get_prompt() -> String:
	if state == St.WAITING:
		var cd := ContentDB.client(client_id)
		return "Speak to %s" % (cd.display_name if cd != null else client_id)
	return ""

func interact() -> void:
	if state != St.WAITING or _greeted:
		return
	var cd := ContentDB.client(client_id)
	var c := GameState.campaign
	var status := _appointment_status()
	if status != &"accepted" and not AppointmentSystem.can_accept(c):
		EventBus.dialogue_requested.emit(
			PackedStringArray(["You're with someone. I can wait — I've flour on my hands anyway."]),
			cd.display_name)
		return
	if status != &"accepted":
		AppointmentSystem.accept(c, client_id)
	_greeted = true
	EventBus.dialogue_requested.emit(PackedStringArray([_greeting(cd)]), cd.display_name)

# --- FSM -------------------------------------------------------------

func _enter(s: int) -> void:
	state = s
	_timer = 0.0
	match s:
		St.ENTERING:
			EventBus.client_arrived.emit(client_id)
			AudioManager.play(&"doorbell")
			_go(_room.entrance_world())
		St.TO_WAIT:
			if _seat.x < 0:
				_seat = _room.take_seat()
			_go(_room.world_of(_seat) if _seat.x >= 0 else _room.entrance_world())
		St.WAITING:
			_path = PackedVector2Array()
			velocity = Vector2.ZERO
			_set_seated_pose(true)
			_face_name(_room.seat_facing(_seat))
		St.TO_DESK:
			_room.release_seat(_seat)
			_set_seated_pose(false)
			_go(_room.desk_world())
		St.CONSULTING:
			_path = PackedVector2Array()
			velocity = Vector2.ZERO
			_set_seated_pose(true)
			_face_name(&"up")
			EventBus.build_prophecy_requested.emit(client_id)
		St.REACTING:
			_path = PackedVector2Array()
			velocity = Vector2.ZERO
		St.LEAVING:
			_room.release_seat(_seat)
			_set_seated_pose(false)
			_go(_room.exit_world())
		St.DONE:
			EventBus.client_departed.emit(client_id)
			_persist()
			queue_free()
			return
	EventBus.client_state_changed.emit(client_id, StringName(NAMES[s]))
	_persist()

func _physics_process(delta: float) -> void:
	_timer += delta
	match state:
		St.ENTERING, St.TO_WAIT, St.TO_DESK, St.LEAVING:
			_walk(delta)
		St.REACTING:
			if _timer > 1.6:
				_enter(St.LEAVING)
	_update_temp_solid()
	_animate(delta)

func _walk(delta: float) -> void:
	if _leg >= _path.size():
		_on_arrived()
		return
	var to := _path[_leg]
	var delta_v := to - global_position
	if delta_v.length() <= 2.0:
		_leg += 1
		velocity = Vector2.ZERO
		return
	velocity = delta_v.normalized() * SPEED
	move_and_slide()
	_face_dir(delta_v)
	if get_slide_collision_count() > 0:
		_stuck += delta
		if _stuck > 1.3:
			global_position = to
			_stuck = 0.0
	else:
		_stuck = 0.0

func _on_arrived() -> void:
	match state:
		St.ENTERING: _enter(St.TO_WAIT)
		St.TO_WAIT: _enter(St.WAITING)
		St.TO_DESK: _enter(St.CONSULTING)
		St.LEAVING: _enter(St.DONE)

func _on_dialogue_dismissed() -> void:
	if _greeted and state == St.WAITING:
		_greeted = false
		_enter(St.TO_DESK)

func _on_sealed(prophecy_id: StringName) -> void:
	if state != St.CONSULTING:
		return
	var appt := _appointment()
	if appt != null and appt.prophecy_id == prophecy_id:
		var q: Dictionary = _prophecy(prophecy_id).qualities
		var believes := float(q.get("plausibility", 0.5)) >= 0.45
		var cd := ContentDB.client(client_id)
		EventBus.dialogue_requested.emit(PackedStringArray([
			"A good omen. I'll not forget this." if believes
			else "…if you say so, oracle. I'll hope you're right."
		]), cd.display_name)
		_enter(St.REACTING)

# --- helpers -------------------------------------------------------------

func _go(target_world: Vector2) -> void:
	_path = _room.nav_path(global_position, target_world)
	_leg = 0
	_stuck = 0.0

func _update_temp_solid() -> void:
	var here := _room.cell_of(global_position)
	if here == _cell:
		return
	if _cell.x > -900:
		_room.set_temp_solid(_cell, false)
	_cell = here
	if state == St.WAITING or state == St.CONSULTING or state == St.REACTING:
		_room.set_temp_solid(_cell, true)

func _face_dir(v: Vector2) -> void:
	if absf(v.x) > absf(v.y):
		_face_name(&"right" if v.x > 0.0 else &"left")
	else:
		_face_name(&"down" if v.y >= 0.0 else &"up")

func _face_name(direction: StringName) -> void:
	var rows := {&"down": 0, &"left": 1, &"right": 2, &"up": 3}
	_sprite.set_meta(&"row", int(rows.get(direction, 0)))

func _set_seated_pose(seated: bool) -> void:
	_sprite.position = SEATED_SPRITE_POSITION if seated else STANDING_SPRITE_POSITION

func _animate(_delta: float) -> void:
	var row: int = _sprite.get_meta(&"row", 0)
	var col := 1
	if velocity.length() > 1.0:
		col = int(_timer * 8.0) % 3
	_sprite.frame = row * 3 + col

func _greeting(cd: ClientDef) -> String:
	return "%s. Thank you for seeing me — I've the magistrate on my mind and no one else to ask." % (
		"Oracle" if cd == null else "Oracle")

func _appointment() -> Appointment:
	for a: Appointment in GameState.campaign.appointments:
		if a.client_id == client_id and a.status in [&"accepted", &"fulfilled"]:
			return a
	return null

func _appointment_status() -> StringName:
	for a: Appointment in GameState.campaign.appointments:
		if a.client_id == client_id:
			return a.status
	return &""

func _prophecy(pid: StringName) -> ProphecyInstance:
	for p: ProphecyInstance in GameState.campaign.prophecies:
		if p.id == pid:
			return p
	return null

func _persist() -> void:
	var npcs: Dictionary = GameState.campaign.flags.get("npcs", {})
	if state == St.DONE:
		npcs.erase(String(client_id))
	else:
		npcs[String(client_id)] = {
			"fsm": NAMES[state], "seat_x": _seat.x, "seat_y": _seat.y,
		}
	GameState.campaign.flags["npcs"] = npcs

static func state_from_name(n: String) -> int:
	var i := NAMES.find(n)
	return i if i >= 0 else St.ENTERING
