extends Node
## Room-only verification run for the opening Oracle shop (M22).
##
##   godot res://tools/room_audit.tscn                 (windowed, writes captures)
##   godot --headless res://tools/room_audit.tscn      (checks only, no captures)
##
## Exits 0 when every check passes, 1 otherwise, so it can gate a room pass the
## way world_smoke gates the whole game.
##
## WHY THIS EXISTS SEPARATELY FROM shot.gd AND world_smoke.gd
##   shot.gd teleports between spots across the whole town to photograph art.
##   world_smoke walks the whole game and is slow to re-run while iterating on
##   one room. This does neither: it starts the player at the room's NORMAL
##   SPAWN and drives the real CharacterBody2D with real input actions, never
##   teleporting during the staged sequence.
##
## That distinction is the point. Teleporting proves a position is legal;
## walking proves it is *reachable*. The M22 desk bug — a 6x3 collision block
## sealing the owner lane that navigation still considered open — is invisible
## to a teleport and obvious to a walk. Every stage below therefore moves along
## a real nav path under real physics, and reports where the body actually got
## stuck if it cannot follow a route the navigation grid calls walkable.

const ROOM := &"oracle_shop"
## Per-waypoint physics budget before a walk is declared stuck. At SPEED 62 and
## 60 ticks/s a 16 px cell takes ~16 frames; 90 is generous without hanging.
const WAYPOINT_FRAMES := 90
## How close to a waypoint counts as arrived.
const ARRIVE_EPSILON := 6.0
## Per-axis alignment tolerance while steering. Must be wider than the ~1.03 px
## the body covers per physics tick (SPEED 62 at 60 Hz) or it oscillates, and
## tight enough to centre in a one-cell corridor with ~3.5 px clearance a side.
const ALIGN_EPSILON := 1.5
## A walk that moves less than this within a stall window is stuck, not slow.
const STUCK_EPSILON := 1.0
## How many physics frames of no progress count as one stall.
const STALL_WINDOW := 12
## How many times to try the other axis before calling the geometry impassable.
## A real player nudges; only a genuinely blocked route survives this many.
const MAX_STALL_NUDGES := 4

var _root: Node
var _player: CharacterBody2D
## Deliberately Node, not Room: the audit reads oracle_shop's own constants
## (ORACLE_DESK_SEAT, DESK_RECT, WAITING_SEAT_RIGHT) off it, which a Room-typed
## reference cannot see. The cost is that calls through it are Variant, so
## results need explicit annotations rather than `:=`.
var _room: Node
var _checks: Array[Dictionary] = []
var _headless := false

func _ready() -> void:
	_headless = DisplayServer.get_name() == "headless"
	get_window().content_scale_factor = 1.0
	ContentDB.ensure_loaded()
	GameState.new_game(11)
	# Closed shop: no client walks in mid-audit and reserves a chair under us.
	GameState.campaign.flags["shop_open"] = false

	_root = load("res://scenes/world/game_root.tscn").instantiate()
	get_tree().root.add_child.call_deferred(_root)
	await _frames(25)

	_player = _root.get_node_or_null("Stage/World/Player")
	_room = _root.get_node("Stage/World").get_child(0)
	if _player == null or _room == null:
		_fail("mount", "player or room did not mount")
		_report()
		return

	await _stage_normal_spawn()
	await _stage_desk_access()
	await _stage_sit_and_stand()
	await _stage_first_chair_collision()
	await _stage_object_audit()
	await _stage_overlays_do_not_collide()

	_report()

# --- stages ---------------------------------------------------------------

func _stage_normal_spawn() -> void:
	_expect("spawn: room is the oracle shop",
		ExplorationSystem.current_location == ROOM,
		"location is %s" % ExplorationSystem.current_location)
	var start: Node2D = _room.spawn(&"start")
	_expect("spawn: the room has a start spawn", start != null, "no 'start' spawn marker")
	if start != null:
		_expect("spawn: player begins on it",
			_player.global_position.distance_to(start.position) < 24.0,
			"player at %s, spawn at %s" % [_player.global_position, start.position])
	_expect("spawn: player is not seated", not _player.is_seated(), "began seated")
	_expect("spawn: movement is free", not ExplorationSystem.is_locked(), "began locked")
	await _capture("01_normal_spawn")

