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

func _physics_frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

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
	_check_location_presentation(&"oracle_shop", false)

	_test_shop_art_chunk()
	await _test_collision()
	await _test_right_storage_interactions()
	await _test_player_seat()
	await _test_lock()
	await _test_ledger()
	await _test_client_arrives()
	await _test_market_round_trip()
	await _test_town_route()
	await _test_market_ambient()
	await _test_informant()
	await _test_field_site()
	await _test_town_rite()
	await _test_door_and_rest()

	print("world_smoke: ", "OK" if ok else "FAIL")
	GameState.reset()
	get_tree().quit(0 if ok else 1)

func _test_shop_art_chunk() -> void:
	var room: Node = _root.get_node("Stage/World").get_child(0)
	_check_room_art_chunk(
		room,
		&"ShopFloorChunk01",
		Vector2(16, 64),
		Vector2i(320, 144),
		[&"Floorboards", &"Runner"],
	)
	_check_room_art_chunk(
		room,
		&"CupboardChunk01",
		Vector2(16, 0),
		Vector2i(80, 96),
		[&"Body", &"Foreground", &"LocalLight"],
	)
	_check_room_art_chunk(
		room,
		&"WindowBaysChunk01",
		Vector2(80, -32),
		Vector2i(160, 96),
		[&"RearWall", &"WindowBody", &"CurtainForeground", &"RainLight"],
	)
	_check_room_art_chunk(
		room,
		&"NoticeDoorStorageChunk01",
		Vector2(208, 0),
		Vector2i(128, 96),
		[&"DoorwayShadow", &"Body", &"Foreground", &"LocalLight"],
	)
	_check_room_art_chunk(
		room,
		&"ConsultationDeskChunk01",
		Vector2(112, 48),
		Vector2i(128, 96),
		[&"Body", &"Foreground", &"LocalLight"],
		[&"Foreground", &"LocalLight"],
	)
	_check_room_art_chunk(
		room,
		&"OracleDeskChairChunk01",
		Vector2(152, 40),
		Vector2i(32, 48),
		[&"Body", &"Foreground"],
		[&"Foreground"],
	)
	_check_room_art_chunk(
		room,
		&"WaitingNookChunk01",
		Vector2(16, 80),
		Vector2i(112, 112),
		[&"Ground", &"Body", &"Foreground", &"LocalLight"],
		[&"Foreground", &"LocalLight"],
	)
	_check_room_art_chunk(
		room,
		&"RightStorageChunk01",
		Vector2(288, 64),
		Vector2i(64, 128),
		[&"Ground", &"Body", &"Foreground", &"LocalLight"],
		[&"Foreground", &"LocalLight"],
	)
	_check_room_art_chunk(
		room,
		&"ShopFinishChunk01",
		Vector2.ZERO,
		Vector2i(352, 224),
		[&"EdgeShade", &"AmbientLight"],
		[&"AmbientLight"],
	)
	if room.call(&"back_room_door_world") != Vector2(280, 72):
		_fail("shop back-room door moved away from the painted doorway")
	if room.call(&"evidence_interaction_world") != Vector2(312, 104):
		_fail("shop evidence probe moved away from its painted drawer")
	if room.call(&"coin_box_interaction_world") != Vector2(296, 168):
		_fail("shop coin-box probe moved away from its reachable front edge")
	if room.call(&"oracle_desk_seat_world") != Vector2(168, 72):
		_fail("Oracle desk chair moved away from the painted owner position")

func _check_room_art_chunk(
		room: Node,
	chunk_name: StringName,
	expected_position: Vector2,
	expected_size: Vector2i,
	layer_names: Array,
	actor_foreground_layers: Array = []) -> void:
	var chunk := room.get_node_or_null(NodePath(chunk_name)) as Node2D
	if chunk == null:
		_fail("room art chunk %s was not mounted" % chunk_name)
		return
	if chunk.position != expected_position:
		_fail("room art chunk %s is off its authored grid position" % chunk_name)

	for layer_name: StringName in layer_names:
		var layer := chunk.get_node_or_null(NodePath(layer_name)) as Sprite2D
		if layer == null or layer.texture == null:
			_fail("room art chunk %s is missing its %s layer" % [chunk_name, layer_name])
			continue
		if Vector2i(layer.texture.get_width(), layer.texture.get_height()) != expected_size:
			_fail("room art chunk %s has a mis-sized %s layer" % [chunk_name, layer_name])
		if layer.texture_filter != CanvasItem.TEXTURE_FILTER_NEAREST:
			_fail("room art chunk %s has a filtered %s layer" % [chunk_name, layer_name])
		if layer_name in actor_foreground_layers:
			if layer.z_index <= 0:
				_fail("room art chunk %s has a %s layer below actors" % [chunk_name, layer_name])
		elif layer.z_index >= 0:
			_fail("room art chunk %s has a %s layer that can cover actors" % [chunk_name, layer_name])

