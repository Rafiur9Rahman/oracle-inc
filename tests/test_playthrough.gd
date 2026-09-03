extends RefCounted
## M10 capstone: a full campaign driven through the real systems — the
## definition-of-done scenario — plus reproducibility across a mid-run save.

var failures: Array[String] = []

func run() -> Array[String]:
	failures.clear()
	ContentDB.ensure_loaded()
	_a_full_run_touches_every_system()
	_a_full_run_reproduces_across_a_mid_run_save()
	_many_seeds_all_reach_a_valid_ending()
	return failures

func _check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)

## Deterministic auto-player: accept the first pending client, seal a prophecy
## for any accepted appointment, run one cheap operation, answer every event
## with its first choice, advance. Optionally save+reload once at a given week.
func _auto_play(c: Campaign, reload_at_week: int = -1) -> Campaign:
	var reloaded := false
	var guard := 0
	while not c.ended and guard < 2000:
		guard += 1

		var pe := EventSystem.pending(c)
		if not String(pe).is_empty():
			var ev := ContentDB.event(pe)
			EventSystem.apply_choice(c, pe, StringName(ev.choices[0]["id"]))
			TimeSystem.check_ending(c)
			continue

		if c.phase <= TimeSystem.Phase.READING:
			AppointmentSystem.open_week(c)
			if AppointmentSystem.can_accept(c):
				for a: Appointment in c.appointments:
					if a.is_pending():
						AppointmentSystem.accept(c, a.client_id)
						break
			for a: Appointment in c.appointments:
				if a.status == &"accepted" and String(a.prophecy_id).is_empty():
					var templates := ProphecyBuilder.templates_for(a.client_id)
					var draft := ProphecyBuilder.new_draft(templates[0], a.client_id, c.week)
					draft.deadline_id = ContentDB.template(templates[0]).permitted_deadlines[0]
					draft.confidence_id = &"omen"
					ProphecyBuilder.seal(c, draft)

		if c.phase == TimeSystem.Phase.OPERATIONS:
			for p: ProphecyInstance in c.prophecies:
				if p.status == &"sealed" and not OperationSystem.already_applied(c, p.id, &"gather_information"):
					if c.company.can_afford(6, 1):
						OperationSystem.run(c, &"gather_information", p.id)
					break

		if reload_at_week > 0 and c.week == reload_at_week and not reloaded:
			reloaded = true
			var json := JSON.stringify(Serializer.to_primitive(c.to_dict()))
			c = Campaign.from_dict(Serializer.from_primitive(JSON.parse_string(json)))

		TimeSystem.advance_phase(c)
	return c

func _a_full_run_touches_every_system() -> void:
	var c := Campaign.new_from_scenario(ContentDB.scenario, 424242)
	c = _auto_play(c)

	_check(c.ended, "the auto-played campaign never ended")
	_check(c.prophecies.size() > 0, "no prophecies were ever built")
	_check(c.prophecies.all(func(p: ProphecyInstance) -> bool: return p.status == &"resolved"),
		"not every sealed prophecy resolved by the end")
	_check(c.operations.size() > 0, "no operations were run in a full campaign")
	_check(ContentDB.ending(c.ending_id) != null, "run ended with an invalid ending id '%s'" % c.ending_id)

	var report: Dictionary = c.prophecies[0].report
	_check((report.get("factors", []) as Array).size() >= 3,
		"a resolved prophecy has no player-readable causal breakdown")

func _a_full_run_reproduces_across_a_mid_run_save() -> void:
	var a := _auto_play(Campaign.new_from_scenario(ContentDB.scenario, 555111))
	var b := _auto_play(Campaign.new_from_scenario(ContentDB.scenario, 555111), 4)

	_check(a.ending_id == b.ending_id,
		"a mid-run save/reload changed the ending (%s vs %s)" % [a.ending_id, b.ending_id])
	_check(a.company.credibility == b.company.credibility and a.company.suspicion == b.company.suspicion,
		"final stats diverged across a mid-run save/reload")
	_check(a.prophecies.size() == b.prophecies.size(), "prophecy count diverged across a mid-run save/reload")

func _many_seeds_all_reach_a_valid_ending() -> void:
	for i in 15:
		var seed_val := 7000 + i * 131
		var c := _auto_play(Campaign.new_from_scenario(ContentDB.scenario, seed_val))
		_check(c.ended and ContentDB.ending(c.ending_id) != null,
			"seed %d did not reach a valid ending (ended=%s, id=%s)" % [seed_val, c.ended, c.ending_id])
