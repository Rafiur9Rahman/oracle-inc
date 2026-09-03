class_name ExplorationSystem
extends RefCounted
## Global exploration state: the movement-lock stack and the current location.
## Static, like ContentDB. game_root.reset() clears it on a new game / load.
##
## Movement is locked whenever any tag is held. Tags: &"dialogue", &"menu",
## &"cutscene", &"transition", &"event". Always pair push_lock with pop_lock in
## the same object; force_unlock() is the safety net a test asserts on.

static var _locks: Array[StringName] = []
static var current_location: StringName = &""

static func reset() -> void:
	var was_locked := not _locks.is_empty()
	_locks.clear()
	current_location = &""
	if was_locked:
		EventBus.movement_lock_changed.emit(false)

static func push_lock(tag: StringName) -> void:
	var was_empty := _locks.is_empty()
	if not _locks.has(tag):
		_locks.append(tag)
	if was_empty:
		EventBus.movement_lock_changed.emit(true)

static func pop_lock(tag: StringName) -> void:
	if not _locks.has(tag):
		return
	_locks.erase(tag)
	if _locks.is_empty():
		EventBus.movement_lock_changed.emit(false)

static func force_unlock() -> void:
	if _locks.is_empty():
		return
	_locks.clear()
	EventBus.movement_lock_changed.emit(false)

static func is_locked() -> bool:
	return not _locks.is_empty()

static func held_tags() -> Array[StringName]:
	return _locks.duplicate()

static func set_location(id: StringName) -> void:
	if current_location == id:
		return
	current_location = id
	EventBus.location_changed.emit(id)
