class_name Room
extends Node2D
## Root of a walkable location. `bounds` clamps the camera; `Spawns` holds the
## named entry markers.

@export var location_id: StringName
@export var bounds: Rect2 = Rect2(0, 0, 320, 180)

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
