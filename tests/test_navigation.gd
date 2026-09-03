extends RefCounted
## M13: AStarGrid2D pathing + Room seat bookkeeping.

var failures: Array[String] = []

func run() -> Array[String]:
	failures.clear()
	_path_avoids_solids()
	_path_is_deterministic()
	_unreachable_target_returns_a_fallback_not_empty()
	_seat_take_and_release()
	await _room_nav_routes_around_the_desk()
	await _market_nav_routes_around_a_stall()
	_interaction_pick_prefers_the_nearest()
	await _ambient_npcs_wander_and_stay_walkable()
	return failures

func _check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)

func _grid() -> AStarGrid2D:
	# a 10x6 room with a solid bar across the middle, one gap at x=8
	var g := AStarGrid2D.new()
	g.region = Rect2i(0, 0, 10, 6)
	g.cell_size = Vector2(16, 16)
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	g.update()
	for x in range(0, 8):
		g.set_point_solid(Vector2i(x, 3), true)
	return g

func _path_avoids_solids() -> void:
	var g := _grid()
	var p := g.get_id_path(Vector2i(1, 1), Vector2i(1, 5))
	_check(not p.is_empty(), "no path found around the barrier")
	for cell in p:
		_check(not g.is_point_solid(cell), "path crosses a solid cell at %s" % cell)
	var went_through_gap := p.has(Vector2i(8, 3))
	_check(went_through_gap, "path did not use the only gap in the barrier")

func _path_is_deterministic() -> void:
	var a := _grid().get_id_path(Vector2i(0, 0), Vector2i(9, 5))
	var b := _grid().get_id_path(Vector2i(0, 0), Vector2i(9, 5))
	_check(a == b, "same grid + endpoints produced different paths")

func _unreachable_target_returns_a_fallback_not_empty() -> void:
	var room := load("res://scenes/locations/oracle_shop.tscn").instantiate() as Room
	Engine.get_main_loop().root.add_child(room)
	await Engine.get_main_loop().process_frame
	var p := room.nav_path(Vector2(24, 24), Vector2(-500, -500))
	_check(p.size() >= 1, "nav_path to an out-of-bounds target should return a fallback, not empty")
	room.queue_free()
	await Engine.get_main_loop().process_frame

func _seat_take_and_release() -> void:
	var room := Room.new()
	room.register_seats([Vector2i(2, 7), Vector2i(3, 7)])
	var s1 := room.take_seat()
	var s2 := room.take_seat()
	var s3 := room.take_seat()
	_check(s1 != s2 and s1.x >= 0 and s2.x >= 0, "two seats should be distinct and valid")
	_check(s3.x < 0, "a third seat should be unavailable")
	room.release_seat(s1)
	_check(room.take_seat() == s1, "a released seat should become available again")
	room.free()

func _room_nav_routes_around_the_desk() -> void:
	var room := load("res://scenes/locations/oracle_shop.tscn").instantiate() as Room
	Engine.get_main_loop().root.add_child(room)
	await Engine.get_main_loop().process_frame
	# from the entrance to a spot behind the desk — must not cut through it
	var path := room.nav_path(room.call(&"entrance_world"), Vector2(152, 40))
	_check(path.size() > 2, "expected a multi-step route behind the desk, got %d" % path.size())
	var desk := Rect2(108, 44, 104, 52)  # the '=' tiles, rows 3-5 / cols 7-12
	for pt: Vector2 in path:
		_check(not desk.has_point(pt), "route passes through the desk at %s" % pt)
	room.queue_free()
	await Engine.get_main_loop().process_frame

func _market_nav_routes_around_a_stall() -> void:
	var room := load("res://scenes/locations/lantern_market.tscn").instantiate() as Room
	Engine.get_main_loop().root.add_child(room)
	await Engine.get_main_loop().process_frame
	# from the open street up into the walkway behind the middle stall
	var path := room.nav_path(Vector2(196, 130), Vector2(196, 40))
	_check(path.size() > 2, "expected a route around the market stall, got %d" % path.size())
	var stall := Rect2(176, 48, 64, 16)  # the stall counters at row 3, cols 11-14
	for pt: Vector2 in path:
		_check(not stall.has_point(pt), "route passes through the stall at %s" % pt)
	room.queue_free()
	await Engine.get_main_loop().process_frame

func _interaction_pick_prefers_the_nearest() -> void:
	# M15a: the probe picks the closest interactable, not the first one it sees.
	var near := Interactable.new()
	near.position = Vector2(10, 0)
	var far := Interactable.new()
	far.position = Vector2(40, 0)
	var probe := Vector2(6, 0)
	_check(Player.nearest_interactable(probe, [far, near]) == near,
		"nearest_interactable should return the closer object regardless of order")
	_check(Player.nearest_interactable(probe, [near, far]) == near,
		"nearest_interactable should be order-independent")
	_check(Player.nearest_interactable(probe, []) == null,
		"nearest_interactable of nothing should be null")
	var plain := Area2D.new()  # no interact() method -> ignored
	_check(Player.nearest_interactable(probe, [plain]) == null,
		"nearest_interactable should skip areas with no interact()")
	near.free()
	far.free()
	plain.free()

func _ambient_npcs_wander_and_stay_walkable() -> void:
	# M15a: MarketNpcSystem spawns the crowd; each NPC strolls but never ends a
	# frame standing in a wall or off the nav grid.
	GameState.new_game(4242)
	var room := load("res://scenes/locations/lantern_market.tscn").instantiate() as Room
	Engine.get_main_loop().root.add_child(room)
	await Engine.get_main_loop().process_frame

	MarketNpcSystem.populate(GameState.campaign, room)
	var crowd: Array = room.get_children().filter(func(n: Node) -> bool: return n is AmbientNpc)
	_check(crowd.size() == 3, "expected 3 ambient NPCs, got %d" % crowd.size())

	MarketNpcSystem.populate(GameState.campaign, room)  # idempotent
	var after: int = room.get_children().filter(func(n: Node) -> bool: return n is AmbientNpc).size()
	_check(after == 3, "re-populating a room should not duplicate the crowd (got %d)" % after)

	var starts: Array = crowd.map(func(n: Node2D) -> Vector2: return n.global_position)
	var moved := false
	# physics_frame (not process_frame) so sim time advances a fixed 1/60s a step,
	# regardless of how fast the headless idle loop spins.
	for step in 600:
		await Engine.get_main_loop().physics_frame
		for n: Node2D in crowd:
			var cell := room.cell_of(n.global_position)
			_check(room.is_walkable(cell), "an ambient NPC stood on a solid/out-of-bounds cell %s" % cell)
		for i in crowd.size():
			if crowd[i].global_position.distance_to(starts[i]) > 10.0:
				moved = true

	_check(moved, "no ambient NPC strolled anywhere over 600 physics frames")

	room.queue_free()
	await Engine.get_main_loop().process_frame
	GameState.reset()
