extends Room
## Small private room behind the shop: a bed (rest / advance the phase) and the
## way back to the shop.

const T := 16
const LAYOUT := [
	"############",
	"#..........#",
	"#..bb......#",
	"#..bb......#",
	"#..........#",
	"#..........#",
	"#.........  ",
	"############",
]
const DOOR := preload("res://scenes/world/door.tscn")
const INTER := preload("res://scenes/world/interactable.tscn")

func _ready() -> void:
	var tiles: TileMapLayer = $Tiles
	var walls: StaticBody2D = $Walls
	for y in LAYOUT.size():
		for x in LAYOUT[y].length():
			var ch: String = LAYOUT[y][x]
			tiles.set_cell(Vector2i(x, y), 0, Vector2i(2, 0) if ch == "#" else (Vector2i(1, 0) if ch == "b" else Vector2i(0, 0)))
			if ch == "#":
				var cs := CollisionShape2D.new()
				var shape := RectangleShape2D.new()
				shape.size = Vector2(T, T)
				cs.shape = shape
				cs.position = Vector2(x * T + T * 0.5, y * T + T * 0.5)
				walls.add_child(cs)

	var d := DOOR.instantiate()
	d.target_location = &"oracle_shop"
	d.target_spawn = &"from_back"
	d.enter_facing = &"left"
	d.position = Vector2(180, 104)
	add_child(d)

	var bed := INTER.instantiate()
	bed.kind = "advance_time"
	bed.prompt = "Rest until the next part of the day"
	bed.position = Vector2(56, 44)
	add_child(bed)

	var s := SpawnPoint.new()
	s.name = &"from_shop"
	s.facing = "right"
	s.position = Vector2(160, 104)
	$Spawns.add_child(s)

	# No NPC paths in here, so this room went without a nav grid until M20d.
	# It now builds one from the same LAYOUT the collision comes from, so the
	# whole-room reachability check in test_navigation covers this room too
	# instead of skipping it. Nothing at runtime paths through it; this is a
	# safety net, not a behaviour change.
	build_nav(LAYOUT[0].length(), LAYOUT.size(), func(x: int, y: int) -> bool:
		return LAYOUT[y][x] == "#")