func _stage_desk_access() -> void:
	var seat := _seat_at(_room.ORACLE_DESK_SEAT)
	if seat == null:
		_fail("desk: the owner chair exists", "no Seat at cell %s" % _room.ORACLE_DESK_SEAT)
		return
	# Stand in front of the chair, not on it: the seat now owns a solid base.
	var approach: Vector2 = seat.global_position + seat.exit_offset
	var walk := await _walk_to(approach)
	_expect("desk: walkable from the normal spawn to the owner chair",
		walk["ok"], walk["why"])
	_expect("desk: the route never crossed the tabletop",
		not walk["crossed_desk"],
		"the walk passed through the desk footprint %s" % [_room.DESK_RECT])
	await _capture("02_desk_access")

func _stage_sit_and_stand() -> void:
	var seat := _seat_at(_room.ORACLE_DESK_SEAT)
	if seat == null:
		return
	var target: Node = _player.current_target()
	_expect("desk: the probe finds the owner chair",
		target == seat, "probe found %s" % _describe(target))
	if target == seat:
		_expect("desk: its prompt names the chair",
			seat.get_prompt() == "Sit at your desk",
			"prompt reads '%s'" % seat.get_prompt())

	seat.interact_with(_player)
	await _frames(8)
	_expect("sit: the player is seated", _player.is_seated(), "did not sit")
	# Seating blocks movement inside Player._physics_process rather than by
	# pushing an ExplorationSystem lock, so assert the guarantee (the body does
	# not move) instead of the mechanism (a lock is held).
	var seated_at := _player.global_position
	Input.action_press(&"move_right")
	await _physics(20)
	Input.action_release(&"move_right")
	_expect("sit: the player cannot walk away while seated",
		_player.global_position.distance_to(seated_at) < 0.5,
		"seated player drifted %.1f px" % _player.global_position.distance_to(seated_at))
	await _capture("03_seated_at_desk")

	var before := _player.global_position
	seat.interact_with(_player)
	await _frames(8)
	_expect("stand: the player is standing", not _player.is_seated(), "did not stand")
	_expect("stand: movement is free again",
		not ExplorationSystem.is_locked(), "movement stayed locked after standing")
	_expect("stand: they step clear of the chair",
		_player.global_position.distance_to(before) > 1.0,
		"stood on the exact seated position")
	_expect("stand: the stand cell is walkable",
		_room.is_walkable(_room.cell_of(_player.global_position)),
		"stood into a solid cell %s" % _room.cell_of(_player.global_position))
	await _capture("04_stood_from_desk")

func _stage_first_chair_collision() -> void:
	var seat := _seat_at(_room.WAITING_SEAT_RIGHT)
	if seat == null:
		_fail("chair: the right waiting chair exists", "no Seat at that cell")
		return
	# The seat's solid base is 14x10 inside a 16px cell, so there are ~3px strips
	# at the top and bottom of the row where a 9x6 body legitimately slips past.
	# That is furniture, not a wall, and it is fine — but it means the approach
	# has to be ON the seat's centre line or this stage measures nothing. Place
	# the body there, then walk into the chair under real physics (the same
	# position-then-walk pattern shot.gd uses for the cupboard).
	var stage: Vector2 = Vector2(seat.global_position.x + 36.0, seat.global_position.y)
	_player.teleport(stage, &"left")
	await _physics(6)

	var before := _player.global_position
	Input.action_press(&"move_left")
	for i in 60:
		await get_tree().physics_frame
	Input.action_release(&"move_left")
	await _frames(4)

	var moved := before.x - _player.global_position.x
	_expect("chair: walking into it actually moves the player", moved > 2.0,
		"player did not move west at all (moved %.1f px)" % moved)

	# Assert against the base's own geometry rather than the seat centre, so this
	# stays honest if the base is ever resized.
	var east_edge := seat.global_position.x + _solid_half_width(seat)
	_expect("chair: the player is stopped at the painted base",
		_player.global_position.x > east_edge,
		"player centre reached x=%.1f, past the base's east edge at x=%.1f"
			% [_player.global_position.x, east_edge])
	await _capture("05_first_chair_collision")

