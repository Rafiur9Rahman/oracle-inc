extends Control
## The Appointments ledger tab: this week's clients and the accept/postpone/reject
## decision. Rebuilds on any appointment or clock change.

const CLIENT_CARD := preload("res://scenes/appointment/client_card.tscn")

func _ready() -> void:
	EventBus.appointments_changed.connect(_rebuild)
	EventBus.phase_advanced.connect(func(_w: int, _p: int) -> void: _rebuild())
	EventBus.week_advanced.connect(func(_w: int) -> void: _rebuild())
	_rebuild()

func _rebuild() -> void:
	var c := GameState.campaign
	if c == null:
		return
	for child in %List.get_children():
		child.queue_free()

	var open := AppointmentSystem.decisions_open(c)
	%Header.text = "Client appointments — Week %d      Slots %d / %d" % [
		c.week, AppointmentSystem.active_count(c), AppointmentSystem.capacity(c),
	]
	%Hint.text = "Accepting a client fills your only appointment slot until that prophecy resolves." if open \
		else "Appointments are closed this week. Advance to the next week for new clients."

	var shown := AppointmentSystem.visible_this_week(c)
	if shown.is_empty():
		var empty := Label.new()
		empty.text = "No clients seek you this week."
		%List.add_child(empty)
		return
	for appt in shown:
		var card := CLIENT_CARD.instantiate()
		%List.add_child(card)
		card.setup(appt)
