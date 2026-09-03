extends Control
## The Company tab: finances at a glance and the investigation board — evidence
## threads shown separately, not as one danger bar (design doc §10).

const METER := preload("res://scenes/shared/meter.tscn")

func _ready() -> void:
	EventBus.resources_changed.connect(func(_s: Dictionary) -> void: _rebuild())
	EventBus.evidence_changed.connect(_rebuild)
	EventBus.phase_advanced.connect(func(_w: int, _p: int) -> void: _rebuild())
	_rebuild()

func _rebuild() -> void:
	var c := GameState.campaign
	if c == null:
		return
	var co := c.company
	%Finances.text = "Coin %d      Insight %d      Credibility %d      Suspicion %d" % [
		co.coin, co.insight, co.credibility, co.suspicion,
	]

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

	%Note.text = "Evidence fades slowly if left alone. Burying or discrediting it will take a Fixer on staff (later)."