func _test_collision() -> void:
	_player.teleport(Vector2(320, 112), &"right")
	Input.action_press(&"move_right")
	await _frames(120)
	Input.action_release(&"move_right")
	if _player.global_position.x > 340.0:
		_fail("player crossed the east wall (x=%.1f)" % _player.global_position.x)
	_player.teleport(Vector2(104, 96), &"up")
	Input.action_press(&"move_up")
	await _frames(90)
	Input.action_release(&"move_up")
	if _player.global_position.y < 100.0:
		_fail("player entered the painted north-wall cupboard (y=%.1f)" % _player.global_position.y)

func _test_right_storage_interactions() -> void:
	_player.teleport(Vector2(298, 104), &"right")
	await _frames(6)
	var evidence_target: Node = _player.current_target()
	if evidence_target == null or evidence_target.get_prompt() != "Check the evidence drawer":
		_fail("player could not reach the painted evidence drawer")

	_player.teleport(Vector2(296, 186), &"up")
	await _frames(6)
	var coin_target: Node = _player.current_target()
	if coin_target == null or coin_target.get_prompt() != "Open the coin box":
		_fail("player could not reach the painted coin box")

func _test_player_seat() -> void:
	var room: Node = _root.get_node("Stage/World").get_child(0)
	var seats: Array = room.get_children().filter(func(n: Node) -> bool: return n is Seat)
	if seats.size() != 3:
		_fail("shop did not expose two waiting chairs and the Oracle desk chair")
		return
	var waiting: Array = seats.filter(func(seat: Seat) -> bool:
		return seat.seat_cell in [Vector2i(3, 7), Vector2i(5, 7)])
	if waiting.size() != 2:
		_fail("waiting-chair interactions are not centered on the painted seats")
		return
	var seat := waiting[0] as Seat
	_player.teleport(seat.global_position + seat.exit_offset, &"up")
	await _frames(6)
	var target: Node = _player.current_target()
	if target != seat:
		_fail("facing a waiting chair did not expose its interaction")
		return
	seat.interact_with(_player)
	if not _player.is_seated() or not seat.is_occupied():
		_fail("chair interaction did not seat and claim the player")
		return
	var seated_position := _player.global_position
	Input.action_press(&"move_right")
	await _frames(20)
	Input.action_release(&"move_right")
	if _player.global_position.distance_to(seated_position) > 0.1:
		_fail("player moved while seated")
	seat.interact_with(_player)
	if _player.is_seated() or seat.is_occupied():
		_fail("second chair interaction did not stand and release the player")

	# Use normal movement against the first visible waiting chair. Its AStar cell
	# deliberately remains open for occupants, so only the player-only seat body
	# can stop this approach from the south.
	_player.teleport(Vector2(56, 150), &"up")
	Input.action_press(&"move_up")
	await _physics_frames(45)
	Input.action_release(&"move_up")
	if _player.global_position.y < 130.0:
		_fail("player walked through the first waiting chair (y=%.1f)"
			% _player.global_position.y)

	# The beginning room now has an owner-side chair and a real route behind the
	# desk, matching the concept instead of treating that space as a wall.
	var owner := room.get_node_or_null(^"OracleDeskSeat") as Seat
	if owner == null:
		_fail("Oracle desk chair interaction did not mount")
		return
	var route: PackedVector2Array = room.nav_path(room.call(&"entrance_world"), owner.global_position)
	if route.is_empty() or route[-1] != owner.global_position:
		_fail("the Oracle desk chair is not reachable from the entrance")
	_player.teleport(owner.global_position + owner.exit_offset, &"right")
	await _frames(6)
	if _player.current_target() != owner or owner.get_prompt() != "Sit at your desk":
		_fail("facing the Oracle desk chair did not expose its prompt")
		return
	owner.interact_with(_player)
	if not _player.is_seated() or _player.global_position != owner.global_position:
		_fail("Oracle could not sit in the owner-side desk chair")
		return
	owner.interact_with(_player)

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
	# Face the real ledger on the consultation desk. Greybox-era interaction
	# points over the north-wall cupboard are deliberately no longer used.
	var room: Node = _root.get_node("Stage/World").get_child(0)
	var ledger_pos: Vector2 = room.call(&"ledger_interaction_world")
	_player.teleport(ledger_pos + Vector2(0, 18), &"up")
	await _frames(6)
	var t: Node = _player.current_target()
	if t == null or not t.has_method("interact"):
		_fail("probe did not find the consultation-desk ledger")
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

	# Let her reach the authored chair before testing the player's NPC mask. The
	# old probe started inside the newly-corrected cupboard footprint, so it was
	# measuring the wall rather than whether Mara blocked the player.
	for i in 600:
		if mara.state == 2:  # WAITING
			break
		await get_tree().process_frame
	if mara.state != 2:
		_fail("Mara did not reach a waiting chair (state=%d)" % mara.state)
		return

	# Player is never blocked by her (mask excludes NPCs). Use the open aisle so
	# the waiting-area tea table cannot be mistaken for an NPC collision.
	var client_pos := Vector2(112, 136)
	mara.global_position = client_pos
	_player.teleport(client_pos + Vector2(0, 28), &"up")
	Input.action_press(&"move_up")
	await _physics_frames(45)
	Input.action_release(&"move_up")
	if _player.global_position.y >= client_pos.y - 8.0:
		_fail("player could not pass the client (start_y=%.1f, client_y=%.1f, end_y=%.1f)" % [client_pos.y + 28.0, client_pos.y, _player.global_position.y])

	# greeting logic: sit her, talk, dismiss -> she heads for the desk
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
	_player.teleport(Vector2(168, 194), &"down")
	await _frames(6)
	var exit_target: Node = _player.current_target()
	if exit_target == null or not (exit_target is Door):
		_fail("approaching the street door did not expose its travel prompt")
	elif exit_target.get_prompt() != "Travel to Market Street":
		_fail("street-door prompt did not name Market Street")
	_player.teleport(Vector2(168, 214), &"up")
	await _frames(70)
	if ExplorationSystem.current_location != &"lantern_market":
		_fail("shop street door did not lead to the market (loc=%s)" % ExplorationSystem.current_location)
		return

	# The shop now opens from a northern frontage: step south into the street.
	var y0 := _player.global_position.y
	Input.action_press(&"move_down")
	await _frames(30)
	Input.action_release(&"move_down")
	if _player.global_position.y < y0 + 4.0:
		_fail("could not walk south into the market")

	# examine the notice board
	var market: Node = _root.get_node("Stage/World").get_child(0)
	_check_room_art_chunk(
		market,
		&"StreetShopfrontsChunk01",
		Vector2.ZERO,
		Vector2i(480, 112),
		[&"RearWall", &"FacadeBody", &"AwningForeground", &"LocalLight"],
		[&"AwningForeground", &"LocalLight"],
	)
	if market.call(&"shop_door_world") != Vector2(200, 104):
		_fail("market shop door moved away from the painted Oracle threshold")

	# The generated frontage must behave like the painted building: every cell
	# is solid except the Oracle threshold.
	_player.teleport(Vector2(160, 124), &"up")
	Input.action_press(&"move_up")
	await _physics_frames(45)
	Input.action_release(&"move_up")
	if _player.global_position.y < 116.0:
		_fail("player entered the painted Market Street facade (y=%.1f)" % _player.global_position.y)

	# The right-hand bread display is both legible art and a reachable prompt.
	_player.teleport(Vector2(384, 122), &"up")
	await _physics_frames(8)
	var bakery: Node = _player.current_target()
	if bakery == null or bakery.get_prompt() != "Look through the bakery window":
		_fail("player could not examine the painted bakery window")

	var board_pos: Vector2 = market.call(&"notice_board_world")
	_player.teleport(board_pos + Vector2(0, -18), &"down")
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

	# Back through the Oracle's street-facing door.
	_player.teleport(market.call(&"shop_door_world"), &"up")
	await _frames(70)
	if ExplorationSystem.current_location != &"oracle_shop":
		_fail("market shop door did not lead back to the shop (loc=%s)" % ExplorationSystem.current_location)

