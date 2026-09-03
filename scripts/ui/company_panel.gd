extends Control
## The Company tab: finances, the office upgrade, staff, and the investigation
## board (evidence threads shown separately, not one danger bar — §10).

const METER := preload("res://scenes/shared/meter.tscn")

func _ready() -> void:
	EventBus.resources_changed.connect(func(_s: Dictionary) -> void: _rebuild())
	EventBus.evidence_changed.connect(_rebuild)
	EventBus.staff_changed.connect(_rebuild)
	EventBus.office_upgraded.connect(func(_t: StringName) -> void: _rebuild())
	EventBus.phase_advanced.connect(func(_w: int, _p: int) -> void: _rebuild())
	%UpgradeButton.pressed.connect(_on_upgrade)
	%HireButton.pressed.connect(_on_hire)
	_rebuild()

func _rebuild() -> void:
	var c := GameState.campaign
	if c == null:
		return
	var co := c.company
	var tier := ContentDB.office_tier(c.office_tier)
	%Finances.text = "Coin %d      Insight %d      Credibility %d      Suspicion %d" % [
		co.coin, co.insight, co.credibility, co.suspicion,
	]
	%OfficeLine.text = "Office: %s   (%d appointment slot%s, %d staff desk%s)" % [
		tier.display, tier.appointment_slots, "" if tier.appointment_slots == 1 else "s",
		tier.staff_slots, "" if tier.staff_slots == 1 else "s",
	]
	var wages := StaffSystem.weekly_wages(c)
	if wages > 0:
		%OfficeLine.text += "   ·   wages %d / week" % wages

	# --- upgrade ---
	var up := OfficeSystem.can_upgrade(c)
	var nxt := OfficeSystem.next_tier(c)
	if String(nxt).is_empty():
		%UpgradeButton.visible = false
	else:
		var nt := ContentDB.office_tier(nxt)
		%UpgradeButton.visible = true
		%UpgradeButton.text = "Move to the %s  (%d coin)" % [nt.display, nt.upgrade_cost]
		%UpgradeButton.disabled = not up["ok"]
		%UpgradeButton.tooltip_text = up["reason"]

	# --- staff ---
	for child in %Staff.get_children():
		child.queue_free()
	for s in c.staff:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var name_l := Label.new()
		name_l.text = "%s — %s (%s), %d/wk" % [s.display_name, String(s.role).capitalize(), String(s.trait_tag), s.wage]
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_l)
		var opt := OptionButton.new()
		for i in StaffSystem.ASSIGNMENTS.size():
			opt.add_item(String(StaffSystem.ASSIGNMENTS[i]).capitalize().replace("_", " "), i)
			if StaffSystem.ASSIGNMENTS[i] == s.assignment:
				opt.select(i)
		opt.item_selected.connect(func(idx: int) -> void:
			StaffSystem.assign(c, s.id, StaffSystem.ASSIGNMENTS[idx]))
		row.add_child(opt)
		%Staff.add_child(row)
	var hire := StaffSystem.can_hire(c)
	%HireButton.text = "Hire a Watcher  (%d coin)" % StaffSystem.SIGNING_COST
	%HireButton.disabled = not hire["ok"]
	%HireButton.tooltip_text = hire["reason"]

	# --- investigation ---
	for child in %Evidence.get_children():
		child.queue_free()
	var open := c.evidence.filter(func(e: EvidenceThread) -> bool: return e.state == &"open")
	if open.is_empty():
		var none := Label.new()
		none.text = "No evidence against you. For now."
		%Evidence.add_child(none)
	else:
		for e in open:
			var m := METER.instantiate()
			%Evidence.add_child(m)
			m.set_row(String(e.type).capitalize(), e.weight, "week %d" % e.week_created)
			var desc := Label.new()
			desc.text = "   " + e.description
			desc.add_theme_font_size_override("font_size", 13)
			desc.add_theme_color_override("font_color", Color(0.6118, 0.5373, 0.3961))
			%Evidence.add_child(desc)

func _on_upgrade() -> void:
	OfficeSystem.upgrade(GameState.campaign)

func _on_hire() -> void:
	StaffSystem.hire_watcher(GameState.campaign)
