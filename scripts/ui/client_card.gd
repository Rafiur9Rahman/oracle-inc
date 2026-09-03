extends PanelContainer
## One offered client in the Appointments panel. Reads from ContentDB + the
## Appointment; acts through AppointmentSystem (which emits appointments_changed,
## and the panel rebuilds).

var _appt: Appointment

func setup(appt: Appointment) -> void:
	_appt = appt
	var cd := ContentDB.client(appt.client_id)
	%Portrait.set_person(cd.display_name)
	%Name.text = cd.display_name
	%Occupation.text = "%s  ·  %s" % [cd.occupation, String(cd.district).capitalize()]
	%Request.text = "“%s”" % cd.public_request
	%Budget.text = "Budget  " + _dots(cd.wealth, 5)
	%Tolerance.text = "Wants  " + _tolerance_text(cd.vagueness_tolerance)
	%Status.text = String(appt.status).to_upper()

	if not %Accept.pressed.is_connected(_on_accept):
		%Accept.pressed.connect(_on_accept)
		%Postpone.pressed.connect(_on_postpone)
		%Reject.pressed.connect(_on_reject)

	var c := GameState.campaign
	var open := AppointmentSystem.decisions_open(c)
	var pending := _appt.is_pending()
	%Accept.disabled = not (open and pending and AppointmentSystem.can_accept(c))
	%Postpone.disabled = not (open and pending)
	%Reject.disabled = not (open and pending)

func _on_accept() -> void:
	AppointmentSystem.accept(GameState.campaign, _appt.client_id)

func _on_postpone() -> void:
	AppointmentSystem.postpone(GameState.campaign, _appt.client_id)

func _on_reject() -> void:
	AppointmentSystem.reject(GameState.campaign, _appt.client_id)

func _dots(n: int, total: int) -> String:
	return "●".repeat(clampi(n, 0, total)) + "○".repeat(maxi(0, total - n))

func _tolerance_text(v: float) -> String:
	if v >= 0.55:
		return "a broad reading"
	if v <= 0.35:
		return "precise detail"
	return "something in between"
