extends Node
## Headless movement / collision / door / interaction check.
##   godot --headless res://tools/world_smoke.tscn

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _ready() -> void:
	ContentDB.ensure_loaded()
	GameState.new_game(11)

	var root: Node = load("res://scenes/world/game_root.tscn").instantiate()
	get_tree().root.add_child.call_deferred(root)
	await _frames(25)

	var ok := true
	var player: CharacterBody2D = root.get_node_or_null("Stage/World/Player")
	if player == null:
		push_error("world_smoke: player node not found — game_root did not mount it")
		get_tree().quit(1)
		return

	# 1. collision — walk hard into the right wall, stay inside the room
	Input.action_press(&"move_right")
	await _frames(150)
	Input.action_release(&"move_right")
	if player.global_position.x > 356.0:
		push_error("world_smoke: player crossed the wall (x=%.1f)" % player.global_position.x)
		ok = false

	# 2. lock — frozen while a lock is held, moves again after force_unlock
	ExplorationSystem.push_lock(&"test")
	var before := player.global_position
	Input.action_press(&"move_left")
	await _frames(40)
	Input.action_release(&"move_left")
	if player.global_position.distance_to(before) > 1.0:
		push_error("world_smoke: player moved while locked")
		ok = false
	ExplorationSystem.force_unlock()
	Input.action_press(&"move_left")
	await _frames(30)
	Input.action_release(&"move_left")
	if player.global_position.distance_to(before) < 2.0:
		push_error("world_smoke: player did not move after force_unlock")
		ok = false

	# 3. door — stand on the shop's street door, expect a location change + reposition
	var from_loc := ExplorationSystem.current_location
	player.global_position = Vector2(180, 231)
	await _frames(90)
	if ExplorationSystem.current_location == from_loc:
		push_error("world_smoke: door did not change location")
		ok = false
	elif not root.get_node("Stage/World").get_child(0).name.begins_with("Street"):
		push_error("world_smoke: wrong location loaded")
		ok = false

	# 4. interact — face the street notice board, the probe finds it, interact()
	#    opens dialogue (locks), dismissing every page unlocks.
	player.global_position = Vector2(300, 78)
	player.facing = &"up"
	await _frames(6)
	var target: Node = player.current_target()
	if target == null or not target.has_method("interact"):
		push_error("world_smoke: the interaction probe did not find the notice board")
		ok = false
	else:
		target.interact()
		await _frames(4)
		if not ExplorationSystem.held_tags().has(&"dialogue"):
			push_error("world_smoke: interact did not open a locking dialogue")
			ok = false
		var db: Control = root.get_node("Overlays/DialogueBox")
		for i in 8:
			db._advance()
			await _frames(2)
		if ExplorationSystem.is_locked():
			push_error("world_smoke: dialogue left movement locked")
			ok = false

	print("world_smoke: ", "OK" if ok else "FAIL")
	GameState.reset()
	get_tree().quit(0 if ok else 1)
