extends Control
## The City tab: run operations against your sealed prophecies to bend the odds.

func _ready() -> void:
	EventBus.prophecy_sealed.connect(func(_id: StringName) -> void: _rebuild())
	EventBus.operation_scheduled.connect(func(_id: StringName) -> void: _rebuild())
	EventBus.operation_resolved.connect(func(_id: StringName) -> void: _rebuild())
	EventBus.prophecy_resolved.connect(func(_id: StringName, _r: Dictionary) -> void: _rebuild())
	EventBus.resources_changed.connect(func(_s: Dictionary) -> void: _rebuild())
	EventBus.phase_advanced.connect(func(_w: int, _p: int) -> void: _rebuild())
	_rebuild()

func _rebuild() -> void:
	var c := GameState.campaign
	if c == null:
		return
	for child in %List.get_children():
		child.queue_free()

	var targets := c.prophecies.filter(func(p: ProphecyInstance) -> bool: return p.status == &"sealed")
	if targets.is_empty():
		var empty := Label.new()
		empty.text = "No sealed prophecies to work on. Read for a client first."
		%List.add_child(empty)
		return
	for p in targets:
		_add_prophecy(c, p)

func _add_prophecy(c: Campaign, p: ProphecyInstance) -> void:
	var frame := PanelContainer.new()
	frame.theme_type_variation = &"WoodPanel"
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	frame.add_child(col)

	var sentence := Label.new()
	sentence.text = ProphecyBuilder.compose_sentence(p)
	sentence.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(sentence)

	var odds := int(round(ProphecySystem.estimate(p, c.world_view()) * 100.0))
	var ev := OperationSystem.evidence_level_for(c, p.id)
	var meta := Label.new()
	meta.text = "Estimated odds ≈ %d%%   ·   due week %d   ·   evidence %s" % [
		odds, p.due_week, _evidence_word(ev),
	]
	meta.add_theme_color_override("font_color", Color(0.6118, 0.5373, 0.3961))
	meta.add_theme_font_size_override("font_size", 13)
	col.add_child(meta)

	var buttons := HFlowContainer.new()
	col.add_child(buttons)
	for op_id in OperationSystem.ops_list():
		var op := ContentDB.operation(op_id)
		var b := Button.new()
		var chk := OperationSystem.can_run(c, op_id, p.id)
		b.text = "%s  (%dc, %da)" % [op.display, op.coin_cost, op.action_cost]
		b.disabled = not chk["ok"]
		if not chk["ok"] and chk["reason"] != "":
			b.tooltip_text = chk["reason"]
		b.pressed.connect(func() -> void: OperationSystem.run(c, op_id, p.id))
		buttons.add_child(b)

	for oi in c.operations.filter(func(o: OperationInstance) -> bool: return o.prophecy_id == p.id):
		var line := Label.new()
		if oi.status == &"scheduled":
			line.text = "  · %s — in progress" % ContentDB.operation(oi.operation_id).display
		else:
			line.text = "  · " + oi.note
		line.add_theme_font_size_override("font_size", 13)
		line.add_theme_color_override("font_color", Color(0.6118, 0.5373, 0.3961))
		col.add_child(line)

	%List.add_child(frame)

func _evidence_word(v: float) -> String:
	if v < 0.05:
		return "none"
	if v < 0.35:
		return "a thread or two"
	if v < 0.8:
		return "mounting"
	return "damning"
