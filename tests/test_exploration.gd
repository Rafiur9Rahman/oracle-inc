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
	ExplorationSystem.set_location(&"shop_greybox")
	ExplorationSystem.set_location(&"shop_greybox")  # no-op
	ExplorationSystem.set_location(&"street_greybox")
	EventBus.location_changed.disconnect(cb)
	_check(seen == [&"shop_greybox", &"street_greybox"], "location_changed should fire only on real changes; got %s" % [seen])
