extends Control
## The Prophecies ledger tab: accepted clients still needing a reading, and the
## prophecies already sealed (sentence, due week, status).

func _ready() -> void:
	EventBus.prophecy_sealed.connect(func(_id: StringName) -> void: _rebuild())
	EventBus.appointments_changed.connect(_rebuild)
	EventBus.phase_advanced.connect(func(_w: int, _p: int) -> void: _rebuild())
	EventBus.prophecy_resolved.connect(func(_id: StringName, _r: Dictionary) -> void: _rebuild())
	EventBus.informant_intel_bought.connect(func(_id: StringName) -> void: _rebuild())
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
	elif InformantSystem.has_dossier(GameState.campaign, p.id):
		_add_dossier(col, p)

	%List.add_child(frame)

## The informant's dossier: the reading the ledger otherwise drops after sealing —
## Difficulty and Exposure as bands (never raw decimals, §15), plus the current
## odds. Only shown for a prophecy the player has paid the informant for.
func _add_dossier(col: VBoxContainer, p: ProphecyInstance) -> void:
	var c := GameState.campaign
	var d := InformantSystem.dossier(c, p.id)
	var difficulty := ""
	var exposure := ""
	var odds := 0
	var taken := ""

	if d.get("legacy", false):
		# Bought before readings were recorded: no snapshot exists, so show the
		# live reading rather than invent a moment that was never saved.
		var world := c.world_view()
		var bands := {}
		for r in ProphecyBuilder.reading(p, world):
			bands[r["name"]] = r["band"]
		difficulty = str(bands.get("Difficulty", "?"))
		exposure = str(bands.get("Exposure risk", "?"))
		odds = int(round(ProphecySystem.estimate(p, world) * 100.0))
		taken = "as things stand"
	else:
		difficulty = str(d.get("difficulty", "?"))
		exposure = str(d.get("exposure", "?"))
		odds = int(round(float(d.get("odds", 0.0)) * 100.0))
		taken = "week %d, %s" % [
			int(d.get("week", c.week)),
			TimeSystem.phase_name(int(d.get("phase", 0))),
		]

	col.add_child(HSeparator.new())
	var head := Label.new()
	head.text = "The word around town  (%s)" % taken
	head.add_theme_color_override("font_color", Color(0.5647, 0.4392, 0.7))
	head.add_theme_font_size_override("font_size", 13)
	col.add_child(head)

	var body := Label.new()
	var line := "Difficulty %s   ·   Exposure %s   ·   odds ≈ %d%%" % [
		difficulty, exposure, odds,
	]
	# A frozen reading that events have overtaken should say so, or the player
	# will read a stale number as current.
	if InformantSystem.is_stale(c, p.id):
		line += "   ·   out of date"
	body.text = line
	body.add_theme_color_override("font_color", Color(0.5647, 0.4392, 0.7))
	body.add_theme_font_size_override("font_size", 13)
	col.add_child(body)
