extends CanvasLayer
## The informant's trade screen: buy a dossier on one sealed prophecy. Holds a
## &"menu" movement lock while open, like the ledger overlay, and frees it on close.
## The dossier's contents show up afterwards in the Prophecies ledger tab.

var _open := false

func _ready() -> void:
	%CloseButton.pressed.connect(close)
	EventBus.informant_intel_bought.connect(func(_pid: StringName) -> void: _rebuild())
	EventBus.resources_changed.connect(func(_s: Dictionary) -> void: _rebuild())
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
	for child in %List.get_children():
		child.queue_free()

	var eligible := InformantSystem.eligible_prophecies(c)
	if eligible.is_empty():
		var empty := Label.new()
		empty.text = "\"Bring me a sealed prophecy and I'll tell you what the streets know. Not before.\""
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		%List.add_child(empty)
		return

	for p in eligible:
		_add_row(c, p)

func _add_row(c: Campaign, p: ProphecyInstance) -> void:
	var frame := PanelContainer.new()
	frame.theme_type_variation = &"WoodPanel"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	frame.add_child(row)

	var sentence := Label.new()
	sentence.text = ProphecyBuilder.compose_sentence(p)
	sentence.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sentence.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sentence.custom_minimum_size = Vector2(360, 0)
	row.add_child(sentence)

	var held := InformantSystem.has_dossier(c, p.id)
	if held and not InformantSystem.is_stale(c, p.id):
		var got := Label.new()
		got.text = "word's out"
		got.add_theme_color_override("font_color", Color(0.4471, 0.5647, 0.3373))
		row.add_child(got)
	else:
		# A reading you already hold is frozen at the moment you bought it, so
		# once the situation moves he has something new to sell you.
		var chk := InformantSystem.can_buy(c, p.id)
		var btn := Button.new()
		btn.text = "%s  (%d coin)" % [
			"Buy a fresh reading" if held else "Buy the word",
			InformantSystem.INTEL_COST,
		]
		btn.disabled = not chk["ok"]
		if not chk["ok"] and chk["reason"] != "":
			btn.tooltip_text = chk["reason"]
		btn.pressed.connect(func() -> void: InformantSystem.buy_intel(c, p.id))
		row.add_child(btn)

	%List.add_child(frame)
