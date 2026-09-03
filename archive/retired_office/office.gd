extends Control
## The office: persistent top bar, a swappable context area, five ledger tabs,
## and the advance-phase control. Only the Appointments tab is functional in M3.

const APPOINTMENTS_PANEL := preload("res://scenes/appointment/appointments_panel.tscn")
const PROPHECIES_PANEL := preload("res://scenes/prophecy_builder/prophecies_panel.tscn")
const PROPHECY_BUILDER := preload("res://scenes/prophecy_builder/prophecy_builder_panel.tscn")
const OPERATIONS_PANEL := preload("res://scenes/operations/operations_panel.tscn")
const COMPANY_PANEL := preload("res://scenes/company/company_panel.tscn")
const ARCHIVE_PANEL := preload("res://scenes/archive/archive_panel.tscn")
const RESOLUTION_DIALOG := preload("res://scenes/resolution/resolution_dialog.tscn")
const EVENT_DIALOG := preload("res://scenes/event/event_dialog.tscn")
const PAUSE_MENU := preload("res://scenes/shared/pause_menu.tscn")
const PLACEHOLDER_PANEL := preload("res://scenes/shared/placeholder_panel.tscn")
const TABS: Array[StringName] = [&"appointments", &"prophecies", &"city", &"company", &"archive"]

var _current: StringName = &"appointments"

func _ready() -> void:
	if GameState.campaign == null:
		get_tree().change_scene_to_file("res://scenes/main_menu/main_menu.tscn")
		return

	AppointmentSystem.open_week(GameState.campaign)
	add_child(RESOLUTION_DIALOG.instantiate())
	add_child(EVENT_DIALOG.instantiate())
	add_child(PAUSE_MENU.instantiate())

	for t in TABS:
		_tab_button(t).pressed.connect(_show_tab.bind(t))
	%AdvanceButton.pressed.connect(_on_advance)
	%MenuButton.pressed.connect(_on_menu)

	EventBus.phase_advanced.connect(_on_phase_advanced)
	EventBus.scenario_ended.connect(_on_scenario_ended)
	EventBus.appointments_changed.connect(_refresh_chrome)
	EventBus.build_prophecy_requested.connect(_open_builder)
	EventBus.prophecy_sealed.connect(func(_id: StringName) -> void: _refresh_chrome())
	EventBus.event_triggered.connect(func(_id: StringName) -> void: _refresh_chrome())
	EventBus.event_resolved.connect(func(_id: StringName, _c: StringName) -> void: _refresh_chrome())

	_show_tab(&"appointments")
	_refresh_chrome()
	Fx.fade_in(self, 0.2)
	_tab_button(&"appointments").grab_focus()

func _tab_button(t: StringName) -> Button:
	return get_node("%" + String(t).capitalize() + "Tab")

func _on_phase_advanced(_w: int, _p: int) -> void:
	AppointmentSystem.open_week(GameState.campaign)
	_refresh_chrome()

func _show_tab(t: StringName) -> void:
	_current = t
	for child in %ContextArea.get_children():
		child.queue_free()
	var panel: Control
	match t:
		&"appointments": panel = APPOINTMENTS_PANEL.instantiate()
		&"prophecies": panel = PROPHECIES_PANEL.instantiate()
		&"city": panel = OPERATIONS_PANEL.instantiate()
		&"company": panel = COMPANY_PANEL.instantiate()
		&"archive": panel = ARCHIVE_PANEL.instantiate()
		_:
			panel = PLACEHOLDER_PANEL.instantiate()
			panel.set_tab(t)
	%ContextArea.add_child(panel)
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
	builder.finished.connect(func() -> void: _show_tab(&"prophecies"))

func _on_scenario_ended(_ending_id: StringName) -> void:
	_refresh_chrome()
	get_tree().create_timer(0.05).timeout.connect(func() -> void:
		get_tree().change_scene_to_file("res://scenes/ending/ending_screen.tscn"))

func _refresh_chrome() -> void:
	var c := GameState.campaign
	var active := AppointmentSystem.active_count(c)
	_tab_button(&"appointments").text = "Appointments" if active == 0 else "Appointments (%d)" % active
	var event_pending := not String(EventSystem.pending(c)).is_empty()
	if c.ended:
		%AdvanceButton.disabled = true
		%AdvanceButton.text = "Scenario ended"
	elif event_pending:
		%AdvanceButton.disabled = true
		%AdvanceButton.text = "Attend to your visitor…"
	else:
		%AdvanceButton.disabled = false
		var next_phase := (c.phase + 1) % TimeSystem.PHASE_COUNT
		%AdvanceButton.text = "Advance  ▸  %s" % TimeSystem.phase_name(next_phase)

func _on_advance() -> void:
	var c := GameState.campaign
	if not c.ended and String(EventSystem.pending(c)).is_empty():
		TimeSystem.advance_phase(c)

func _on_menu() -> void:
	GameState.reset()
	EventBus.returned_to_menu.emit()
	get_tree().change_scene_to_file("res://scenes/main_menu/main_menu.tscn")
