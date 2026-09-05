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
	await _town_maps_connect_and_route_around_landmarks()
	await _field_sites_are_approachable()
	await _every_room_is_fully_reachable()
	await _visible_geometry_matches_walkability()
	await _player_body_hits_room_collision()
	await _player_body_hits_chair_collision()
	await _player_can_sit_and_stand()
	await _outdoor_maps_have_atmosphere()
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
	# The owner chair is reached through the visible west-side passage. The old
	# collision surrounded it with wall cabinet + tabletop cells.
	var owner_seat: Vector2 = room.call(&"oracle_desk_seat_world")
	var path := room.nav_path(room.call(&"entrance_world"), owner_seat)
	_check(path.size() > 2, "expected a route to the Oracle desk chair, got %d" % path.size())
	_check(not path.is_empty() and path[-1] == owner_seat,
		"desk route did not reach the Oracle chair (end=%s)" % (path[-1] if not path.is_empty() else "empty"))
	var desk: Rect2 = room.call(&"desk_rect_world")
	for pt: Vector2 in path:
		_check(not desk.has_point(pt), "route passes through the desk at %s" % pt)
	room.queue_free()
	await Engine.get_main_loop().process_frame

func _market_nav_routes_around_a_stall() -> void:
	var room := load("res://scenes/locations/lantern_market.tscn").instantiate() as Room
	Engine.get_main_loop().root.add_child(room)
	await Engine.get_main_loop().process_frame
	# Route from above the west stall to its east side without crossing the stall.
	var path := room.nav_path(Vector2(24, 184), Vector2(152, 248))
	_check(path.size() > 2, "expected a route around the market stall, got %d" % path.size())
	var stall := Rect2(16, 192, 128, 80)
	for pt: Vector2 in path:
		_check(not stall.has_point(pt), "route passes through the stall at %s" % pt)
	room.queue_free()
	await Engine.get_main_loop().process_frame

func _town_maps_connect_and_route_around_landmarks() -> void:
	var square := load("res://scenes/locations/central_square.tscn").instantiate() as Room
	Engine.get_main_loop().root.add_child(square)
	await Engine.get_main_loop().process_frame
	var square_from_market := square.spawn(&"from_market")
	var square_from_quarter := square.spawn(&"from_quarter")
	_check(square_from_market != null, "central square is missing its market spawn")
	_check(square_from_quarter != null, "central square is missing its civic-quarter spawn")
	if square_from_market != null and square_from_quarter != null:
		var square_path := square.nav_path(square_from_market.position, square_from_quarter.position)
		_check(square_path.size() > 2, "central square should route between market and civic-quarter exits")
		var basin: Rect2 = square.call(&"basin_rect_world")
		for pt: Vector2 in square_path:
			_check(not basin.has_point(pt), "central-square route crosses the basin at %s" % pt)
	square.queue_free()
	await Engine.get_main_loop().process_frame

	var quarter := load("res://scenes/locations/civic_temple_quarter.tscn").instantiate() as Room
	Engine.get_main_loop().root.add_child(quarter)
	await Engine.get_main_loop().process_frame
	var quarter_from_square := quarter.spawn(&"from_square")
	_check(quarter_from_square != null, "civic quarter is missing its square spawn")
	if quarter_from_square != null:
		var avenue_path := quarter.nav_path(quarter_from_square.position, Vector2(264, 168))
		_check(avenue_path.size() > 2, "civic quarter should route from the square to its main avenue")
		# M20: the permit-office field site is useless if the player cannot
		# actually walk from the district entrance to the clerk. Placement and
		# approachability for every site are covered by
		# _field_sites_are_approachable below.
		var permit_path := quarter.nav_path(quarter_from_square.position,
			quarter.permit_office_world())
		_check(permit_path.size() > 2,
			"civic quarter should route from the square entrance to the permit office")
	_check(quarter.is_walkable(quarter.permit_office_cell()),
		"the permit-office field site must stand on a walkable cell")
	quarter.queue_free()
	await Engine.get_main_loop().process_frame