## The three questions the tasklist asks of every object in this room:
## can the player reach it, does collision stop at its painted base, and does
## the prompt name the object actually in front of them.
func _stage_object_audit() -> void:
	var start: Node2D = _room.spawn(&"start")
	if start == null:
		return
	var reachable := _reachable_cells(_room.cell_of(start.position))

	for node in _room.get_children():
		if not (node is Interactable or node is Seat):
			continue
		var label := _describe(node)
		var cell: Vector2i = _room.cell_of(node.position)

		var stand := _standable_beside(cell, reachable)
		_expect("object: '%s' is reachable" % label, stand != Vector2i(-1, -1),
			"no reachable cell beside %s" % cell)
		if stand == Vector2i(-1, -1):
			continue

		var prompt: String = node.get_prompt() if node.has_method("get_prompt") else ""
		_expect("object: '%s' has a prompt" % label, not prompt.strip_edges().is_empty(),
			"empty prompt")

		# Face it from the standable cell and confirm the real probe picks THIS
		# object, not a neighbour. A prompt that names the wrong thing is the
		# failure mode the tasklist calls out.
		_player.teleport(_room.world_of(stand), _facing_from(stand, cell))
		await _physics(4)
		await _frames(2)
		var found: Node = _player.current_target()
		_expect("object: '%s' is what the probe names from beside it" % label,
			found == node, "probe named %s instead" % _describe(found))

## The location card and the HUD tracker both live at the top of the screen and
## are both shown on room entry, so they are one careless offset away from
## overlapping. The card is declared after the HUD in Overlays, so when they do
## collide the card wins and clips the tracker chips — which is exactly what it
## did before this check existed (a 4 px overlap at rest, 6.4 px mid-slide).
##
## Measured against the card's WORST case: its rest rect expanded upward by
## SLIDE_OFFSET, because it slides down into place and is briefly higher.
func _stage_overlays_do_not_collide() -> void:
	var hud: Control = _root.find_child("HUD", true, false)
	var banner: Control = _root.find_child("LocationBanner", true, false)
	_expect("overlays: the HUD tracker is present", hud != null, "no HUD node")
	_expect("overlays: the location card is present", banner != null, "no LocationBanner node")
	if hud == null or banner == null:
		return

	banner.show_location("Oracle Inc.")
	# Let the slide finish before measuring, or the rect read is already part way
	# up and expanding it by SLIDE_OFFSET below would double-count the offset.
	# The card holds for over a second after sliding, so it is still fully shown.
	await _frames(40)

	var row: Control = hud.get_node_or_null("Row")
	var tracker: Rect2 = (row if row != null else hud).get_global_rect()

	# Worst case: the card at rest, expanded upward to where its slide starts.
	var card: Rect2 = banner.get_global_rect()
	var slide: Vector2 = banner.SLIDE_OFFSET
	card.position.y += slide.y
	card.size.y += absf(slide.y)

	_expect("overlays: the location card never covers the tracker",
		not tracker.intersects(card),
		"card %s overlaps tracker %s by %s" % [card, tracker, tracker.intersection(card)])
	await _capture("06_location_card_on_entry")

# --- walking --------------------------------------------------------------

## Drive the real body along the navigation route to `target_world`.
## Returns {ok, why, crossed_desk}. Never teleports: if physics cannot follow a
## route navigation calls walkable, that disagreement is the finding.
func _walk_to(target_world: Vector2) -> Dictionary:
	var crossed := false
	var path: PackedVector2Array = _room.nav_path(_player.global_position, target_world)
	if path.is_empty():
		return {"ok": false, "why": "navigation returned no route", "crossed_desk": false}

	for point in path:
		var spent := 0
		var stalls := 0
		var prefer_horizontal := true
		var last := _player.global_position
		while _player.global_position.distance_to(point) > ARRIVE_EPSILON:
			if spent >= WAYPOINT_FRAMES:
				_release_all()
				return {
					"ok": false,
					"why": "could not reach %s from %s within budget"
						% [_room.cell_of(point), _room.cell_of(_player.global_position)],
					"crossed_desk": crossed,
				}
			if spent == 0:
				var d := point - _player.global_position
				prefer_horizontal = absf(d.x) > absf(d.y)
			_press_toward(point, prefer_horizontal)
			await get_tree().physics_frame
			spent += 1
			if _room.DESK_RECT.has_point(_room.cell_of(_player.global_position)):
				crossed = true
			if spent % STALL_WINDOW == 0:
				if _player.global_position.distance_to(last) < STUCK_EPSILON:
					# Pressed into a wall with no slide component. A player would
					# try the other direction; give it the same chance before
					# calling the geometry impassable.
					stalls += 1
					prefer_horizontal = not prefer_horizontal
					if stalls > MAX_STALL_NUDGES:
						_release_all()
						return {
							"ok": false,
							"why": "body wedged at %s after %d direction changes (navigation says the route is open)"
								% [_room.cell_of(_player.global_position), stalls],
							"crossed_desk": crossed,
						}
				last = _player.global_position
	_release_all()
	return {"ok": true, "why": "", "crossed_desk": crossed}