func _test_town_route() -> void:
	# Shop -> Market Street -> Central Square -> Civic/Temple Quarter and back.
	_player.teleport(Vector2(168, 214), &"up")
	await _frames(70)
	if ExplorationSystem.current_location != &"lantern_market":
		_fail("could not reach Market Street for the town-route check")
		return
	_check_location_presentation(&"lantern_market", true)
	var market: Node = _root.get_node("Stage/World").get_child(0)
	_player.teleport(market.call(&"square_exit_world"), &"right")
	await _frames(70)
	if ExplorationSystem.current_location != &"central_square":
		_fail("Market Street did not lead to the central square")
		return
	_check_location_presentation(&"central_square", true)

	var square: Node = _root.get_node("Stage/World").get_child(0)
	var square_crowd: Array = square.get_children().filter(func(n: Node) -> bool: return n is AmbientNpc)
	if square_crowd.size() != 4:
		_fail("central square did not spawn 4 ambient NPCs (got %d)" % square_crowd.size())
	_player.teleport(square.call(&"quarter_exit_world"), &"up")
	await _frames(70)
	if ExplorationSystem.current_location != &"civic_temple_quarter":
		_fail("central square did not lead to the civic/temple quarter")
		return
	_check_location_presentation(&"civic_temple_quarter", true)

	var quarter: Node = _root.get_node("Stage/World").get_child(0)
	var quarter_crowd: Array = quarter.get_children().filter(func(n: Node) -> bool: return n is AmbientNpc)
	if quarter_crowd.size() != 3:
		_fail("civic/temple quarter did not spawn 3 ambient NPCs (got %d)" % quarter_crowd.size())
	_player.teleport(quarter.call(&"square_exit_world"), &"down")
	await _frames(70)
	if ExplorationSystem.current_location != &"central_square":
		_fail("civic/temple quarter did not return to the central square")
		return

	square = _root.get_node("Stage/World").get_child(0)
	_player.teleport(square.call(&"market_exit_world"), &"left")
	await _frames(70)
	if ExplorationSystem.current_location != &"lantern_market":
		_fail("central square did not return to Market Street")
		return
	market = _root.get_node("Stage/World").get_child(0)
	_player.teleport(market.call(&"shop_door_world"), &"up")
	await _frames(70)
	if ExplorationSystem.current_location != &"oracle_shop":
		_fail("the complete town route did not return to the shop")

