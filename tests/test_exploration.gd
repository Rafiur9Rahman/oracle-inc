extends RefCounted
## M11: the movement-lock stack and location tracking (pure logic).

var failures: Array[String] = []
var _lock_events: Array = []

func run() -> Array[String]:
	failures.clear()
	ExplorationSystem.reset()
	EventBus.movement_lock_changed.connect(_on_lock)
	_nested_locks()
	_force_unlock_restores()
	_reset_clears_and_notifies()
	_location_changes_emit_once()
	_location_names_and_door_prompts_are_readable()
	EventBus.movement_lock_changed.disconnect(_on_lock)
	return failures

func _check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)

func _on_lock(locked: bool) -> void:
	_lock_events.append(locked)

func _nested_locks() -> void:
	ExplorationSystem.reset()
	_lock_events.clear()
	ExplorationSystem.push_lock(&"dialogue")
	ExplorationSystem.push_lock(&"menu")
	ExplorationSystem.push_lock(&"dialogue")  # duplicate tag ignored
	_check(ExplorationSystem.is_locked(), "should be locked with tags held")
	ExplorationSystem.pop_lock(&"dialogue")
	_check(ExplorationSystem.is_locked(), "still locked while another tag is held")
	ExplorationSystem.pop_lock(&"menu")
	_check(not ExplorationSystem.is_locked(), "unlocked once all tags released")
	_check(_lock_events == [true, false], "movement_lock_changed should fire once true, once false; got %s" % [_lock_events])

func _force_unlock_restores() -> void:
	ExplorationSystem.reset()
	_lock_events.clear()
	ExplorationSystem.push_lock(&"cutscene")
	ExplorationSystem.push_lock(&"transition")
	ExplorationSystem.force_unlock()
	_check(not ExplorationSystem.is_locked(), "force_unlock must always clear the stack")
	_check(_lock_events == [true, false], "force_unlock should emit a single false")
	ExplorationSystem.force_unlock()  # idempotent
	_check(_lock_events == [true, false], "a redundant force_unlock should not re-emit")

func _reset_clears_and_notifies() -> void:
	ExplorationSystem.push_lock(&"menu")
	_lock_events.clear()
	ExplorationSystem.reset()
	_check(not ExplorationSystem.is_locked() and String(ExplorationSystem.current_location).is_empty(),
		"reset should clear locks and location")
	_check(_lock_events == [false], "reset while locked should emit false")

func _location_changes_emit_once() -> void:
	ExplorationSystem.reset()
	var seen: Array = []
	var cb := func(id: StringName) -> void: seen.append(id)
	EventBus.location_changed.connect(cb)
	ExplorationSystem.set_location(&"oracle_shop")
	ExplorationSystem.set_location(&"oracle_shop")  # no-op
	ExplorationSystem.set_location(&"lantern_market")
	EventBus.location_changed.disconnect(cb)
	_check(seen == [&"oracle_shop", &"lantern_market"], "location_changed should fire only on real changes; got %s" % [seen])

func _location_names_and_door_prompts_are_readable() -> void:
	_check(Room.display_name_for(&"civic_temple_quarter") == "Civic & Temple Quarter",
		"known locations should use their authored display names")
	_check(Room.display_name_for(&"future_district") == "Future District",
		"unknown location ids should fall back to a readable title")
	var door := load("res://scenes/world/door.tscn").instantiate() as Door
	door.target_location = &"central_square"
	_check(door.get_prompt() == "Travel to Central Square",
		"door prompt should name its destination")
	_check((door.collision_layer & 4) != 0,
		"doors should be visible to the player's interaction probe")
	door.free()
