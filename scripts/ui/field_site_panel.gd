extends CanvasLayer
## A field site's work screen: point this site's one operation at a sealed
## prophecy and do the job yourself. Holds a &"menu" movement lock while open,
## like the ledger and informant panels, and frees it on close.
##
## The panel shows what the ledger's City tab cannot: that doing it here leaves
## a lighter trail than dispatching it from the desk.

var site_id: StringName = &""
var _open := false

func _ready() -> void:
	%CloseButton.pressed.connect(close)
	EventBus.operation_scheduled.connect(func(_id: StringName) -> void: _rebuild())
	EventBus.operation_resolved.connect(func(_id: StringName) -> void: _rebuild())
	EventBus.resources_changed.connect(func(_s: Dictionary) -> void: _rebuild())
	EventBus.phase_advanced.connect(func(_w: int, _p: int) -> void: _rebuild())
	_lock()
	_rebuild()
	Fx.fade_in(%Root, 0.12)
	%CloseButton.grab_focus()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause_menu"):
		close()
		get_viewport().set_input_as_handled()

func _lock() -> void:
	if not _open:
		_open = true
		ExplorationSystem.push_lock(&"menu")

func close() -> void:
	if _open:
		_open = false
		ExplorationSystem.pop_lock(&"menu")
	queue_free()

func _rebuild() -> void:
	var c := GameState.campaign
	if c == null:
		return
	var site := FieldSiteSystem.site(site_id)
	if site.is_empty():
		return

	var op := ContentDB.operation(FieldSiteSystem.operation_for(site_id))
	var open := FieldSiteSystem.is_open(c, site_id)
	%Title.text = str(site.get("title", "A place in the city"))
	%Blurb.text = str(site.get("blurb" if open else "shut_blurb", ""))

	if open:
		var saved := int(round((1.0 - FieldSiteSystem.IN_PERSON_EVIDENCE_SCALE) * 100.0))
		%Terms.text = "%s in person — %d coin, %d action%s. Doing it yourself leaves about %d%% less for anyone to find than sending word from the shop." % [
			op.display, op.coin_cost, op.action_cost,
			"" if op.action_cost == 1 else "s", saved,
		]
	else:
		# Closed is not a dead end: name the hours, and point at the desk, which
		# can still do this job tonight at the usual exposure.
		%Terms.text = "%s Come back at %s — or run \"%s\" from the ledger now and accept the fuller trail." % [
			str(site.get("hours", "")),
			", ".join(FieldSiteSystem.open_phase_names(site_id)),
			op.display,
		]

	for child in %List.get_children():
		child.queue_free()

	# A closed site has no rows, so collapse the fixed-height scroll area rather
	# than leaving a blank slab of parchment under the hours text.
	var scroll := %List.get_parent() as Control
	if scroll != null:
		scroll.visible = open
	if not open:
		return

	var eligible := FieldSiteSystem.eligible_prophecies(c)
	if eligible.is_empty():
		var empty := Label.new()
		empty.text = "You have nothing riding on this yet. Seal a prophecy first, then come back and make it true."
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		%List.add_child(empty)
		return

	for p in eligible:
		_add_row(c, p, str(site.get("action", "Do it")))

func _add_row(c: Campaign, p: ProphecyInstance, action_label: String) -> void:
	var frame := PanelContainer.new()
	frame.theme_type_variation = &"WoodPanel"
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	frame.add_child(col)

	var sentence := Label.new()
	sentence.text = ProphecyBuilder.compose_sentence(p)
	sentence.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(sentence)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)

	var meta := Label.new()
	meta.text = "due week %d   ·   evidence %s" % [p.due_week, _evidence_word(OperationSystem.evidence_level_for(c, p.id))]
	meta.add_theme_color_override("font_color", Color(0.6118, 0.5373, 0.3961))
	meta.add_theme_font_size_override("font_size", 13)
	meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(meta)

	var chk := FieldSiteSystem.can_run(c, site_id, p.id)
	var btn := Button.new()
	btn.text = action_label
	btn.disabled = not chk["ok"]
	if not chk["ok"] and chk["reason"] != "":
		btn.tooltip_text = chk["reason"]
	btn.pressed.connect(func() -> void: FieldSiteSystem.run(c, site_id, p.id))
	row.add_child(btn)

	%List.add_child(frame)

func _evidence_word(v: float) -> String:
	if v < 0.05:
		return "none"
	if v < 0.35:
		return "a thread or two"
	if v < 0.8:
		return "mounting"
	return "damning"
