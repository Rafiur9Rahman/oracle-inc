extends Node
## Headless check: movement / collision / doors / interaction / the ledger
## overlay / rest-advances-time. Mounts the real game_root + oracle shop.
##   godot --headless res://tools/world_smoke.tscn

var _root: Node
var _player: CharacterBody2D
var ok := true

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _fail(msg: String) -> void:
	push_error("world_smoke: " + msg)
	ok = false

func _ready() -> void:
	ContentDB.ensure_loaded()
	GameState.new_game(11)
	_root = load("res://scenes/world/game_root.tscn").instantiate()
	get_tree().root.add_child.call_deferred(_root)
	await _frames(25)

	_player = _root.get_node_or_null("Stage/World/Player")
	if _player == null:
		_fail("player did not mount")
		get_tree().quit(1)
		return
	if ExplorationSystem.current_location != &"oracle_shop":
		_fail("did not start in the oracle shop")

	await _test_collision()
	await _test_lock()
	await _test_ledger()
	await _test_client_arrives()
	await _test_market_round_trip()
	await _test_door_and_rest()

	print("world_smoke: ", "OK" if ok else "FAIL")
	GameState.reset()
	get_tree().quit(0 if ok else 1)

func _test_collision() -> void:
	_player.teleport(Vector2(320, 112), &"right")
	Input.action_press(&"move_right")
	await _frames(120)
	Input.action_release(&"move_right")
	if _player.global_position.x > 340.0:
		_fail("player crossed the east wall (x=%.1f)" % _player.global_position.x)

func _test_lock() -> void:
	_player.teleport(Vector2(160, 120), &"down")
	ExplorationSystem.push_lock(&"test")
	var before := _player.global_position
	Input.action_press(&"move_up")
	await _frames(30)
	Input.action_release(&"move_up")
	if _player.global_position.distance_to(before) > 1.0:
		_fail("player moved while locked")
	ExplorationSystem.force_unlock()
	Input.action_press(&"move_up")
	await _frames(20)
	Input.action_release(&"move_up")
	if _player.global_position.distance_to(before) < 2.0:
		_fail("player did not move after force_unlock")

func _test_ledger() -> void:
	# face the notice board (56,40); probe finds it; interact opens the ledger
	_player.teleport(Vector2(56, 58), &"up")
	await _frames(6)
	var t: Node = _player.current_target()
	if t == null or not t.has_method("interact"):
		_fail("probe did not find the notice board")
		return
	t.interact()
	await _frames(6)
	if not ExplorationSystem.held_tags().has(&"menu"):
		_fail("opening the ledger did not lock movement")
	var overlay := _root.get_node_or_null("LedgerOverlay")
	if overlay == null:
		_fail("ledger overlay not mounted")
		return
	if overlay.get_node("Root/Frame/Column/ContextArea").get_child_count() == 0:
		_fail("ledger opened with no panel")
	overlay.close()
	await _frames(4)
	if ExplorationSystem.is_locked():
		_fail("closing the ledger left movement locked")

func _test_client_arrives() -> void:
	# open the shop; Mara should path in from the door and reach a seat
	var room: Node = _root.get_node("Stage/World").get_child(0)
	GameState.campaign.flags["shop_open"] = true
	NPCScheduleSystem.on_shop_opened(GameState.campaign, room)
	var mara: Node = null
	for child in room.get_children():
		if child.get("client_id") == &"mara_venn":
			mara = child
	if mara == null:
		_fail("Mara did not spawn when the shop opened")
		return
	# real AStar pathing: she should leave the doorway and progress past ENTERING
	var spawn_pos: Vector2 = mara.global_position
	var progressed := false
	for i in 400:
		await get_tree().process_frame
		if mara.state >= 1 and mara.global_position.distance_to(spawn_pos) > 24.0:
			progressed = true
			break
	if not progressed:
		_fail("Mara did not path away from the door (state=%d, moved=%.0f)" % [mara.state, mara.global_position.distance_to(spawn_pos)])
		return

	# player is never blocked by her (mask excludes NPCs)
	_player.teleport(Vector2(60, 100), &"down")
	Input.action_press(&"move_up")
	await _frames(30)
	Input.action_release(&"move_up")
	if _player.global_position.y > 101.0:
		_fail("player could not move near the client")

	# greeting logic: sit her, talk, dismiss -> she heads for the desk
	mara._enter(2)  # WAITING
	mara.interact()
	await _frames(2)
	_root.get_node("Overlays/DialogueBox")._advance()
	await _frames(4)
	if mara.state != 3:  # TO_DESK
		_fail("greeting Mara did not send her to the desk (state=%d)" % mara.state)
	if AppointmentSystem.active_count(GameState.campaign) != 1:
		_fail("greeting Mara did not accept her appointment")

func _test_market_round_trip() -> void:
	# out the shop's street door into the Lantern Market
	_player.teleport(Vector2(168, 214), &"up")
	await _frames(70)
	if ExplorationSystem.current_location != &"lantern_market":
		_fail("shop street door did not lead to the market (loc=%s)" % ExplorationSystem.current_location)
		return

	# the street is walkable — step north off the entrance
	var y0 := _player.global_position.y
	Input.action_press(&"move_up")
	await _frames(30)
	Input.action_release(&"move_up")
	if _player.global_position.y > y0 - 4.0:
		_fail("could not walk north into the market")

	# examine the notice board
	_player.teleport(Vector2(208, 88), &"up")
	await _frames(6)
	var board: Node = _player.current_target()
	if board == null or not board.has_method("interact"):
		_fail("probe did not find the market notice board")
	else:
		board.interact()
		await _frames(4)
		if not ExplorationSystem.held_tags().has(&"dialogue"):
			_fail("reading the notice board did not open a dialogue")
		var box: Node = _root.get_node("Overlays/DialogueBox")
		for i in 8:
			if not ExplorationSystem.held_tags().has(&"dialogue"):
				break
			box._advance()
			await _frames(3)
		if ExplorationSystem.is_locked():
			_fail("dialogue did not release after the notice board")

	# back through the gap to the shop
	_player.teleport(Vector2(200, 232), &"down")
	await _frames(70)
	if ExplorationSystem.current_location != &"oracle_shop":
		_fail("market gap door did not lead back to the shop (loc=%s)" % ExplorationSystem.current_location)

func _test_door_and_rest() -> void:
	# into the back room, rest at the bed, phase advances
	var phase0 := GameState.campaign.phase
	var week0 := GameState.campaign.week
	_player.teleport(Vector2(336, 120), &"right")  # onto the back-room door
	await _frames(70)
	if ExplorationSystem.current_location != &"back_room":
		_fail("back-room door did not transition")
		return
	_player.teleport(Vector2(56, 60), &"up")
	await _frames(6)
	var bed: Node = _player.current_target()
	if bed == null:
		_fail("probe did not find the bed")
		return
	bed.interact()
	await _frames(200)
	var advanced := GameState.campaign.week != week0 or GameState.campaign.phase != phase0
	if not advanced:
		_fail("resting at the bed did not advance the phase")
	if ExplorationSystem.held_tags().has(&"cutscene"):
		_fail("rest left a cutscene lock held")
