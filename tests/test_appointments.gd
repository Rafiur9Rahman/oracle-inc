extends RefCounted
## M3: the appointment offer/decision flow.

var failures: Array[String] = []

func run() -> Array[String]:
	failures.clear()
	ContentDB.ensure_loaded()
	_schedule_matches_scenario()
	_open_week_is_idempotent()
	_accept_respects_capacity()
	_reject_and_postpone_do_not_use_slots()
	_postponed_client_returns_next_week()
	_rejected_client_can_reappear_on_a_later_week()
	_decisions_lock_after_the_appointments_phase()
	_appointments_survive_a_save_roundtrip()
	return failures

func _check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)

func _fresh() -> Campaign:
	return Campaign.new_from_scenario(ContentDB.scenario, 1)

func _schedule_matches_scenario() -> void:
	var wk1 := AppointmentSystem.scheduled_clients(1)
	_check(wk1.has(&"mara_venn") and wk1.has(&"toma_scrivener"),
		"week 1 schedule should offer Mara Venn and Toma; got %s" % [wk1])

func _open_week_is_idempotent() -> void:
	var c := _fresh()
	AppointmentSystem.open_week(c)
	var after_one := c.appointments.size()
	AppointmentSystem.open_week(c)
	_check(c.appointments.size() == after_one, "open_week created duplicate offers on a second call")
	_check(after_one == AppointmentSystem.scheduled_clients(1).size(), "open_week offer count != schedule count")

func _accept_respects_capacity() -> void:
	var c := _fresh()
	AppointmentSystem.open_week(c)
	_check(AppointmentSystem.capacity(c) == 1, "market stall capacity should be 1")
	_check(AppointmentSystem.accept(c, &"mara_venn"), "first accept was rejected")
	_check(AppointmentSystem.active_count(c) == 1, "active_count should be 1 after one accept")
	_check(not AppointmentSystem.accept(c, &"toma_scrivener"), "second accept succeeded past the one slot")
	_check(AppointmentSystem.active_count(c) == 1, "active_count changed on a failed accept")

func _reject_and_postpone_do_not_use_slots() -> void:
	var c := _fresh()
	AppointmentSystem.open_week(c)
	_check(AppointmentSystem.reject(c, &"mara_venn"), "reject failed")
	_check(AppointmentSystem.postpone(c, &"toma_scrivener"), "postpone failed")
	_check(AppointmentSystem.active_count(c) == 0, "reject/postpone consumed a slot")
	_check(AppointmentSystem.can_accept(c), "can_accept false after only reject/postpone")

func _postponed_client_returns_next_week() -> void:
	var c := _fresh()
	AppointmentSystem.open_week(c)
	AppointmentSystem.postpone(c, &"toma_scrivener")
	c.week = 2
	AppointmentSystem.open_week(c)
	var pending := c.appointments.filter(func(a: Appointment) -> bool:
		return a.client_id == &"toma_scrivener" and a.is_pending() and a.offered_week == 2)
	_check(pending.size() == 1, "postponed client did not return as a pending offer next week")

func _rejected_client_can_reappear_on_a_later_week() -> void:
	var c := _fresh()
	AppointmentSystem.open_week(c)
	AppointmentSystem.reject(c, &"mara_venn")
	# Mara is next scheduled in week 4.
	c.week = 4
	AppointmentSystem.open_week(c)
	var offers := c.appointments.filter(func(a: Appointment) -> bool:
		return a.client_id == &"mara_venn" and a.is_pending() and a.offered_week == 4)
	_check(offers.size() == 1, "a rejected client did not get a fresh offer on a later scheduled week")

func _decisions_lock_after_the_appointments_phase() -> void:
	var c := _fresh()
	AppointmentSystem.open_week(c)
	_check(AppointmentSystem.decisions_open(c), "decisions should be open at phase 0")
	# advance past APPOINTMENTS (phase 1) into READING (phase 2) and beyond
	TimeSystem.advance_phase(c)  # -> phase 1
	TimeSystem.advance_phase(c)  # -> phase 2
	TimeSystem.advance_phase(c)  # -> phase 3
	_check(not AppointmentSystem.decisions_open(c), "decisions still open after the appointments phase")
	_check(not AppointmentSystem.accept(c, &"mara_venn"), "accept succeeded after decisions closed")

func _appointments_survive_a_save_roundtrip() -> void:
	var c := _fresh()
	AppointmentSystem.open_week(c)
	AppointmentSystem.accept(c, &"mara_venn")
	AppointmentSystem.reject(c, &"toma_scrivener")

	var json := JSON.stringify(Serializer.to_primitive(c.to_dict()))
	var c2 := Campaign.from_dict(Serializer.from_primitive(JSON.parse_string(json)))

	_check(AppointmentSystem.active_count(c2) == 1, "accepted appointment lost across save round-trip")
	var rejected := c2.appointments.filter(func(a: Appointment) -> bool:
		return a.client_id == &"toma_scrivener" and a.status == &"rejected")
	_check(rejected.size() == 1, "rejected appointment lost across save round-trip")
	_check(c2.office_tier == &"market_stall", "office_tier lost across save round-trip")
