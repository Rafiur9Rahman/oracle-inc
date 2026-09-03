extends Room
## The walkable oracle shop — a 22x14 tile room laid out to match the approval
## concept (docs/concept/shop_concept.png). Tiles + wall collision are painted
## from LAYOUT; interactables / doors / spawns are placed by _furnish().

const T := 16
const SOLID := "#="
const LAYOUT := [
	"######################",
	"#....................#",
	"#....................#",
	"#......======........#",
	"#......======........#",
	"#......======........#",
	"#......||||||........#",
	"#......|....|.......  ",
	"#......|....|.......  ",
	"#......||||||........#",
	"#.......~~~~.........#",
	"#.......~~~~.........#",
	"#........mm..........#",
	"##########..##########",
]

const DOOR := preload("res://scenes/world/door.tscn")
const INTER := preload("res://scenes/world/interactable.tscn")

func _ready() -> void:
	_paint()
	_furnish()
	build_nav(22, 14, func(x: int, y: int) -> bool:
		if y >= LAYOUT.size() or x >= LAYOUT[y].length():
			return true
		return SOLID.contains(LAYOUT[y][x]))
	register_seats([Vector2i(2, 7), Vector2i(3, 7), Vector2i(2, 8), Vector2i(3, 8)])

## Where a client stands just inside the front door.
func entrance_world() -> Vector2:
	return Vector2(168, 184)

## The client's side of the consultation desk.
func desk_world() -> Vector2:
	return Vector2(152, 104)

## Where a departing client walks to leave.
func exit_world() -> Vector2:
	return Vector2(168, 208)

func _paint() -> void:
	var tiles: TileMapLayer = $Tiles
	var walls: StaticBody2D = $Walls
	for y in LAYOUT.size():
		var line: String = LAYOUT[y]
		for x in line.length():
			var ch: String = line[x]
			tiles.set_cell(Vector2i(x, y), 0, _atlas(ch))
			if SOLID.contains(ch):
				var cs := CollisionShape2D.new()
				var shape := RectangleShape2D.new()
				shape.size = Vector2(T, T)
				cs.shape = shape
				cs.position = Vector2(x * T + T * 0.5, y * T + T * 0.5)
				walls.add_child(cs)

func _atlas(ch: String) -> Vector2i:
	match ch:
		"#": return Vector2i(2, 0)
		"=": return Vector2i(1, 2)
		"~": return Vector2i(0, 1)
		"|": return Vector2i(1, 1)
		"m": return Vector2i(2, 1)
	return Vector2i(0, 0)

func _furnish() -> void:
	_door(Vector2(168, 214), &"street_greybox", &"from_shop", &"up")
	_door(Vector2(340, 120), &"back_room", &"from_shop", &"left")

	_inter(Vector2(152, 88), "Open the ledger", &"prophecies")
	_inter(Vector2(120, 88), "Gaze into the crystal lens", &"prophecies")
	_inter(Vector2(56, 40), "Read the notice board", &"appointments")
	_inter(Vector2(264, 40), "Study the city map", &"city")
	_inter(Vector2(296, 56), "Check the evidence drawer", &"company")
	_inter(Vector2(296, 168), "Open the coin box", &"company")

	var shop_sign := INTER.instantiate()
	shop_sign.kind = "toggle_shop"
	shop_sign.position = Vector2(216, 200)
	add_child(shop_sign)

	_spawn(Vector2(168, 168), &"start", "down")
	_spawn(Vector2(168, 200), &"from_street", "up")
	_spawn(Vector2(312, 120), &"from_back", "left")

func _door(pos: Vector2, loc: StringName, spawn_id: StringName, face: StringName) -> void:
	var d := DOOR.instantiate()
	d.target_location = loc
	d.target_spawn = spawn_id
	d.enter_facing = face
	d.position = pos
	add_child(d)

func _inter(pos: Vector2, label: String, route: StringName) -> void:
	var i := INTER.instantiate()
	i.prompt = label
	i.route = route
	i.position = pos
	add_child(i)

func _spawn(pos: Vector2, id: StringName, face: String) -> void:
	var s := SpawnPoint.new()
	s.name = id
	s.facing = face
	s.position = pos
	$Spawns.add_child(s)