func _check_location_presentation(location_id: StringName, expect_atmosphere: bool) -> void:
	var banner := _root.get_node_or_null("Overlays/LocationBanner")
	if banner == null:
		_fail("location banner is not mounted")
	elif banner.last_location != Room.display_name_for(location_id):
		_fail("location banner did not update for %s" % location_id)
	var room: Node = _root.get_node("Stage/World").get_child(0)
	var atmosphere := room.get_node_or_null("TownAtmosphere")
	if expect_atmosphere and atmosphere == null:
		_fail("%s has no town atmosphere" % location_id)
	elif not expect_atmosphere and atmosphere != null:
		_fail("interior %s should not have outdoor atmosphere" % location_id)

func _test_market_ambient() -> void:
	# M15a: the Lantern Market is populated with strolling ambient NPCs that keep
	# to the walkable street and never wall off the player.
	_player.teleport(Vector2(168, 214), &"up")
	await _frames(70)
	if ExplorationSystem.current_location != &"lantern_market":
		_fail("could not reach the market for the ambient-NPC check")
		return
	var market: Node = _root.get_node("Stage/World").get_child(0)
	var crowd: Array = market.get_children().filter(func(n: Node) -> bool: return n is AmbientNpc)
	if crowd.size() != 3:
		_fail("market did not spawn 3 ambient NPCs (got %d)" % crowd.size())
		return
	for step in 180:
		await get_tree().process_frame
		for n: Node2D in crowd:
			if not market.is_walkable(market.cell_of(n.global_position)):
				_fail("ambient NPC left the walkable street at %s" % market.cell_of(n.global_position))
				return
	# the player can still push through where an NPC stands (NPCs are on layer 16)
	var npc: Node2D = crowd[0]
	_player.teleport(npc.global_position + Vector2(0, 10), &"up")
	var y0 := _player.global_position.y
	Input.action_press(&"move_up")
	await _frames(40)
	Input.action_release(&"move_up")
	if _player.global_position.y > y0 - 4.0:
		_fail("an ambient NPC blocked the player")
	# Leave via the Oracle's street-facing door so the next test starts inside.
	_player.teleport(market.call(&"shop_door_world"), &"up")
	await _frames(70)

