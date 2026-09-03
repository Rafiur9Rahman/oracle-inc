extends RefCounted
## M6: end-of-week resolution — due prophecies resolve, stats move by the report,
## exposure suspicion traces to evidence, and it is deterministic across saves.

var failures: Array[String] = []

func run() -> Array[String]:
	failures.clear()
	ContentDB.ensure_loaded()
	_due_prophecy_resolves_at_resolution_phase()
	_not_due_prophecy_waits()
	_stats_move_by_the_report_deltas()
	_resolving_frees_the_appointment_slot()
	_no_ops_prophecy_never_raises_suspicion_on_resolution()
	_manipulated_prophecies_can_raise_suspicion_on_resolution()
	_deterministic_across_a_save_boundary()
	_full_scenario_resolves_every_prophecy()
	return failures

func _check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)

func _fresh(seed_val: int = 5) -> Campaign:
	return Campaign.new_from_scenario(ContentDB.scenario, seed_val)

func _seal(c: Campaign, template_id: StringName, client_id: StringName, deadline: StringName, confidence: StringName) -> ProphecyInstance:
	var p := ProphecyBuilder.new_draft(template_id, client_id, c.week)
	p.deadline_id = deadline
	p.confidence_id = confidence
	ProphecyBuilder.seal(c, p)
	return p

func _advance_to(c: Campaign, target_phase: int) -> void:
	var guard := 0
	while not c.ended and c.phase != target_phase and guard < 60:
		TimeSystem.advance_phase(c)
		guard += 1

func _due_prophecy_resolves_at_resolution_phase() -> void:
	var c := _fresh()
	var p := _seal(c, &"the_fever_breaks", &"toma_scrivener", &"this_week", &"omen")
	_check(p.due_week == c.week, "this_week deadline should be due the same week")
	_advance_to(c, TimeSystem.Phase.RESOLUTION)
	_check(p.status == &"resolved", "prophecy did not resolve at the RESOLUTION phase")
	_check(not p.report.is_empty() and p.report.has("verdict"), "resolved prophecy has no report")
	_check((p.report.get("factors", []) as Array).size() >= 3, "report has no causal factor list")

func _not_due_prophecy_waits() -> void:
	var c := _fresh()
	var p := _seal(c, &"safe_voyage", &"captain_orso", &"within_the_season", &"omen")
	_advance_to(c, TimeSystem.Phase.RESOLUTION)
	_check(p.status == &"sealed", "a prophecy due in 5 weeks resolved in week 1")

func _stats_move_by_the_report_deltas() -> void:
	var c := _fresh(11)
	var p := _seal(c, &"market_permit", &"mara_venn", &"this_week", &"certain")
	_advance_to(c, TimeSystem.Phase.OPERATIONS)  # the phase before RESOLUTION
	var cred0 := c.company.credibility
	var susp0 := c.company.suspicion
	var coin0 := c.company.coin
	TimeSystem.advance_phase(c)  # -> RESOLUTION, resolves
	_check(p.status == &"resolved", "prophecy not resolved")
	_check(c.company.credibility == cred0 + int(p.report["credibility_delta"]), "credibility did not move by the report delta")
	_check(c.company.suspicion == susp0 + int(p.report["suspicion_delta"]), "suspicion did not move by the report delta")
	_check(c.company.coin == coin0 + int(p.report["coin_delta"]), "coin did not move by the report delta")

func _resolving_frees_the_appointment_slot() -> void:
	var c := _fresh(1)
	AppointmentSystem.open_week(c)
	_check(AppointmentSystem.accept(c, &"mara_venn"), "could not accept the first client")
	_check(not AppointmentSystem.can_accept(c), "slot should be full after one accept")
	var p := _seal(c, &"market_permit", &"mara_venn", &"this_week", &"omen")
	_check(not String(p.id).is_empty(), "seal produced no id")
	_advance_to(c, TimeSystem.Phase.RESOLUTION)
	_check(p.status == &"resolved", "prophecy not resolved")
	_check(AppointmentSystem.can_accept(c), "resolving the prophecy did not free the appointment slot")
	# the just-served client is not re-offered the same week
	AppointmentSystem.open_week(c)
	var mara := c.appointments.filter(func(a: Appointment) -> bool:
		return a.client_id == &"mara_venn" and a.is_pending())
	_check(mara.is_empty(), "a client served this week was immediately re-offered")

func _no_ops_prophecy_never_raises_suspicion_on_resolution() -> void:
	for i in 25:
		var c := _fresh(3000 + i)
		var p := _seal(c, &"market_permit", &"mara_venn", &"this_week", &"certain")
		_advance_to(c, TimeSystem.Phase.RESOLUTION)
		_check(int(p.report.get("suspicion_delta", 0)) == 0,
			"a prophecy with no operations raised suspicion on resolution (verdict %s)" % p.report.get("verdict", "?"))

func _manipulated_prophecies_can_raise_suspicion_on_resolution() -> void:
	var raised := 0
	for i in 25:
		var c := _fresh(4000 + i)
		c.company.coin = 400
		c.company.action_points = 12
		var p := _seal(c, &"market_permit", &"mara_venn", &"this_week", &"certain")
		c.phase = TimeSystem.Phase.OPERATIONS
		OperationSystem.run(c, &"bribe_official", p.id)
		OperationSystem.run(c, &"forge_letter", p.id)
		OperationSystem.run(c, &"spread_rumour", p.id)
		_advance_to(c, TimeSystem.Phase.RESOLUTION)
		if int(p.report.get("suspicion_delta", 0)) > 0:
			raised += 1
	_check(raised > 0, "heavily manipulated prophecies never raised suspicion on resolution over 25 seeds")

func _deterministic_across_a_save_boundary() -> void:
	var c := _fresh(999999)
	var p := _seal(c, &"grain_gambit", &"toma_scrivener", &"next_market_day", &"omen")  # due week 2
	# stop one phase before week 2's resolution
	var guard := 0
	while not c.ended and not (c.week == 2 and c.phase == TimeSystem.Phase.OPERATIONS) and guard < 40:
		TimeSystem.advance_phase(c)
		guard += 1

	var json := JSON.stringify(Serializer.to_primitive(c.to_dict()))
	var c2 := Campaign.from_dict(Serializer.from_primitive(JSON.parse_string(json)))

	TimeSystem.advance_phase(c)   # -> RESOLUTION, resolves
	TimeSystem.advance_phase(c2)
	_check(c.prophecies[0].report == c2.prophecies[0].report,
		"resolution report differs across a save boundary")

func _full_scenario_resolves_every_prophecy() -> void:
	var c := _fresh(12321)
	var steps := 0
	while not c.ended and steps < 500:
		if c.phase == TimeSystem.Phase.READING:
			var pending := c.prophecies.filter(func(p: ProphecyInstance) -> bool: return p.status == &"sealed")
			if pending.is_empty():
				_seal(c, &"the_fever_breaks", &"toma_scrivener", &"this_week", &"possibility")
		TimeSystem.advance_phase(c)
		steps += 1
	_check(c.ended, "scenario never ended")
	var unresolved := c.prophecies.filter(func(p: ProphecyInstance) -> bool: return p.status == &"sealed")
	_check(unresolved.is_empty(), "%d prophecies never resolved by scenario end" % unresolved.size())
