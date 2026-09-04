extends CanvasLayer
## A town rite's screen: point the rite at one of your sealed prophecies. Holds
## a &"menu" movement lock while open, like the ledger, informant and field-site
## panels, and frees it on close.
##
## Rites are not operations, so this screen deliberately says what the rite does
## to the *result* rather than to the odds — that is the whole distinction, and
## the player should not have to infer it.

var rite_id: StringName = &""
var _open := false

func _ready() -> void:
	%CloseButton.pressed.connect(close)
	EventBus.town_rite_performed.connect(func(_r: StringName, _p: StringName) -> void: _rebuild())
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
	var r := TownRiteSystem.rite(rite_id)
	if r.is_empty():
		return

	%Title.text = str(r.get("title", "A place in the city"))
	%Blurb.text = str(r.get("blurb", ""))
	%Terms.text = "%s  —  %s" % [_cost_text(r), str(r.get("effect", ""))]

	for child in %List.get_children():
		child.queue_free()

	var eligible := TownRiteSystem.eligible_prophecies(c)
	if eligible.is_empty():
		var empty := Label.new()
		empty.text = "There is nothing of yours to read yet. Seal a prophecy first."
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		%List.add_child(empty)
		return

	for p in eligible:
		_add_row(c, p, str(r.get("action", "Do it")))

func _cost_text(r: Dictionary) -> String:
	var parts: Array[String] = []
	var coin := int(r.get("coin_cost", 0))
	var insight := int(r.get("insight_cost", 0))
	var actions := int(r.get("action_cost", 0))
	if coin > 0:
		parts.append("%d coin" % coin)
	if insight > 0:
		parts.append("%d insight" % insight)
	if actions > 0:
		parts.append("%d action%s" % [actions, "" if actions == 1 else "s"])
	return "Costs nothing but your time" if parts.is_empty() else "Costs " + ", ".join(parts)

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
	meta.text = "due week %d" % p.due_week
	meta.add_theme_color_override("font_color", Color(0.6118, 0.5373, 0.3961))
	meta.add_theme_font_size_override("font_size", 13)
	meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(meta)

	if TownRiteSystem.has_rite(c, p.id, rite_id):
		var done := Label.new()
		done.text = "done"
		done.add_theme_color_override("font_color", Color(0.4471, 0.5647, 0.3373))
		row.add_child(done)
	else:
		var chk := TownRiteSystem.can_perform(c, rite_id, p.id)
		var btn := Button.new()
		btn.text = action_label
		btn.disabled = not chk["ok"]
		if not chk["ok"] and chk["reason"] != "":
			btn.tooltip_text = chk["reason"]
		btn.pressed.connect(func() -> void: TownRiteSystem.perform(c, rite_id, p.id))
		row.add_child(btn)

	%List.add_child(frame)