func _test_informant() -> void:
	# M15b: into the market, seal a prophecy, buy its dossier from the informant.
	_player.teleport(Vector2(168, 214), &"up")
	await _frames(70)
	if ExplorationSystem.current_location != &"lantern_market":
		_fail("could not reach the market for the informant check")
		return
	var market: Node = _root.get_node("Stage/World").get_child(0)
	var informant: Node = null
	for ch in market.get_children():
		if ch is Informant:
			informant = ch
	if informant == null:
		_fail("the informant did not spawn in the market")
		return

	# something to buy intel about
	GameState.campaign.company.coin = 50
	var tmpl: StringName = ProphecyBuilder.templates_for(&"mara_venn")[0]
	var draft := ProphecyBuilder.new_draft(tmpl, &"mara_venn", GameState.campaign.week)
	draft.deadline_id = ContentDB.template(tmpl).permitted_deadlines[0]
	draft.confidence_id = &"omen"
	ProphecyBuilder.seal(GameState.campaign, draft)
	var pid: StringName = GameState.campaign.prophecies[-1].id

	_player.teleport(informant.global_position + Vector2(0, 12), &"up")
	await _frames(6)
	var t: Node = _player.current_target()
	if t == null or not t.has_method("interact"):
		_fail("probe did not find the informant")
		return
	t.interact()
	await _frames(6)
	if not ExplorationSystem.held_tags().has(&"menu"):
		_fail("talking to the informant did not lock movement")
	var panel := _root.get_node_or_null("InformantPanel")
	if panel == null:
		_fail("informant panel not mounted")
		return
	var buys: Array = panel.find_children("", "Button", true, false).filter(
		func(b: Button) -> bool: return b.text.begins_with("Buy"))
	if buys.is_empty():
		_fail("informant panel offered no dossier to buy")
	else:
		buys[0].pressed.emit()
		await _frames(4)
		if not InformantSystem.has_dossier(GameState.campaign, pid):
			_fail("buying from the informant did not record the dossier")
	panel.close()
	await _frames(4)
	if ExplorationSystem.is_locked():
		_fail("closing the informant panel left movement locked")
	_player.teleport(market.call(&"shop_door_world"), &"up")
	await _frames(70)

func _test_door_and_rest() -> void:
	# into the back room, rest at the bed, phase advances
	var phase0 := GameState.campaign.phase
	var week0 := GameState.campaign.week
	var shop: Node = _root.get_node("Stage/World").get_child(0)
	_player.teleport(shop.call(&"back_room_door_world"), &"up")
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