func _visible_geometry_matches_walkability() -> void:
	# M18 regression points correspond to obvious painted geometry. These are
	# intentionally authored checks: the source PNG is presentation, while this
	# grid is the gameplay truth that must stay aligned with it.
	var cases := [
		{
			"path": "res://scenes/locations/oracle_shop.tscn",
			"blocked": [Vector2i(10, 2), Vector2i(10, 5), Vector2i(3, 4), Vector2i(14, 5), Vector2i(4, 7)],
			"open": [Vector2i(7, 4), Vector2i(10, 4), Vector2i(10, 10), Vector2i(10, 13), Vector2i(17, 4)],
		},
		{
			"path": "res://scenes/locations/lantern_market.tscn",
			"blocked": [Vector2i(4, 6)],
			"open": [Vector2i(12, 6)],
		},
		{
			"path": "res://scenes/locations/central_square.tscn",
			"blocked": [Vector2i(17, 9)],
			"open": [Vector2i(17, 8)],
		},
		{
			"path": "res://scenes/locations/civic_temple_quarter.tscn",
			"blocked": [Vector2i(12, 16)],
			"open": [Vector2i(7, 16), Vector2i(16, 16)],
		},
	]
	for item: Dictionary in cases:
		var room := load(item.path).instantiate() as Room
		Engine.get_main_loop().root.add_child(room)
		await Engine.get_main_loop().process_frame
		for cell: Vector2i in item.blocked:
			_check(not room.is_walkable(cell), "%s lets actors enter visible geometry at %s" % [item.path, cell])
		for cell: Vector2i in item.open:
			_check(room.is_walkable(cell), "%s blocks an authored doorway/bridge at %s" % [item.path, cell])
		room.queue_free()
		await Engine.get_main_loop().process_frame

func _player_body_hits_room_collision() -> void:
	# AStar tests alone cannot prove CharacterBody2D sees StaticBody2D. Drive the
	# real player body into the shop's newly aligned north wall.
	var room := load("res://scenes/locations/oracle_shop.tscn").instantiate() as Room
	var player := load("res://scenes/player/player.tscn").instantiate() as Player
	Engine.get_main_loop().root.add_child(room)
	Engine.get_main_loop().root.add_child(player)
	player.set_physics_process(false)
	player.teleport(Vector2(104, 96), &"up")
	await Engine.get_main_loop().physics_frame
	var hit := player.move_and_collide(Vector2(0, -80))
	_check(hit != null, "the real player body passed through the shop's north wall")
	_check(player.global_position.y >= 68.0,
		"north-wall collision stopped too deep inside the painted wall (y=%.1f)" % player.global_position.y)
	player.queue_free()
	room.queue_free()
	await Engine.get_main_loop().process_frame

func _player_body_hits_chair_collision() -> void:
	# Seats stay open in AStar so clients can reserve and snap into them, but the
	# player has a dedicated chair mask and must walk around the visible base.
	var room := load("res://scenes/locations/oracle_shop.tscn").instantiate() as Room
	var player := load("res://scenes/player/player.tscn").instantiate() as Player
	Engine.get_main_loop().root.add_child(room)
	Engine.get_main_loop().root.add_child(player)
	player.set_physics_process(false)
	player.teleport(Vector2(56, 150), &"up")
	await Engine.get_main_loop().physics_frame
	var hit := player.move_and_collide(Vector2(0, -48))
	_check(hit != null, "the real player body walked through the first waiting chair")
	_check(player.global_position.y >= 130.0,
		"waiting-chair collision stopped inside the chair (y=%.1f)" % player.global_position.y)
	player.queue_free()
	room.queue_free()
	await Engine.get_main_loop().process_frame

func _player_can_sit_and_stand() -> void:
	ExplorationSystem.force_unlock()
	var room := load("res://scenes/locations/oracle_shop.tscn").instantiate() as Room
	var player := load("res://scenes/player/player.tscn").instantiate() as Player
	Engine.get_main_loop().root.add_child(room)
	Engine.get_main_loop().root.add_child(player)
	await Engine.get_main_loop().physics_frame
	var seats: Array = room.get_children().filter(func(n: Node) -> bool: return n is Seat)
	_check(seats.size() == 3, "the shop should expose two waiting chairs and the Oracle desk chair")
	if seats.is_empty():
		player.queue_free()
		room.queue_free()
		await Engine.get_main_loop().process_frame
		return
	var waiting: Array = seats.filter(func(candidate: Seat) -> bool:
		return candidate.seat_cell in [Vector2i(3, 7), Vector2i(5, 7)])
	_check(waiting.size() == 2, "the two waiting-chair interactions moved off their visible seats")
	var seat := waiting[0] as Seat
	seat.interact_with(player)
	_check(player.is_seated(), "interacting with a free chair did not seat the player")
	_check(seat.is_occupied(), "chair did not claim its player occupant")
	_check(seat.get_prompt() == "Stand up", "occupied chair did not offer the stand prompt")
	_check(player.facing == seat.sit_facing, "chair did not apply its authored seated facing")
	var seated_position := player.global_position
	Input.action_press(&"move_down")
	for i in 8:
		await Engine.get_main_loop().physics_frame
	Input.action_release(&"move_down")
	_check(player.global_position == seated_position, "the player moved while seated")
	seat.interact_with(player)
	_check(not player.is_seated(), "interacting again did not stand the player up")
	_check(not seat.is_occupied(), "standing did not release the chair")

	var owner := room.get_node_or_null(^"OracleDeskSeat") as Seat
	_check(owner != null, "the Oracle desk chair has no Seat interaction")
	if owner != null:
		_check(room.is_walkable(owner.seat_cell), "the Oracle desk chair is cut off by nav collision")
		_check(owner.get_prompt() == "Sit at your desk", "the owner chair has an unclear prompt")
		player.teleport(owner.global_position + owner.exit_offset, &"right")
		owner.interact_with(player)
		_check(player.is_seated(), "the Oracle could not sit at their own desk")
		_check(player.global_position == owner.global_position,
			"the Oracle did not align with the owner chair")
		_check(player.facing == &"down", "the owner chair does not face the desk")
		owner.interact_with(player)
	player.queue_free()
	room.queue_free()
	await Engine.get_main_loop().process_frame

