extends CanvasLayer
## Shows the causal breakdown when a prophecy resolves. Queues if several land
## in the same week.

const VERDICT_COLOUR := {
	&"exact": Color(0.3059, 0.5451, 0.4471),
	&"interpretive": Color(0.4549, 0.3373, 0.6588),
	&"partial": Color(0.8392, 0.6588, 0.2941),
	&"fail": Color(0.6118, 0.5373, 0.3961),
	&"exposed": Color(0.6196, 0.2471, 0.298),
}

var _queue: Array = []   # [{prophecy_id, report}]

func _ready() -> void:
	%ContinueButton.pressed.connect(_next)
	%Root.hide()
	EventBus.prophecy_resolved.connect(_on_resolved)

func _on_resolved(prophecy_id: StringName, report: Dictionary) -> void:
	_queue.append({"prophecy_id": prophecy_id, "report": report})
	if not %Root.visible:
		_next()

func _next() -> void:
	if _queue.is_empty():
		%Root.hide()
		return
	var entry: Dictionary = _queue.pop_front()
	_show(entry["prophecy_id"], entry["report"])

func _show(prophecy_id: StringName, report: Dictionary) -> void:
	var p := _find(prophecy_id)
	%Sentence.text = ProphecyBuilder.compose_sentence(p) if p != null else String(prophecy_id)

	for child in %Factors.get_children():
		child.queue_free()
	for f in report.get("factors", []):
		var line := Label.new()
		var delta: float = f["delta"]
		var sign := "+" if delta >= 0.0 else ""
		line.text = "%-34s  %s%d%%      → %d%%" % [
			f["label"], sign, roundi(delta * 100.0), roundi(f["running"] * 100.0),
		]
		line.add_theme_font_size_override("font_size", 13)
		%Factors.add_child(line)

	var roll := int(round(float(report.get("roll", 0.0)) * 100.0))
	var final_p := int(round(float(report.get("final_probability", 0.0)) * 100.0))
	%Roll.text = "The dice fell at %d against a %d%% chance." % [roll, final_p]

	var verdict := StringName(report.get("verdict", "fail"))
	%Verdict.text = ResolutionReport.verdict_label(verdict)
	%Verdict.add_theme_color_override("font_color", VERDICT_COLOUR.get(verdict, Color.WHITE))

	%Deltas.text = "Credibility %+d      Suspicion %+d      Coin %+d      Insight %+d" % [
		int(report.get("credibility_delta", 0)), int(report.get("suspicion_delta", 0)),
		int(report.get("coin_delta", 0)), int(report.get("insight_delta", 0)),
	]

	%Root.show()
	Fx.fade_in(%Root, 0.18)
	Fx.pulse(%Verdict, 1.08)
	%ContinueButton.grab_focus()

func _find(prophecy_id: StringName) -> ProphecyInstance:
	if GameState.campaign == null:
		return null
	for p: ProphecyInstance in GameState.campaign.prophecies:
		if p.id == prophecy_id:
			return p
	return null
