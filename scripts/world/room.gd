class_name Room
extends Node2D
## Root of a walkable location. `bounds` clamps the camera; `Spawns` holds the
## named entry markers. Subclasses that host NPCs also build the nav grid.

const CELL := 16

@export var location_id: StringName
@export var bounds: Rect2 = Rect2(0, 0, 320, 180)

var _astar := AStarGrid2D.new()
var _seats: Array[Vector2i] = []
var _taken: Dictionary = {}   ## "x,y" -> true

func build_nav(cols: int, rows: int, is_solid: Callable) -> void:
	_astar.region = Rect2i(0, 0, cols, rows)
	_astar.cell_size = Vector2(CELL, CELL)
	_astar.offset = Vector2(CELL, CELL) * 0.5
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	_astar.update()
	for y in rows:
		for x in cols:
			_astar.set_point_solid(Vector2i(x, y), bool(is_solid.call(x, y)))

func cell_of(w: Vector2) -> Vector2i:
	return Vector2i(floori(w.x / CELL), floori(w.y / CELL))

func world_of(c: Vector2i) -> Vector2:
	return Vector2(c.x * CELL + CELL * 0.5, c.y * CELL + CELL * 0.5)

## World-space waypoints from `from_w` toward `to_w`, routing around solids.
func nav_path(from_w: Vector2, to_w: Vector2) -> PackedVector2Array:
	if _astar.region.size == Vector2i.ZERO:
		return PackedVector2Array([to_w])
	var a := cell_of(from_w)
	var b := cell_of(to_w)
	if _astar.is_in_boundsv(b) and _astar.is_point_solid(b):
		b = _nearest_open(b)
	if not _astar.is_in_boundsv(a) or not _astar.is_in_boundsv(b):
		return PackedVector2Array([to_w])
	var p := _astar.get_point_path(a, b)
	return p if not p.is_empty() else PackedVector2Array([to_w])

func set_temp_solid(c: Vector2i, solid: bool) -> void:
	if _astar.region.size != Vector2i.ZERO and _astar.is_in_boundsv(c):
		_astar.set_point_solid(c, solid)

## True if `c` is inside the nav region and currently free (static + temp solids).
func is_walkable(c: Vector2i) -> bool:
	return (_astar.region.size != Vector2i.ZERO
		and _astar.is_in_boundsv(c)
		and not _astar.is_point_solid(c))

func register_seats(cells: Array) -> void:
	_seats.assign(cells)

func take_seat() -> Vector2i:
	for s: Vector2i in _seats:
		if not _taken.has("%d,%d" % [s.x, s.y]):
			_taken["%d,%d" % [s.x, s.y]] = true
			return s
	return Vector2i(-1, -1)

func claim_seat(c: Vector2i) -> void:
	if c.x >= 0:
		_taken["%d,%d" % [c.x, c.y]] = true

func release_seat(c: Vector2i) -> void:
	_taken.erase("%d,%d" % [c.x, c.y])

func _nearest_open(c: Vector2i) -> Vector2i:
	for r in range(1, 6):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var n := c + Vector2i(dx, dy)
				if _astar.is_in_boundsv(n) and not _astar.is_point_solid(n):
					return n
	return c

func spawn(spawn_id: StringName) -> SpawnPoint:
	var spawns := get_node_or_null(^"Spawns")
	if spawns == null:
		return null
	var m := spawns.get_node_or_null(NodePath(String(spawn_id)))
	if m is SpawnPoint:
		return m
	for child in spawns.get_children():
		if child is SpawnPoint:
			return child
	return null
