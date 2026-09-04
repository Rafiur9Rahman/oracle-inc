extends Room
## Permit office and Sister Calyx's temple, displayed from the approved concept
## while a named 16 px grid supplies gameplay collision and navigation.

const T := 16
const COLS := 32
const ROWS := 20

const DOOR := preload("res://scenes/world/door.tscn")
const INTER := preload("res://scenes/world/interactable.tscn")
const FIELD_SITE := preload("res://scenes/world/field_site.tscn")
const TOWN_RITE := preload("res://scenes/world/town_rite.tscn")

const SQUARE_EXIT_CELL := Vector2i(16, 19)
const FROM_SQUARE_CELL := Vector2i(16, 17)
const SOUTH_EXIT_COLS := [15, 16, 17]
const CANAL_ROW := 14
## Crossings over the four-row canal: the west footbridge, the central avenue,
## and the temple's own garden bridge. The last was missing until M20c, which
## left all 30 cells of the temple garden — the temple itself, its gate and one
## ambient NPC home — walled off behind the water. The garden gate the temple's
## own description mentions had nothing leading to it.
const CANAL_CROSSINGS := [7, 8, 15, 16, 17, 25, 26, 27]

const AMBIENT_HOMES := [Vector2i(10, 9), Vector2i(17, 11), Vector2i(25, 11)]

## Where the bribe_official field site stands, in front of the painted Civic Hall
## records window. Kept as a named cell because the navigation tests assert the
## player can actually reach it.
const PERMIT_OFFICE_CELL := Vector2i(8, 8)
## The temple steps. Sister Calyx's reading replaced the flavour-text examine
## that used to sit here; its line about the unlatched garden gate moved into
## the rite's blurb.
const TEMPLE_CELL := Vector2i(24, 9)

var _solid: Dictionary = {}

func _ready() -> void:
	_lay_out()
	_build_collision()
	_furnish()
	build_nav(COLS, ROWS, func(x: int, y: int) -> bool:
		return _solid.has(Vector2i(x, y)))

func _lay_out() -> void:
	for x in COLS:
		_solid[Vector2i(x, 0)] = true
		if x not in SOUTH_EXIT_COLS:
			_solid[Vector2i(x, ROWS - 1)] = true
	for y in ROWS:
		_solid[Vector2i(0, y)] = true
		_solid[Vector2i(COLS - 1, y)] = true

	# Civic hall, temple, archive kiosks, and the temple garden hedges.
	_fill_rect(Rect2i(1, 1, 12, 7))
	_fill_rect(Rect2i(20, 1, 11, 8))
	_fill_rect(Rect2i(1, 10, 7, 3))
	_fill_rect(Rect2i(9, 10, 4, 3))
	_fill_rect(Rect2i(20, 9, 11, 1))
	_fill_rect(Rect2i(20, 13, 5, 1))
	_fill_rect(Rect2i(28, 13, 3, 1))
	_fill_rect(Rect2i(20, 9, 1, 5))
	_fill_rect(Rect2i(30, 9, 1, 5))

	# The painted canal occupies four full grid rows. The prototype blocked only
	# its north edge, so the player could step into the water below it. Keep the
	# west footbridge and main avenue open through the complete water band.
	for y in range(CANAL_ROW, CANAL_ROW + 4):
		for x in COLS:
			if x not in CANAL_CROSSINGS:
				_solid[Vector2i(x, y)] = true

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
	_door(world_of(SQUARE_EXIT_CELL), &"central_square", &"from_quarter", &"down")

	_field_site(world_of(PERMIT_OFFICE_CELL), &"permit_office")
	_town_rite(world_of(TEMPLE_CELL), &"temple_reading")
	_examine(world_of(Vector2i(10, 9)), "Check the archive annex",
		"The public archive slot is empty. A torn docket bears Mara Venn's permit number.")

	_spawn(world_of(FROM_SQUARE_CELL), &"from_square", "up")
	_spawn(world_of(FROM_SQUARE_CELL), &"start", "up")
	_add_ambient_markers()

func square_exit_world() -> Vector2:
	return world_of(SQUARE_EXIT_CELL)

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

func permit_office_world() -> Vector2:
	return world_of(PERMIT_OFFICE_CELL)

func permit_office_cell() -> Vector2i:
	return PERMIT_OFFICE_CELL

func temple_world() -> Vector2:
	return world_of(TEMPLE_CELL)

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
