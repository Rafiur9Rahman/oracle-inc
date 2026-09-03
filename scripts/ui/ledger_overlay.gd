extends CanvasLayer
## The ledger: a parchment overlay with the five diegetic tabs, hosting the
## existing management panels unchanged. Opened by walking to a shop object.
## Holds a &"menu" movement lock while open; frees itself on close.

const APPOINTMENTS_PANEL := preload("res://scenes/appointment/appointments_panel.tscn")
const PROPHECIES_PANEL := preload("res://scenes/prophecy_builder/prophecies_panel.tscn")
const PROPHECY_BUILDER := preload("res://scenes/prophecy_builder/prophecy_builder_panel.tscn")
const OPERATIONS_PANEL := preload("res://scenes/operations/operations_panel.tscn")
const COMPANY_PANEL := preload("res://scenes/company/company_panel.tscn")
const ARCHIVE_PANEL := preload("res://scenes/archive/archive_panel.tscn")
const TABS: Array[StringName] = [&"appointments", &"prophecies", &"city", &"company", &"archive"]

var _open := false

func _ready() -> void:
	for t in TABS:
		_tab_button(t).pressed.connect(_show_tab.bind(t))
	%CloseButton.pressed.connect(close)
	Fx.fade_in(%Root, 0.12)

func open(route: StringName) -> void:
	_lock()
	_show_tab(route if TABS.has(route) else &"appointments")

func open_builder(client_id: StringName) -> void:
	_lock()
	_open_builder(client_id)

func _lock() -> void:
	if not _open:
		_open = true
		ExplorationSystem.push_lock(&"menu")

func close() -> void:
	if _open:
		_open = false
		ExplorationSystem.pop_lock(&"menu")
	queue_free()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause_menu"):
		close()
		get_viewport().set_input_as_handled()

func _tab_button(t: StringName) -> Button:
	return get_node("%" + String(t).capitalize() + "Tab")

func _show_tab(t: StringName) -> void:
	for child in %ContextArea.get_children():
		child.queue_free()
	var panel: Control
	match t:
		&"appointments": panel = APPOINTMENTS_PANEL.instantiate()
		&"prophecies": panel = PROPHECIES_PANEL.instantiate()
		&"city": panel = OPERATIONS_PANEL.instantiate()
		&"company": panel = COMPANY_PANEL.instantiate()
		&"archive": panel = ARCHIVE_PANEL.instantiate()
	%ContextArea.add_child(panel)
	%Title.text = String(t).capitalize()
	for tab in TABS:
		_tab_button(tab).button_pressed = (tab == t)

func _open_builder(client_id: StringName) -> void:
	for child in %ContextArea.get_children():
		child.queue_free()
	for tab in TABS:
		_tab_button(tab).button_pressed = false
	var builder := PROPHECY_BUILDER.instantiate()
	%ContextArea.add_child(builder)
	builder.setup(client_id)
	%Title.text = "The reading"
	builder.finished.connect(func() -> void: _show_tab(&"prophecies"))
