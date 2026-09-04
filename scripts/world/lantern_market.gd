extends Room
## Market Street outside the Oracle shop. The approved concept is displayed as
## a static prototype background; this script owns the invisible 16 px nav and
## collision grid, transitions, interactables, ambient homes, and informant.

const T := 16
const COLS := 30
const ROWS := 18

const DOOR := preload("res://scenes/world/door.tscn")
const INTER := preload("res://scenes/world/interactable.tscn")
const INFORMANT := preload("res://scenes/npcs/informant.tscn")
const FIELD_SITE := preload("res://scenes/world/field_site.tscn")

const SHOP_DOOR_CELL := Vector2i(12, 6)
const SQUARE_EXIT_CELL := Vector2i(29, 9)
const FROM_SHOP_CELL := Vector2i(12, 7)
const FROM_SQUARE_CELL := Vector2i(27, 9)
const NOTICE_BOARD_CELL := Vector2i(15, 13)
const INFORMANT_CELL := Vector2i(19, 13)
## The west covered stall. Solid itself; the player stands on the open row above
## it, the same way they read the notice board.
const MARKET_STALLS_CELL := Vector2i(4, 12)
const EAST_EXIT_ROWS := [8, 9, 10]

const AMBIENT_HOMES := [Vector2i(6, 9), Vector2i(15, 8), Vector2i(24, 10)]

## Cell -> true for every cell excluded from navigation and given collision.
var _solid: Dictionary = {}

func _ready() -> void:
	_lay_out()
	_build_collision()
	_furnish()
	build_nav(COLS, ROWS, func(x: int, y: int) -> bool:
		return _solid.has(Vector2i(x, y)))

func _lay_out() -> void:
	# Roofs and shop facades across the north edge. Row 6 used to be left open,
	# allowing the player to walk into the painted storefronts. Only the Oracle
	# shop threshold is a real opening in this slice.
	_fill_rect(Rect2i(0, 0, COLS, 7))
	_solid.erase(SHOP_DOOR_CELL)
	# Boundary walls, leaving a three-cell route east to the central square.
	for x in COLS:
		_solid[Vector2i(x, ROWS - 1)] = true
	for y in ROWS:
		_solid[Vector2i(0, y)] = true
		if y not in EAST_EXIT_ROWS:
			_solid[Vector2i(COLS - 1, y)] = true

	# The two covered stalls and central notice board visible in the concept.
	_fill_rect(Rect2i(1, 12, 8, 5))
	_fill_rect(Rect2i(12, 13, 6, 3))
	_fill_rect(Rect2i(21, 12, 8, 5))

	# Lamp posts are real navigation obstacles rather than painted decoration.
	for cell in [Vector2i(10, 9), Vector2i(19, 9)]:
		_solid[cell] = true

func _fill_rect(rect: Rect2i) -> void:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			_solid[Vector2i(x, y)] = true

func _build_collision() -> void:
	var walls: StaticBody2D = $Walls
	for cell: Vector2i in _solid:
		var shape := RectangleShape2D.new()
		shape.size = Vector2(T, T)
		var collision := CollisionShape2D.new()
		collision.shape = shape
		collision.position = world_of(cell)
		walls.add_child(collision)

func _furnish() -> void:
	_door(world_of(SHOP_DOOR_CELL), &"oracle_shop", &"from_street", &"up")
	_door(world_of(SQUARE_EXIT_CELL), &"central_square", &"from_market", &"right")

	_examine(Vector2(384, 104), "Look through the bakery window",
		"Mara Venn's bakery. Fresh loaves cool behind the glass, but the permit notice still hangs beside the door.")
	_examine(world_of(NOTICE_BOARD_CELL), "Read the market notice board",
		"LANTERN MARKET\n\nPermit hearings resume Thursday.\n\nThe civic quarter archive closes at dusk.\n\nA reward is posted for word of the missing archivist.")
	_examine(world_of(Vector2i(10, 9)), "Touch the lamp post",
		"The lamplighter's ladder is gone. The wick has still been trimmed for the night.")

	_field_site(world_of(MARKET_STALLS_CELL), &"market_stalls")

	_spawn(world_of(FROM_SHOP_CELL), &"from_shop", "down")
	_spawn(world_of(FROM_SQUARE_CELL), &"from_square", "left")
	_spawn(world_of(FROM_SHOP_CELL), &"start", "down")

	for i in AMBIENT_HOMES.size():
		var marker := Marker2D.new()
		marker.name = "ambient_%d" % i
		marker.position = world_of(AMBIENT_HOMES[i])
		$AmbientSpawns.add_child(marker)

	var informant := INFORMANT.instantiate()
	informant.position = world_of(INFORMANT_CELL)
	add_child(informant)

func shop_door_world() -> Vector2:
	return world_of(SHOP_DOOR_CELL)

func market_stalls_world() -> Vector2:
	return world_of(MARKET_STALLS_CELL)

func _field_site(pos: Vector2, id: StringName) -> void:
	var site := FIELD_SITE.instantiate()
	site.site_id = id
	site.position = pos
	add_child(site)

func notice_board_world() -> Vector2:
	return world_of(NOTICE_BOARD_CELL)

func square_exit_world() -> Vector2:
	return world_of(SQUARE_EXIT_CELL)

func _door(pos: Vector2, target: StringName, target_spawn: StringName, facing: StringName) -> void:
	var door := DOOR.instantiate()
	door.target_location = target
	door.target_spawn = target_spawn
	door.enter_facing = facing
	door.position = pos
	add_child(door)

func _examine(pos: Vector2, label: String, body: String) -> void:
	var item := INTER.instantiate()
	item.prompt = label
	item.lines = body
	item.position = pos
	add_child(item)

func _spawn(pos: Vector2, id: StringName, facing: String) -> void:
	var marker := SpawnPoint.new()
	marker.name = String(id)
	marker.facing = facing
	marker.position = pos
	$Spawns.add_child(marker)
