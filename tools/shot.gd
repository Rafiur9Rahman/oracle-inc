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
			# M22: approach the same chair under real physics. The capture proves
			# the Oracle stops at its base instead of walking through the artwork.
			player.teleport(seat.global_position + Vector2(0, 30), &"up")
			Input.action_press(&"move_up")
			for i in 45:
				await get_tree().physics_frame
			Input.action_release(&"move_up")
			await _frames(4)
			_grab("shop_waiting_chair_collision")
		var owner := room.get_node_or_null(^"OracleDeskSeat") as Seat
		if owner != null:
			player.teleport(owner.global_position + owner.exit_offset, &"right")
			await _frames(6)
			owner.interact_with(player)
			await _frames(10)
			_grab("shop_owner_desk_seated")
			owner.interact_with(player)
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
	# M21: review the first street-art chunk against its two gameplay contracts.
	# The bakery capture proves the painted window and its prompt share an anchor.
	if player:
		player.teleport(Vector2(384, 122), &"up")
		for i in 8:
			await get_tree().physics_frame
		await _frames(6)
		_grab("market_shopfronts_bakery")
		# Walk into a closed facade cell rather than teleporting into it. The final
		# frame makes any visual/collision mismatch obvious at review time.
		player.teleport(Vector2(160, 124), &"up")
		Input.action_press(&"move_up")
		for i in 45:
			await get_tree().physics_frame
		Input.action_release(&"move_up")
		await _frames(6)
		_grab("market_shopfronts_collision")

	EventBus.door_entered.emit(&"central_square", &"from_market", &"right")
	await _frames(60)
	if player:
		player.teleport(Vector2(272, 176), &"down")
	await _frames(20)
	_grab("square")

	# M20: the square board is a spread_rumour site that wants an evening crowd.
	# At the shot tool's opening phase it is shut, which is the state worth
	# reviewing — a closed site must still read as informative, not broken.
	var square_room: Node = root.get_node("Stage/World").get_child(0)
	if player and square_room.has_method("notice_board_world"):
		player.teleport(square_room.call(&"notice_board_world") + Vector2(0, -16), &"down")
		await _frames(8)
		var board: Node = player.current_target()
		if board != null and board.has_method("interact"):
			board.interact()
			await _frames(20)
			_grab("field_site_closed")
			var shut := root.get_node_or_null("FieldSitePanel")
			if shut != null:
				shut.close()
				await _frames(6)

	EventBus.door_entered.emit(&"civic_temple_quarter", &"from_square", &"up")
	await _frames(60)
	if player:
		player.teleport(Vector2(264, 176), &"down")
	await _frames(20)
	_grab("civic_temple")

	# M20: stand at the permit office and open its field-site panel, so the
	# prompt, the terms line and the prophecy rows can be reviewed at real scale.
	var quarter: Node = root.get_node("Stage/World").get_child(0)
	if player and quarter.has_method("permit_office_world"):
		# Give the panel something to list: a sealed prophecy and the coin for it.
		GameState.campaign.company.coin = 200
		GameState.campaign.company.action_points = 8
		var tmpl: StringName = ProphecyBuilder.templates_for(&"mara_venn")[0]
		var draft := ProphecyBuilder.new_draft(tmpl, &"mara_venn", GameState.campaign.week)
		draft.deadline_id = ContentDB.template(tmpl).permitted_deadlines[0]
		draft.confidence_id = &"omen"
		ProphecyBuilder.seal(GameState.campaign, draft)

		player.teleport(quarter.call(&"permit_office_world") + Vector2(0, 16), &"up")
		await _frames(8)
		_grab("field_site_prompt")
		var target: Node = player.current_target()
		if target != null and target.has_method("interact"):
			target.interact()
			await _frames(20)
			_grab("field_site_panel")
			# Close it, or it stays on screen behind every later capture.
			var site_panel := root.get_node_or_null("FieldSitePanel")
			if site_panel != null:
				site_panel.close()
				await _frames(6)

	# M20c: the temple reading, reached across the garden bridge that M20c added.
	if player and quarter.has_method("temple_world"):
		GameState.campaign.company.insight = 10
		player.teleport(quarter.call(&"temple_world") + Vector2(0, 16), &"up")
		# The probe needs physics frames to pick up its new overlaps, and the
		# prompt only re-emits when the target actually changes.
		for i in 12:
			await get_tree().physics_frame
		await _frames(10)
		_grab("town_rite_prompt")
		var rite_target: Node = player.current_target()
		if rite_target != null and rite_target.has_method("interact"):
			rite_target.interact()
			await _frames(20)
			_grab("town_rite_panel")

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