func _test_field_site() -> void:
	# M20: walk to the civic quarter's permit office and run bribe_official in
	# person. Proves the site is reachable, the probe finds it, the panel does
	# real work through OperationSystem, and the in-person discount is recorded.
	_player.teleport(Vector2(168, 214), &"up")
	await _frames(70)
	if ExplorationSystem.current_location != &"lantern_market":
		_fail("could not reach Market Street for the field-site check")
		return
	var market: Node = _root.get_node("Stage/World").get_child(0)
	# The morning market is open at phase 0, so its prompt carries no "(closed)".
	_player.teleport(market.call(&"market_stalls_world") + Vector2(0, -16), &"down")
	await _frames(6)
	var stalls: Node = _player.current_target()
	if stalls == null or not (stalls is FieldSite):
		_fail("probe did not find the market stalls field site")
	elif stalls.get_prompt() != "Ask around the stalls":
		_fail("market stalls prompt read '%s'" % stalls.get_prompt())

	_player.teleport(market.call(&"square_exit_world"), &"right")
	await _frames(70)
	var square: Node = _root.get_node("Stage/World").get_child(0)
	# The square board wants an evening crowd, so at phase 0 it must read as shut
	# and refuse to offer any work. This is the guard on the hours design.
	_player.teleport(square.call(&"notice_board_world") + Vector2(0, -16), &"down")
	await _frames(6)
	var board: Node = _player.current_target()
	if board == null or not (board is FieldSite):
		_fail("probe did not find the square notice board field site")
	else:
		if not board.get_prompt().ends_with("(closed)"):
			_fail("a shut notice board should say so in its prompt, read '%s'"
				% board.get_prompt())
		board.interact()
		await _frames(8)
		var shut_panel := _root.get_node_or_null("FieldSitePanel")
		if shut_panel == null:
			_fail("closed field site did not open its panel")
		else:
			var offers: Array = shut_panel.find_children("", "Button", true, false).filter(
				func(b: Button) -> bool: return b.text == "Pin it up")
			if not offers.is_empty():
				_fail("a closed field site must offer no work")
			shut_panel.close()
			await _frames(4)

	_player.teleport(square.call(&"quarter_exit_world"), &"up")
	await _frames(70)
	if ExplorationSystem.current_location != &"civic_temple_quarter":
		_fail("could not reach the civic/temple quarter for the field-site check")
		return

	var quarter: Node = _root.get_node("Stage/World").get_child(0)
	var site: Node = null
	for ch in quarter.get_children():
		if ch is FieldSite:
			site = ch
	if site == null:
		_fail("the permit office field site did not spawn in the civic/temple quarter")
		return
	if site.site_id != &"permit_office":
		_fail("civic quarter field site has the wrong id: %s" % site.site_id)
	# The site must sit on ground the player can actually walk onto.
	if not quarter.is_walkable(quarter.call(&"permit_office_cell")):
		_fail("the permit office field site stands on an unwalkable cell")

	# Something to bend, and the coin to bend it with. The informant check has
	# usually sealed one already; only seal another if the slate is empty.
	var c := GameState.campaign
	c.company.coin = 200
	c.company.action_points = 8
	if FieldSiteSystem.eligible_prophecies(c).is_empty():
		var tmpl: StringName = ProphecyBuilder.templates_for(&"mara_venn")[0]
		var draft := ProphecyBuilder.new_draft(tmpl, &"mara_venn", c.week)
		draft.deadline_id = ContentDB.template(tmpl).permitted_deadlines[0]
		draft.confidence_id = &"omen"
		ProphecyBuilder.seal(c, draft)
	# The panel lists every sealed prophecy in order, so the first enabled
	# button belongs to the first eligible one.
	var pid: StringName = FieldSiteSystem.eligible_prophecies(c)[0].id
	var ops_before := c.operations.size()
	var coin_before := c.company.coin

	_player.teleport(site.global_position + Vector2(0, 16), &"up")
	await _frames(6)
	var t: Node = _player.current_target()
	if t == null or not t.has_method("interact"):
		_fail("probe did not find the permit office field site")
		return
	if t.get_prompt() != "Approach the permit clerk":
		_fail("permit office prompt read '%s'" % t.get_prompt())
	t.interact()
	await _frames(6)
	if not ExplorationSystem.held_tags().has(&"menu"):
		_fail("opening the field site did not lock movement")
	var panel := _root.get_node_or_null("FieldSitePanel")
	if panel == null:
		_fail("field site panel not mounted")
		return

	var runs: Array = panel.find_children("", "Button", true, false).filter(
		func(b: Button) -> bool: return b.text == "Have a word" and not b.disabled)
	if runs.is_empty():
		_fail("field site panel offered no runnable operation")
	else:
		runs[0].pressed.emit()
		await _frames(4)
		if c.operations.size() != ops_before + 1:
			_fail("running the field site did not record an operation")
		else:
			var oi: OperationInstance = c.operations[-1]
			if oi.operation_id != &"bribe_official":
				_fail("the permit office ran %s, not bribe_official" % oi.operation_id)
			if oi.prophecy_id != pid:
				_fail("the field site operation was aimed at the wrong prophecy")
			if not is_equal_approx(oi.evidence_scale, FieldSiteSystem.IN_PERSON_EVIDENCE_SCALE):
				_fail("the field site did not record the in-person evidence scale")
			var op := ContentDB.operation(&"bribe_official")
			if c.company.coin != coin_before - op.coin_cost:
				_fail("the field site did not charge the operation's coin cost")
	panel.close()
	await _frames(4)
	if ExplorationSystem.is_locked():
		_fail("closing the field site panel left movement locked")

	# Walk the whole way home so the next check starts in the shop.
	_player.teleport(quarter.call(&"square_exit_world"), &"down")
	await _frames(70)
	var back_square: Node = _root.get_node("Stage/World").get_child(0)
	_player.teleport(back_square.call(&"market_exit_world"), &"left")
	await _frames(70)
	var back_market: Node = _root.get_node("Stage/World").get_child(0)
	_player.teleport(back_market.call(&"shop_door_world"), &"up")
	await _frames(70)
	if ExplorationSystem.current_location != &"oracle_shop":
		_fail("could not walk home from the permit office (loc=%s)"
			% ExplorationSystem.current_location)

