extends RefCounted
## M12: the ledger overlay opens the right panel per route, holds a menu lock,
## and restores control on close. Runs in the scene tree (needs nodes).

var failures: Array[String] = []

func run() -> Array[String]:
	failures.clear()
	ContentDB.ensure_loaded()
	GameState.new_game(1)
	ExplorationSystem.reset()
	await _each_route_opens_its_panel()
	await _close_restores_control()
	GameState.reset()
	return failures

func _check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)

func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree

func _mount() -> CanvasLayer:
	var o: CanvasLayer = load("res://scenes/shared/ledger_overlay.tscn").instantiate()
	_tree().root.add_child(o)
	await _tree().process_frame
	return o

func _panel_name(o: CanvasLayer) -> String:
	var area := o.get_node("Root/Frame/Column/ContextArea")
	return area.get_child(0).name if area.get_child_count() > 0 else ""

func _each_route_opens_its_panel() -> void:
	var expected := {
		&"appointments": "AppointmentsPanel",
		&"prophecies": "PropheciesPanel",
		&"city": "OperationsPanel",
		&"company": "CompanyPanel",
		&"archive": "ArchivePanel",
	}
	for route in expected:
		ExplorationSystem.reset()
		var o := await _mount()
		o.open(route)
		await _tree().process_frame
		_check(_panel_name(o) == expected[route],
			"route %s opened '%s', expected %s" % [route, _panel_name(o), expected[route]])
		_check(ExplorationSystem.held_tags().has(&"menu"), "route %s did not hold a menu lock" % route)
		o.close()
		await _tree().process_frame

func _close_restores_control() -> void:
	ExplorationSystem.reset()
	var o := await _mount()
	o.open(&"company")
	await _tree().process_frame
	_check(ExplorationSystem.is_locked(), "ledger should lock movement while open")
	o.close()
	await _tree().process_frame
	_check(not ExplorationSystem.is_locked(), "closing the ledger must restore control")
	_check(not is_instance_valid(o) or o.is_queued_for_deletion(), "ledger overlay should free itself on close")
