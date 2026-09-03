extends CanvasLayer
## Presents an authored event as an illustrated card with 2–4 choices
## (design doc §12). Time is effectively paused: the office disables Advance
## while an event is pending.

func _ready() -> void:
	%Root.hide()
	EventBus.event_triggered.connect(_show)
	if GameState.campaign != null:
		var pending := EventSystem.pending(GameState.campaign)
		if not String(pending).is_empty():
			_show(pending)

func _show(event_id: StringName) -> void:
	var e := ContentDB.event(event_id)
	if e == null:
		return
	%Title.text = e.title
	%Body.text = e.body
	for child in %Choices.get_children():
		child.queue_free()
	for ch in e.choices:
		var b := Button.new()
		b.text = str(ch.get("label", "…"))
		b.autowrap_mode = TextServer.AUTOWRAP_WORD
		b.pressed.connect(_choose.bind(event_id, StringName(ch.get("id", ""))))
		%Choices.add_child(b)
	%Root.show()
	Fx.fade_in(%Root, 0.2)
	if %Choices.get_child_count() > 0:
		%Choices.get_child(0).grab_focus()

func _choose(event_id: StringName, choice_id: StringName) -> void:
	EventSystem.apply_choice(GameState.campaign, event_id, choice_id)
	%Root.hide()
	TimeSystem.check_ending(GameState.campaign)
