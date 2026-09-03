extends RefCounted
## M4: prophecy builder — every template is buildable, disallowed components are
## rejected, sealing links the appointment and persists.

var failures: Array[String] = []

func run() -> Array[String]:
	failures.clear()
	ContentDB.ensure_loaded()
	_every_template_builds_and_seals()
	_disallowed_component_is_rejected()
	_incomplete_draft_cannot_seal()
	_seal_links_appointment_and_sets_due_week()
	_sentence_mentions_subject_and_outcome()
	_sealed_prophecy_survives_save_roundtrip()
	return failures

func _check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)

func _fresh() -> Campaign:
	return Campaign.new_from_scenario(ContentDB.scenario, 3)

func _fill_first(p: ProphecyInstance) -> void:
	var t := ContentDB.template(p.template_id)
	p.deadline_id = t.permitted_deadlines[0]
	if not t.permitted_conditions.is_empty():
		p.condition_id = t.permitted_conditions[0]
	if not t.permitted_symbols.is_empty():
		p.symbol_id = t.permitted_symbols[0]
	p.confidence_id = &"omen"

func _every_template_builds_and_seals() -> void:
	for tid in ContentDB.ids(&"templates"):
		var c := _fresh()
		var p := ProphecyBuilder.new_draft(tid, &"mara_venn", c.week)
		_fill_first(p)
		_check(ProphecyBuilder.is_complete(p), "template %s: draft not complete after filling permitted slots" % tid)
		_check(ProphecyBuilder.validate(p).is_empty(), "template %s: validate() reported %s" % [tid, ProphecyBuilder.validate(p)])
		_check(ProphecyBuilder.seal(c, p), "template %s: seal() failed" % tid)
		_check(c.prophecies.size() == 1 and c.prophecies[0].status == &"sealed", "template %s: not sealed into campaign" % tid)

func _disallowed_component_is_rejected() -> void:
	var c := _fresh()
	# fever_breaks permits no conditions at all
	var p := ProphecyBuilder.new_draft(&"the_fever_breaks", &"toma_scrivener", c.week)
	p.deadline_id = ContentDB.template(&"the_fever_breaks").permitted_deadlines[0]
	p.confidence_id = &"omen"
	p.condition_id = &"bells_ring_thrice"
	var errs := ProphecyBuilder.validate(p)
	_check(errs.any(func(e: String) -> bool: return e.to_lower().contains("precondition")),
		"a condition on a no-condition template was not rejected; errs=%s" % errs)
	_check(not ProphecyBuilder.seal(c, p), "seal() accepted a draft with a disallowed condition")

func _incomplete_draft_cannot_seal() -> void:
	var c := _fresh()
	var p := ProphecyBuilder.new_draft(&"safe_voyage", &"captain_orso", c.week)
	p.deadline_id = ContentDB.template(&"safe_voyage").permitted_deadlines[0]
	# no confidence chosen
	_check(not ProphecyBuilder.is_complete(p), "draft with no confidence counted as complete")
	_check(not ProphecyBuilder.seal(c, p), "seal() accepted a draft with no confidence")

func _seal_links_appointment_and_sets_due_week() -> void:
	var c := _fresh()
	c.week = 3  # captain_orso is scheduled weeks 2 & 3
	AppointmentSystem.open_week(c)
	_check(AppointmentSystem.accept(c, &"captain_orso"), "could not accept captain_orso in week 3")
	var p := ProphecyBuilder.new_draft(&"safe_voyage", &"captain_orso", c.week)
	_fill_first(p)
	p.deadline_id = &"within_the_season"  # phases_ahead 36 -> +5 weeks
	_check(ProphecyBuilder.seal(c, p), "seal failed")
	_check(p.due_week == c.week + 5, "due_week %d, expected %d for within_the_season" % [p.due_week, c.week + 5])
	var linked := c.appointments.filter(func(a: Appointment) -> bool:
		return a.client_id == &"captain_orso" and a.prophecy_id == p.id)
	_check(linked.size() == 1, "sealing did not link the appointment to the prophecy")

func _sentence_mentions_subject_and_outcome() -> void:
	var c := _fresh()
	var p := ProphecyBuilder.new_draft(&"market_permit", &"mara_venn", c.week)
	_fill_first(p)
	var s := ProphecyBuilder.compose_sentence(p)
	_check(s.contains("Mara Venn"), "sentence missing the subject: %s" % s)
	_check(s.contains("approved"), "sentence missing the outcome: %s" % s)

func _sealed_prophecy_survives_save_roundtrip() -> void:
	var c := _fresh()
	AppointmentSystem.open_week(c)
	AppointmentSystem.accept(c, &"mara_venn")
	var p := ProphecyBuilder.new_draft(&"market_permit", &"mara_venn", c.week)
	_fill_first(p)
	ProphecyBuilder.seal(c, p)

	var json := JSON.stringify(Serializer.to_primitive(c.to_dict()))
	var c2 := Campaign.from_dict(Serializer.from_primitive(JSON.parse_string(json)))
	_check(c2.prophecies.size() == 1, "prophecy lost across save round-trip")
	_check(c2.prophecies[0].status == &"sealed" and c2.prophecies[0].due_week == p.due_week,
		"prophecy status/due_week not preserved across save round-trip")
	var linked := c2.appointments.filter(func(a: Appointment) -> bool: return a.prophecy_id == p.id)
	_check(linked.size() == 1, "appointment->prophecy link lost across save round-trip")
