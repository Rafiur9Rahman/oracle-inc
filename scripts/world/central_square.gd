extends Room
## Four-way town hub using the approved central-square concept as a static
## prototype background. Only the west and north routes are open in this slice.

const T := 16
const COLS := 34
const ROWS := 22

const DOOR := preload("res://scenes/world/door.tscn")
const INTER := preload("res://scenes/world/interactable.tscn")
const FIELD_SITE := preload("res://scenes/world/field_site.tscn")
const TOWN_RITE := preload("res://scenes/world/town_rite.tscn")

const MARKET_EXIT_CELL := Vector2i(0, 11)
const QUARTER_EXIT_CELL := Vector2i(17, 0)
const FROM_MARKET_CELL := Vector2i(2, 11)
const FROM_QUARTER_CELL := Vector2i(17, 2)
const WEST_EXIT_ROWS := [9, 10, 11, 12]
const NORTH_EXIT_COLS := [15, 16, 17, 18]
const BASIN_RECT := Rect2i(14, 9, 6, 4)
## The public board on the south range. Its posted notices moved into the
## field site's blurb when it stopped being flavour text and became the
## spread_rumour site.
const NOTICE_BOARD_CELL := Vector2i(28, 19)
## The guild's south face. This examine used to sit at (27, 5), buried inside
## the guild block with no walkable cell beside it — the player could never
## reach it. Same class of bug as the walled-off temple garden (M20c); found by
## the whole-room reachability sweep added in the same pass.
const GUILD_DOORS_CELL := Vector2i(27, 9)
## The basin rim, where a voice carries. The proclamation rite stands here; the
## basin's own examine line moved into the rite's blurb.
const BASIN_RITE_CELL := Vector2i(17, 13)

const AMBIENT_HOMES := [
	Vector2i(5, 11), Vector2i(12, 18), Vector2i(21, 6), Vector2i(27, 12),
]

var _solid: Dictionary = {}

func _ready() -> void:
	_lay_out()
	_build_collision()
	_furnish()
	build_nav(COLS, ROWS, func(x: int, y: int) -> bool:
		return _solid.has(Vector2i(x, y)))

func _lay_out() -> void:
	# Outer limits. The west road returns to Market Street and the north road
	# leads to the civic quarter; the illustrated east/south roads are reserved.
	for x in COLS:
		if x not in NORTH_EXIT_COLS:
			_solid[Vector2i(x, 0)] = true
		_solid[Vector2i(x, ROWS - 1)] = true
	for y in ROWS:
		if y not in WEST_EXIT_ROWS:
			_solid[Vector2i(0, y)] = true
		_solid[Vector2i(COLS - 1, y)] = true

	# Building fronts and four market stalls around the perimeter.
	_fill_rect(Rect2i(1, 1, 11, 5))
	_fill_rect(Rect2i(22, 1, 11, 5))
	_fill_rect(Rect2i(2, 6, 8, 4))
	_fill_rect(Rect2i(23, 6, 8, 4))
	_fill_rect(Rect2i(5, 14, 8, 4))
	_fill_rect(Rect2i(22, 14, 8, 4))
	_fill_rect(BASIN_RECT)
	_fill_rect(Rect2i(25, 19, 8, 2))

	for cell in [Vector2i(13, 18), Vector2i(20, 18)]:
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
	_door(world_of(MARKET_EXIT_CELL), &"lantern_market", &"from_square", &"left")
	_door(world_of(QUARTER_EXIT_CELL), &"civic_temple_quarter", &"from_square", &"up")

	_town_rite(world_of(BASIN_RITE_CELL), &"square_proclamation")
	_field_site(world_of(NOTICE_BOARD_CELL), &"square_notice_board")
	_examine(world_of(GUILD_DOORS_CELL), "Study the merchant guild doors",
		"The guild seal is polished daily. Someone has recently scratched a small eye beneath it.")

	_spawn(world_of(FROM_MARKET_CELL), &"from_market", "right")
	_spawn(world_of(FROM_QUARTER_CELL), &"from_quarter", "down")
	_spawn(world_of(FROM_MARKET_CELL), &"start", "right")
	_add_ambient_markers()

func notice_board_world() -> Vector2:
	return world_of(NOTICE_BOARD_CELL)

func notice_board_cell() -> Vector2i:
	return NOTICE_BOARD_CELL

func basin_rite_world() -> Vector2:
	return world_of(BASIN_RITE_CELL)

func _town_rite(pos: Vector2, id: StringName) -> void:
	var rite := TOWN_RITE.instantiate()
	rite.rite_id = id
	rite.position = pos
	add_child(rite)

func _field_site(pos: Vector2, id: StringName) -> void:
	var site := FIELD_SITE.instantiate()
	site.site_id = id
	site.position = pos
	add_child(site)

func basin_rect_world() -> Rect2:
	return Rect2(Vector2(BASIN_RECT.position) * T, Vector2(BASIN_RECT.size) * T)

func market_exit_world() -> Vector2:
	return world_of(MARKET_EXIT_CELL)

func quarter_exit_world() -> Vector2:
	return world_of(QUARTER_EXIT_CELL)

func _add_ambient_markers() -> void:
	for i in AMBIENT_HOMES.size():
		var marker := Marker2D.new()
		marker.name = "ambient_%d" % i
		marker.position = world_of(AMBIENT_HOMES[i])
		$AmbientSpawns.add_child(marker)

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
