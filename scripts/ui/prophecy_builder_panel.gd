extends Control
## The prophecy builder: pick a shape, fill the permitted component slots, watch
## the reading update, seal it. Takes over the office context area.

signal finished

const METER := preload("res://scenes/shared/meter.tscn")

var _client_id: StringName
var _draft: ProphecyInstance

func setup(client_id: StringName) -> void:
	_client_id = client_id
	var cd := ContentDB.client(client_id)
	%Portrait.set_person(cd.display_name)
	%ClientName.text = cd.display_name
	%ClientRequest.text = "“%s”" % cd.public_request

	%TemplateOption.clear()
	var templates := ProphecyBuilder.templates_for(client_id)
	for i in templates.size():
		var t := ContentDB.template(templates[i])
		%TemplateOption.add_item(t.display, i)
		%TemplateOption.set_item_metadata(i, templates[i])
	%TemplateOption.item_selected.connect(func(idx: int) -> void:
		_select_template(%TemplateOption.get_item_metadata(idx)))
	%SealButton.pressed.connect(_on_seal)
	%CancelButton.pressed.connect(func() -> void: finished.emit())

	_select_template(templates[0])

func _select_template(template_id: StringName) -> void:
	_draft = ProphecyBuilder.new_draft(template_id, _client_id, GameState.campaign.week)
	_build_row(%DeadlineRow, &"deadline", false)
	_build_row(%ConditionRow, &"condition", true)
	_build_row(%SymbolRow, &"symbol", true)
	_build_row(%ConfidenceRow, &"confidence", false)
	_refresh()

func _build_row(row: HFlowContainer, slot: StringName, allow_none: bool) -> void:
	for child in row.get_children():
		child.queue_free()
	var ids := ProphecyBuilder.permitted(_draft.template_id, slot)
	if row.get_child_count() == 0 and ids.is_empty() and not allow_none:
		var na := Label.new()
		na.text = "(none available)"
		row.add_child(na)
		return
	if allow_none:
		_add_choice(row, "— none —", &"", slot)
	for id in ids:
		_add_choice(row, _display_for(slot, id), id, slot)

func _add_choice(row: HFlowContainer, text: String, value: StringName, slot: StringName) -> void:
	var b := Button.new()
	b.toggle_mode = true
	b.text = text
	b.focus_mode = Control.FOCUS_ALL
	var prop: String = ProphecyBuilder.SLOT_PROP[slot]
	b.button_pressed = (_draft.get(prop) == value)
	b.pressed.connect(func() -> void:
		_draft.set(prop, value)
		for sibling in row.get_children():
			if sibling is Button:
				sibling.button_pressed = (sibling == b)
		_refresh())
	row.add_child(b)

func _display_for(slot: StringName, id: StringName) -> String:
	match slot:
		&"deadline": return ContentDB.deadline(id).display
		&"condition": return ContentDB.condition(id).display
		&"symbol": return ContentDB.symbol(id).display
		&"confidence": return ContentDB.confidence(id).display.capitalize()
	return String(id)

func _refresh() -> void:
	%Sentence.text = ProphecyBuilder.compose_sentence(_draft)
	for child in %Reading.get_children():
		child.queue_free()
	for r in ProphecyBuilder.reading(_draft, GameState.campaign.world_view()):
		var m := METER.instantiate()
		%Reading.add_child(m)
		m.set_row(r["name"], r["value01"], r["band"])
	var errs := ProphecyBuilder.validate(_draft)
	%Errors.text = "\n".join(errs)
	%Errors.visible = not errs.is_empty()
	%SealButton.disabled = not errs.is_empty()

func _on_seal() -> void:
	if ProphecyBuilder.seal(GameState.campaign, _draft):
		finished.emit()
