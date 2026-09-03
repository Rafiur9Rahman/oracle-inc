extends Control
## The Archive tab: every resolved prophecy with its causal breakdown.

func _ready() -> void:
	EventBus.prophecy_resolved.connect(func(_id: StringName, _r: Dictionary) -> void: _rebuild())
	_rebuild()

func _rebuild() -> void:
	var c := GameState.campaign
	if c == null:
		return
	for child in %List.get_children():
		child.queue_free()

	var resolved := c.prophecies.filter(func(p: ProphecyInstance) -> bool: return p.status == &"resolved")
	if resolved.is_empty():
		var empty := Label.new()
		empty.text = "Nothing resolved yet."
		%List.add_child(empty)
		return
	# newest first
	resolved.reverse()
	for p in resolved:
		_add_entry(p)

func _add_entry(p: ProphecyInstance) -> void:
	var frame := PanelContainer.new()
	frame.theme_type_variation = &"WoodPanel"
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	frame.add_child(col)

	var sentence := Label.new()
	sentence.text = ProphecyBuilder.compose_sentence(p)
	sentence.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(sentence)

	var verdict := Label.new()
	verdict.text = "%s   ·   week %d" % [ResolutionReport.verdict_label(StringName(p.report.get("verdict", ""))), p.due_week]
	verdict.add_theme_color_override("font_color", Color(0.8392, 0.6588, 0.2941))
	col.add_child(verdict)

	for f in p.report.get("factors", []):
		var line := Label.new()
		var delta: float = f["delta"]
		var sign := "+" if delta >= 0.0 else ""
		line.text = "    %-32s %s%d%%   → %d%%" % [
			f["label"], sign, roundi(delta * 100.0), roundi(f["running"] * 100.0),
		]
		line.add_theme_font_size_override("font_size", 12)
		line.add_theme_color_override("font_color", Color(0.6118, 0.5373, 0.3961))
		col.add_child(line)

	var deltas := Label.new()
	deltas.text = "Credibility %+d   Suspicion %+d   Coin %+d   Insight %+d" % [
		int(p.report.get("credibility_delta", 0)), int(p.report.get("suspicion_delta", 0)),
		int(p.report.get("coin_delta", 0)), int(p.report.get("insight_delta", 0)),
	]
	deltas.add_theme_font_size_override("font_size", 13)
	col.add_child(deltas)

	%List.add_child(frame)