## Steer one axis at a time, resolving it to within ALIGN_EPSILON before
## starting the other.
##
## Precision matters more than it looks. The shop's owner-desk route threads a
## one-cell corridor at x=7 (the west fixture ends at x=6, the desk starts at
## x=8). The player body is 9 px wide in a 16 px cell, so there is only ~3.5 px
## of clearance per side: a loose deadzone enters the corridor off-centre and
## jams on the corner of geometry a human walks through easily. Pressing both
## axes at once has the same problem from the other direction — there is no
## slide component to carry the body past a corner it is driving into.
##
## So: align fully on one axis, then travel on the other. The caller flips which
## axis leads when progress stalls, which is what a player does when they clip a
## doorframe.
func _press_toward(point: Vector2, prefer_horizontal: bool) -> void:
	var d := point - _player.global_position
	var need_x := absf(d.x) > ALIGN_EPSILON
	var need_y := absf(d.y) > ALIGN_EPSILON
	var horizontal := prefer_horizontal if need_x and need_y else need_x
	_set_action(&"move_left", horizontal and d.x < -ALIGN_EPSILON)
	_set_action(&"move_right", horizontal and d.x > ALIGN_EPSILON)
	_set_action(&"move_up", not horizontal and d.y < -ALIGN_EPSILON)
	_set_action(&"move_down", not horizontal and d.y > ALIGN_EPSILON)

func _set_action(action: StringName, pressed: bool) -> void:
	if pressed:
		Input.action_press(action)
	else:
		Input.action_release(action)

func _release_all() -> void:
	for a in [&"move_left", &"move_right", &"move_up", &"move_down"]:
		Input.action_release(a)

# --- helpers --------------------------------------------------------------

## Half-width of a seat's player-blocking base, read from the node so the check
## cannot drift from the scene.
func _solid_half_width(seat: Seat) -> float:
	var shape := seat.get_node_or_null("Solid/Shape") as CollisionShape2D
	if shape == null or shape.shape == null:
		return 0.0
	return (shape.shape as RectangleShape2D).size.x * 0.5

func _seat_at(cell: Vector2i) -> Seat:
	for node in _room.get_children():
		if node is Seat and _room.cell_of(node.position) == cell:
			return node
	return null

func _describe(node: Node) -> String:
	if node == null:
		return "nothing"
	if node.has_method("get_prompt"):
		return str(node.get_prompt())
	return node.name

func _facing_from(from_cell: Vector2i, to_cell: Vector2i) -> StringName:
	var d := to_cell - from_cell
	if absi(d.x) > absi(d.y):
		return &"right" if d.x > 0 else &"left"
	return &"down" if d.y > 0 else &"up"

func _standable_beside(cell: Vector2i, reachable: Dictionary) -> Vector2i:
	if reachable.has(cell):
		return cell
	for step: Vector2i in [Vector2i.DOWN, Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT]:
		if reachable.has(cell + step):
			return cell + step
	return Vector2i(-1, -1)

func _reachable_cells(from_cell: Vector2i) -> Dictionary:
	var seen := {}
	if not _room.is_walkable(from_cell):
		return seen
	seen[from_cell] = true
	var queue: Array[Vector2i] = [from_cell]
	var steps: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		for step: Vector2i in steps:
			var n := c + step
			if seen.has(n) or not _room.is_walkable(n):
				continue
			seen[n] = true
			queue.append(n)
	return seen

func _expect(name: String, ok: bool, why: String) -> void:
	_checks.append({"name": name, "ok": ok, "why": "" if ok else why})

func _fail(name: String, why: String) -> void:
	_checks.append({"name": name, "ok": false, "why": why})

func _capture(tag: String) -> void:
	if _headless:
		return
	await _frames(2)
	var img: Image = get_tree().root.get_viewport().get_texture().get_image()
	img.save_png("user://room_audit_%s.png" % tag)

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _physics(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _report() -> void:
	var failed := 0
	print("\nORACLE SHOP — room audit")
	print("(%s)\n" % ("headless, checks only" if _headless else "windowed, captures written to user://"))
	for c in _checks:
		if c["ok"]:
			print("  PASS  %s" % c["name"])
		else:
			failed += 1
			print("  FAIL  %s\n          %s" % [c["name"], c["why"]])
	print("\n%d checks, %d failed" % [_checks.size(), failed])
	if not _headless:
		print("captures: %s/room_audit_*.png" % OS.get_user_data_dir())
	GameState.reset()
	get_tree().quit(0 if failed == 0 else 1)