func _outdoor_maps_have_atmosphere() -> void:
	var paths := [
		"res://scenes/locations/lantern_market.tscn",
		"res://scenes/locations/central_square.tscn",
		"res://scenes/locations/civic_temple_quarter.tscn",
	]
	for path: String in paths:
		var room := load(path).instantiate() as Room
		Engine.get_main_loop().root.add_child(room)
		await Engine.get_main_loop().process_frame
		var atmosphere := room.get_node_or_null(^"TownAtmosphere")
		_check(atmosphere != null, "%s is missing TownAtmosphere" % path)
		if atmosphere != null:
			_check(atmosphere.area_size == room.bounds.size,
				"%s atmosphere does not cover the room bounds" % path)
			_check(int(atmosphere.call(&"rain_drop_count")) >= 28,
				"%s atmosphere did not build its rain field" % path)
			_check(int(atmosphere.call(&"lamp_count")) == 2,
				"%s atmosphere should configure two lamp glows" % path)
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

## M20: every authored field site and town rite must be standable-next-to and
## routable from
## the room's entrance. Some sites sit on open floor (the permit clerk) and some
## sit on a solid prop the player reads from beside it (a stall, a notice
## board), so the property that actually matters is approachability, not whether
## the site's own cell is walkable.
func _field_sites_are_approachable() -> void:
	var rooms := {
		&"lantern_market": "res://scenes/locations/lantern_market.tscn",
		&"central_square": "res://scenes/locations/central_square.tscn",
		&"civic_temple_quarter": "res://scenes/locations/civic_temple_quarter.tscn",
	}
	var seen: Array[StringName] = []

	for location: StringName in rooms:
		var room := load(rooms[location]).instantiate() as Room
		Engine.get_main_loop().root.add_child(room)
		await Engine.get_main_loop().process_frame

		var entrance := room.spawn(&"start")
		_check(entrance != null, "%s is missing its start spawn" % location)
		for node in room.get_children():
			# Field sites and town rites are different systems but the same
			# physical promise: the player must be able to walk up to them.
			var id := &""
			var kind := ""
			var authored := &""
			if node is FieldSite:
				id = (node as FieldSite).site_id
				kind = "field site"
				authored = StringName(FieldSiteSystem.site(id).get("location", &""))
				_check(FieldSiteSystem.exists(id),
					"%s hosts an unknown field site '%s'" % [location, id])
			elif node is TownRite:
				id = (node as TownRite).rite_id
				kind = "town rite"
				authored = StringName(TownRiteSystem.rite(id).get("location", &""))
				_check(TownRiteSystem.exists(id),
					"%s hosts an unknown town rite '%s'" % [location, id])
			else:
				continue
			seen.append(id)
			_check(authored == location,
				"%s '%s' is authored for another district but placed in %s"
					% [kind, id, location])

			var cell := room.cell_of(node.position)
			var approach := Vector2i.ZERO
			var found := false
			for step in [Vector2i.ZERO, Vector2i.DOWN, Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT]:
				if room.is_walkable(cell + step):
					approach = cell + step
					found = true
					break
			_check(found, "%s '%s' has no walkable cell beside it" % [kind, id])
			if found and entrance != null:
				var path := room.nav_path(entrance.position, room.world_of(approach))
				_check(path.size() > 1,
					"%s '%s' is not routable from the %s entrance" % [kind, id, location])
		room.queue_free()
		await Engine.get_main_loop().process_frame

	# Nothing in either catalogue may be authored without actually being placed.
	for site_id: StringName in FieldSiteSystem.SITES:
		_check(seen.has(site_id),
			"field site '%s' is in the catalogue but no room places it" % site_id)
	for rite_id: StringName in TownRiteSystem.RITES:
		_check(seen.has(rite_id),
			"town rite '%s' is in the catalogue but no room places it" % rite_id)

