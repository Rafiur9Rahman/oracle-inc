extends Room
## The Lantern Market — the walkable street outside the oracle shop. Placeholder
## greybox built to the same standard as the shop: tiles + wall collision from a
## generated layout, AStarGrid2D nav, named spawns. No NPCs yet (M15).

const T := 16
const COLS := 26
const ROWS := 16

const DOOR := preload("res://scenes/world/door.tscn")
const INTER := preload("res://scenes/world/interactable.tscn")
const INFORMANT := preload("res://scenes/npcs/informant.tscn")

const A_COBBLE := Vector2i(0, 0)
const A_COBBLE_ALT := Vector2i(1, 0)
const A_WALL := Vector2i(2, 0)
const A_CAP := Vector2i(3, 0)
const A_STALL := Vector2i(1, 1)
const A_CRATE := Vector2i(2, 1)
const A_BARREL := Vector2i(3, 1)
const A_LAMP := Vector2i(0, 2)
const A_PLANTER := Vector2i(1, 2)
const A_DOOR := Vector2i(2, 2)

## Cell -> atlas coord for every solid tile. Absence = walkable cobbles.
var _solid: Dictionary = {}

## The 4-wide gap in the bottom wall that leads back to the shop.
const GAP := [11, 12, 13, 14]

## Home cells for the ambient street NPCs (MarketNpcSystem). Each must be open
## cobbles — see _lay_out() for what is solid.
const AMBIENT_HOMES := [Vector2i(8, 10), Vector2i(16, 7), Vector2i(20, 11)]

## Where the street informant loiters (M15b). Open cobbles against the east edge,
## reachable straight up column 23 from the open street.
const INFORMANT_CELL := Vector2i(23, 11)

func _ready() -> void:
	_lay_out()
	_paint()
	_furnish()
	build_nav(COLS, ROWS, func(x: int, y: int) -> bool:
		return _solid.has(Vector2i(x, y)))

func _lay_out() -> void:
	# buildings along the top, a frame down both sides
	for x in COLS:
		_solid[Vector2i(x, 0)] = A_WALL
		_solid[Vector2i(x, 1)] = A_CAP
	for y in ROWS:
		_solid[Vector2i(0, y)] = A_WALL
		_solid[Vector2i(COLS - 1, y)] = A_WALL
	# bottom wall, minus the shop gap
	for x in COLS:
		if x not in GAP:
			_solid[Vector2i(x, ROWS - 2)] = A_CAP
			_solid[Vector2i(x, ROWS - 1)] = A_WALL
	# three market stalls along the top walkway
	for sx in [3, 11, 19]:
		for i in 4:
			_solid[Vector2i(sx + i, 3)] = A_STALL
		_solid[Vector2i(sx, 4)] = A_CRATE
		_solid[Vector2i(sx + 3, 4)] = A_BARREL
	# lamp posts and planters dotting the open street
	for c in [Vector2i(6, 12), Vector2i(19, 12), Vector2i(12, 7)]:
		_solid[c] = A_LAMP
	for c in [Vector2i(3, 9), Vector2i(22, 9), Vector2i(16, 10)]:
		_solid[c] = A_PLANTER

func _paint() -> void:
	var tiles: TileMapLayer = $Tiles
	var walls: StaticBody2D = $Walls
	for y in ROWS:
		for x in COLS:
			var cell := Vector2i(x, y)
			var atlas: Vector2i = A_COBBLE if (x + y) % 2 == 0 else A_COBBLE_ALT
			if _solid.has(cell):
				atlas = _solid[cell]
			tiles.set_cell(cell, 0, atlas)
			if _solid.has(cell):
				var cs := CollisionShape2D.new()
				var shape := RectangleShape2D.new()
				shape.size = Vector2(T, T)
				cs.shape = shape
				cs.position = Vector2(x * T + T * 0.5, y * T + T * 0.5)
				walls.add_child(cs)
	# hint the shop entrance in the gap
	for x in [12, 13]:
		tiles.set_cell(Vector2i(x, ROWS - 2), 0, A_DOOR)

func _furnish() -> void:
	var gap_x := 12.5 * T  # centre of the shop gap

	var back := DOOR.instantiate()
	back.target_location = &"oracle_shop"
	back.target_spawn = &"from_street"
	back.enter_facing = &"up"
	back.position = Vector2(gap_x, (ROWS - 2) * T + T * 0.5)
	add_child(back)

	_examine(Vector2(5 * T, 4 * T + 6), "Look over the produce stall",
		"Mara Venn's bread stall. Loaves out, no baker in sight — she keeps strange hours since the permit trouble.")
	_examine(Vector2(13 * T, 4 * T + 6), "Read the market notice board",
		"LANTERN MARKET\n\nPermit hearings resume Thursday.\n\nThe harbour road is closed for repairs.\n\nA reward is posted for word of the missing archivist.")
	_examine(Vector2(12 * T + T * 0.5, 8 * T), "Touch the lamp post",
		"The lamplighter's ladder leans against it, unattended. The wick is already trimmed for the night.")

	_spawn(Vector2(gap_x, (ROWS - 4) * T + T * 0.5), &"from_shop", "up")
	_spawn(Vector2(12 * T, 9 * T), &"start", "down")

	for i in AMBIENT_HOMES.size():
		var m := Marker2D.new()
		m.name = "ambient_%d" % i
		m.position = Vector2(AMBIENT_HOMES[i]) * T + Vector2(T, T) * 0.5
		$AmbientSpawns.add_child(m)

	var informant := INFORMANT.instantiate()
	informant.position = Vector2(INFORMANT_CELL) * T + Vector2(T, T) * 0.5
	add_child(informant)

func _examine(pos: Vector2, label: String, body: String) -> void:
	var i := INTER.instantiate()
	i.prompt = label
	i.lines = body
	i.position = pos
	add_child(i)

func _spawn(pos: Vector2, id: StringName, face: String) -> void:
	var s := SpawnPoint.new()
	s.name = String(id)
	s.facing = face
	s.position = pos
	$Spawns.add_child(s)