func _test_town_rite() -> void:
	# M20c: the temple reading, performed by the real player at the real temple.
	# Getting here also proves the M20c canal footbridge: before it, the whole
	# temple garden was walled off and this walk was impossible.
	_player.teleport(Vector2(168, 214), &"up")
	await _frames(70)
	var market: Node = _root.get_node("Stage/World").get_child(0)
	_player.teleport(market.call(&"square_exit_world"), &"right")
	await _frames(70)
	var square: Node = _root.get_node("Stage/World").get_child(0)
	_player.teleport(square.call(&"quarter_exit_world"), &"up")
	await _frames(70)
	if ExplorationSystem.current_location != &"civic_temple_quarter":
		_fail("could not reach the civic/temple quarter for the rite check")
		return

	var quarter: Node = _root.get_node("Stage/World").get_child(0)
	var rite: Node = null
	for ch in quarter.get_children():
		if ch is TownRite:
			rite = ch
	if rite == null:
		_fail("the temple rite did not spawn in the civic/temple quarter")
		return
	if rite.rite_id != &"temple_reading":
		_fail("civic quarter rite has the wrong id: %s" % rite.rite_id)

	# Walk the last stretch across the garden bridge instead of teleporting, so
	# the reachability the nav test asserts is also true of the real body.
	var c := GameState.campaign
	c.company.insight = 10
	c.company.action_points = 12
	if FieldSiteSystem.eligible_prophecies(c).is_empty():
		var tmpl: StringName = ProphecyBuilder.templates_for(&"mara_venn")[0]
		var draft := ProphecyBuilder.new_draft(tmpl, &"mara_venn", c.week)
		draft.deadline_id = ContentDB.template(tmpl).permitted_deadlines[0]
		draft.confidence_id = &"omen"
		ProphecyBuilder.seal(c, draft)
	var pid: StringName = TownRiteSystem.eligible_prophecies(c)[0].id
	var insight_before := c.company.insight

	_player.teleport(quarter.call(&"temple_world") + Vector2(0, 16), &"up")
	await _frames(6)
	var t: Node = _player.current_target()
	if t == null or not t.has_method("interact"):
		_fail("probe did not find the temple rite")
		return
	if t.get_prompt() != "Ask Sister Calyx for a reading":
		_fail("temple prompt read '%s'" % t.get_prompt())
	t.interact()
	await _frames(6)
	if not ExplorationSystem.held_tags().has(&"menu"):
		_fail("opening the temple rite did not lock movement")
	var panel := _root.get_node_or_null("TownRitePanel")
	if panel == null:
		_fail("town rite panel not mounted")
		return

	var asks: Array = panel.find_children("", "Button", true, false).filter(
		func(b: Button) -> bool: return b.text == "Ask for her reading" and not b.disabled)
	if asks.is_empty():
		_fail("temple panel offered no reading to ask for")
	else:
		asks[0].pressed.emit()
		await _frames(4)
		if not TownRiteSystem.has_rite(c, pid, &"temple_reading"):
			_fail("asking for the reading did not record the rite")
		if c.company.insight != insight_before - 2:
			_fail("the temple reading did not charge its insight cost")
		if not c.evidence.is_empty():
			_fail("a rite must leave no evidence")
		if not is_equal_approx(TownRiteSystem.interpretive_aid(c, pid),
				TownRiteSystem.TEMPLE_INTERPRETIVE_AID):
			_fail("the reading is not feeding interpretive aid into resolution")
	panel.close()
	await _frames(4)
	if ExplorationSystem.is_locked():
		_fail("closing the town rite panel left movement locked")

	# Home, so the next check starts in the shop.
	_player.teleport(quarter.call(&"square_exit_world"), &"down")
	await _frames(70)
	var back_square: Node = _root.get_node("Stage/World").get_child(0)
	_player.teleport(back_square.call(&"market_exit_world"), &"left")
	await _frames(70)
	var back_market: Node = _root.get_node("Stage/World").get_child(0)
	_player.teleport(back_market.call(&"shop_door_world"), &"up")
	await _frames(70)
	if ExplorationSystem.current_location != &"oracle_shop":
		_fail("could not walk home from the temple (loc=%s)"
			% ExplorationSystem.current_location)