## Whole-room reachability. Two bugs of this exact shape shipped before it
## existed: M18's canal correction walled off all 30 cells of the temple garden,
## and the Central Square guild-doors examine sat inside a solid block with no
## walkable cell beside it. Both were invisible because nothing asserted that
## the player can actually get to the things the room contains.
##
## Two properties, checked for every location:
##   1. no walkable island — every walkable cell is reachable from the entrance,
##      so a room can never quietly grow a pocket nobody can enter;
##   2. no stranded anchor — every door, examinable, field site, rite, informant
##      and ambient home is either standable-on or standable-beside, and that
##      cell is reachable.
func _every_room_is_fully_reachable() -> void:
	var locations := {
		&"oracle_shop": "res://scenes/locations/oracle_shop.tscn",
		&"back_room": "res://scenes/locations/back_room.tscn",
		&"lantern_market": "res://scenes/locations/lantern_market.tscn",
		&"central_square": "res://scenes/locations/central_square.tscn",
		&"civic_temple_quarter": "res://scenes/locations/civic_temple_quarter.tscn",
	}
	for location: StringName in locations:
		var room := load(locations[location]).instantiate() as Room
		Engine.get_main_loop().root.add_child(room)
		await Engine.get_main_loop().process_frame

		var cols := int(room.bounds.size.x / 16.0)
		var rows := int(room.bounds.size.y / 16.0)
		var entrance := _any_spawn(room)
		if entrance == null:
			_check(false, "%s has no spawn to enter from" % location)
			room.queue_free()
			continue

		var reached := _flood(room, cols, rows, room.cell_of(entrance.position))
		var walkable := 0
		for y in rows:
			for x in cols:
				if room.is_walkable(Vector2i(x, y)):
					walkable += 1
		_check(reached.size() == walkable,
			"%s has %d walkable cells but only %d are reachable from its entrance — a walled-off pocket"
				% [location, walkable, reached.size()])

		for node in room.get_children():
			var label := _anchor_label(node)
			if label.is_empty():
				continue
			_check(_approachable(room, reached, room.cell_of(node.position)),
				"%s: '%s' cannot be reached by the player" % [location, label])
		for group in ["Spawns", "AmbientSpawns"]:
			var root := room.get_node_or_null(group)
			if root == null:
				continue
			for m in root.get_children():
				_check(_approachable(room, reached, room.cell_of(m.position)),
					"%s: %s marker '%s' sits somewhere unreachable" % [location, group, m.name])

		room.queue_free()
		await Engine.get_main_loop().process_frame

func _any_spawn(room: Room) -> Node2D:
	var root := room.get_node_or_null("Spawns")
	if root == null or root.get_child_count() == 0:
		return null
	var named := room.spawn(&"start")
	return named if named != null else root.get_child(0) as Node2D

func _anchor_label(node: Node) -> String:
	if node is Door:
		return "door to %s" % (node as Door).target_location
	if node is FieldSite:
		return "field site %s" % (node as FieldSite).site_id
	if node is TownRite:
		return "town rite %s" % (node as TownRite).rite_id
	if node is Informant:
		return "the informant"
	if node is Interactable:
		return (node as Interactable).prompt
	return ""

func _flood(room: Room, cols: int, rows: int, from_cell: Vector2i) -> Dictionary:
	var seen := {}
	if not room.is_walkable(from_cell):
		from_cell = _nearest_walkable(room, from_cell)
		if from_cell == Vector2i(-1, -1):
			return seen
	seen[from_cell] = true
	var queue: Array[Vector2i] = [from_cell]
	var steps: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		for step: Vector2i in steps:
			var n := c + step
			if n.x < 0 or n.y < 0 or n.x >= cols or n.y >= rows:
				continue
			if seen.has(n) or not room.is_walkable(n):
				continue
			seen[n] = true
			queue.append(n)
	return seen

func _nearest_walkable(room: Room, c: Vector2i) -> Vector2i:
	for step in [Vector2i.DOWN, Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT]:
		if room.is_walkable(c + step):
			return c + step
	return Vector2i(-1, -1)

## An anchor is fine if the player can stand on it, or on any cell beside it.
func _approachable(room: Room, reached: Dictionary, cell: Vector2i) -> bool:
	if reached.has(cell):
		return true
	for step in [Vector2i.DOWN, Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT]:
		if reached.has(cell + step):
			return true
	return false
