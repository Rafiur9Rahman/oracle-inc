extends Control
## The Prophecies ledger tab: accepted clients still needing a reading, and the
## prophecies already sealed (sentence, due week, status).

func _ready() -> void:
	EventBus.prophecy_sealed.connect(func(_id: StringName) -> void: _rebuild())
	EventBus.appointments_changed.connect(_rebuild)
	EventBus.phase_advanced.connect(func(_w: int, _p: int) -> void: _rebuild())
	EventBus.prophecy_resolved.connect(func(_id: StringName, _r: Dictionary) -> void: _rebuild())
	_rebuild()

func _rebuild() -> void:
	var c := GameState.campaign
	if c == null:
		return
	for child in %List.get_children():
		child.queue_free()

	var waiting := c.appointments.filter(func(a: Appointment) -> bool:
		return a.status == &"accepted" and String(a.prophecy_id).is_empty())
	for a in waiting:
		_add_waiting_row(a)

	for p in c.prophecies:
		_add_prophecy_row(p)

	if waiting.is_empty() and c.prophecies.is_empty():
		var empty := Label.new()
		empty.text = "No prophecies yet. Accept a client, then read for them."
		%List.add_child(empty)

func _add_waiting_row(a: Appointment) -> void:
	var cd := ContentDB.client(a.client_id)
	var frame := PanelContainer.new()
	frame.theme_type_variation = &"WoodPanel"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	frame.add_child(row)
	var label := Label.new()
	label.text = "%s is waiting for a reading." % cd.display_name
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var btn := Button.new()
	btn.text = "Read the cards"
	btn.pressed.connect(func() -> void: EventBus.build_prophecy_requested.emit(a.client_id))
	row.add_child(btn)
	%List.add_child(frame)

func _add_prophecy_row(p: ProphecyInstance) -> void:
	var frame := PanelContainer.new()
	frame.theme_type_variation = &"WoodPanel"
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	frame.add_child(col)

	var sentence := Label.new()
	sentence.text = ProphecyBuilder.compose_sentence(p)
	sentence.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(sentence)

	var meta := Label.new()
	var conf := ContentDB.confidence(p.confidence_id)
	meta.text = "Stated as %s   ·   due week %d   ·   %s" % [
		conf.display if conf != null else "?", p.due_week, String(p.status).capitalize(),
	]
	meta.add_theme_color_override("font_color", Color(0.6118, 0.5373, 0.3961))
	meta.add_theme_font_size_override("font_size", 13)
	col.add_child(meta)

	if not p.report.is_empty():
		var verdict := Label.new()
		verdict.text = "Verdict: %s" % ResolutionReport.verdict_label(StringName(p.report.get("verdict", "")))
		verdict.add_theme_color_override("font_color", Color(0.8392, 0.6588, 0.2941))
		col.add_child(verdict)

	%List.add_child(frame)
