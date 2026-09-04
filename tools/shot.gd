extends Node
## Windowed capture of the live world for eyeballing sprites / layout.
##   godot res://tools/shot.tscn
##   godot res://tools/shot.tscn -- --reduced-motion
## Writes one PNG per integrated map, then quits. Dev-only, not part of tests.

var _tag_suffix := ""

func _ready() -> void:
	# Keep captures deterministic even if a developer's saved UI scale differs.
	get_window().content_scale_factor = 1.0
	Settings.reduced_motion = OS.get_cmdline_user_args().has("--reduced-motion")
	_tag_suffix = "_reduced" if Settings.reduced_motion else ""
	ContentDB.ensure_loaded()
	GameState.new_game(7)
	GameState.campaign.flags["shop_open"] = false
	var root: Node = load("res://scenes/world/game_root.tscn").instantiate()
	get_tree().root.add_child.call_deferred(root)
	await _frames(20)

	var world: Node = root.get_node("Stage/World")
	var room: Node = world.get_child(0)
	var player: CharacterBody2D = world.get_node_or_null("Player")
	# M18: verify a real occupied chair at game scale before clients reserve the
	# waiting seats.
	if player:
		var seats: Array = room.get_children().filter(func(n: Node) -> bool: return n is Seat)
		if not seats.is_empty():
			var seat := seats[0] as Seat
			seat.interact_with(player)
			await _frames(12)
			_grab("shop_seated")
			seat.interact_with(player)
		# Walk into the left cupboard rather than teleporting. This captures the
		# actual stopping distance used in the user's M19 collision report.
		player.teleport(Vector2(56, 120), &"up")
		Input.action_press(&"move_up")
		for i in 90:
			await get_tree().physics_frame
		Input.action_release(&"move_up")
		await _frames(4)
		_grab("shop_north_wall")
		# Review the newly painted back-room arch at the exact gameplay entrance.
		# Capture before the door's automatic transition timer can fire.
		player.teleport(Vector2(280, 104), &"up")
		await _frames(4)
		_grab("shop_back_door")
		# Walk into the desk to review its real collision and actor-occluding front.
		player.teleport(Vector2(168, 152), &"up")
		Input.action_press(&"move_up")
		for i in 60:
			await get_tree().physics_frame
		Input.action_release(&"move_up")
		await _frames(4)
		_grab("shop_consultation_desk")
		# Approach the right-wall console through its real collision so the
		# furniture scale, front lip and coin-box prompt can be reviewed together.
		player.teleport(Vector2(296, 200), &"up")
		Input.action_press(&"move_up")
		for i in 60:
			await get_tree().physics_frame
		Input.action_release(&"move_up")
		await _frames(4)
		_grab("shop_right_storage")
		player.teleport(Vector2(298, 104), &"right")
		await _frames(4)
		_grab("shop_right_storage_evidence")

	GameState.campaign.flags["shop_open"] = true
	NPCScheduleSystem.on_shop_opened(GameState.campaign, room)
	if player:
		player.teleport(Vector2(150, 120), &"down")
	await _wait_for_waiting_client(room, 600)
	_grab("shop")

	# walk out into the Lantern Market
	EventBus.door_entered.emit(&"lantern_market", &"from_shop", &"up")
	await _frames(60)
	if player:
		player.teleport(Vector2(240, 160), &"down")
	await _frames(20)
	_grab("market")

	EventBus.door_entered.emit(&"central_square", &"from_market", &"right")
	await _frames(60)
	if player:
		player.teleport(Vector2(272, 176), &"down")
	await _frames(20)
	_grab("square")

	EventBus.door_entered.emit(&"civic_temple_quarter", &"from_square", &"up")
	await _frames(60)
	if player:
		player.teleport(Vector2(264, 176), &"down")
	await _frames(20)
	_grab("civic_temple")

	get_tree().quit(0)

func _grab(tag: String) -> void:
	var img: Image = get_tree().root.get_viewport().get_texture().get_image()
	var filename := "shot_%s%s.png" % [tag, _tag_suffix]
	img.save_png("user://%s" % filename)
	print("saved ", OS.get_user_data_dir(), "/", filename)

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _wait_for_waiting_client(room: Node, maximum_physics_frames: int) -> void:
	for i in maximum_physics_frames:
		for child in room.get_children():
			if child is ClientActor and child.state == ClientActor.St.WAITING:
				return
		await get_tree().physics_frame
