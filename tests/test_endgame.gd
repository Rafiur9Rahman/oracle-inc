extends RefCounted
## M7: events, staff, the office upgrade, and endings.

var failures: Array[String] = []

func run() -> Array[String]:
	failures.clear()
	ContentDB.ensure_loaded()
	_event_fires_only_when_conditions_hold()
	_one_shot_event_does_not_refire()
	_choice_applies_effects_and_flags()
	_forced_ending_is_honoured()
	_no_staff_desk_no_hire()
	_upgrade_adds_slots_and_enables_hiring()
	_wages_paid_each_evening()
	_watcher_reduces_evidence()
	_end_of_run_ending_tiers()
	_exposed_and_bankrupt_endings()
	_full_run_reaches_a_valid_ending()
	_endgame_state_survives_save_roundtrip()
	return failures

func _check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)

func _fresh(seed_val: int = 1) -> Campaign:
	return Campaign.new_from_scenario(ContentDB.scenario, seed_val)

func _event_fires_only_when_conditions_hold() -> void:
	var c := _fresh()
	c.company.suspicion = 5
	_check(EventSystem.pick(c) == null, "an event fired below its suspicion threshold")
	c.company.suspicion = 20
	var e := EventSystem.pick(c)
	_check(e != null and e.id == &"rook_takes_notice", "rook_takes_notice did not fire at suspicion 20")

func _one_shot_event_does_not_refire() -> void:
	var c := _fresh()
	c.company.suspicion = 20
	EventSystem.apply_choice(c, &"rook_takes_notice", &"give_nothing")
	var refired := false
	for i in 4:
		var nx := EventSystem.pick(c)
		if nx == null:
			break
		if nx.id == &"rook_takes_notice":
			refired = true
		EventSystem.apply_choice(c, nx.id, StringName(nx.choices[0]["id"]))
	_check(not refired, "one-shot event rook_takes_notice fired more than once")

func _choice_applies_effects_and_flags() -> void:
	var c := _fresh()
	c.company.suspicion = 30
	c.company.credibility = 20
	EventSystem.apply_choice(c, &"rook_takes_notice", &"answer_plainly")  # susp -6, cred -2, rook_stage 1
	_check(c.company.suspicion == 24, "suspicion effect not applied (got %d)" % c.company.suspicion)
	_check(c.company.credibility == 18, "credibility effect not applied")
	_check(int(c.flags.get("rook_stage", 0)) == 1, "set_flags not applied")
	_check((c.flags.get("events_fired", []) as Array).has("rook_takes_notice"), "event not recorded as fired")

func _forced_ending_is_honoured() -> void:
	var c := _fresh()
	c.flags["forced_ending"] = "bankrupt"
	_check(EndingSystem.check(c) == &"bankrupt", "forced_ending from a choice was not honoured")

func _no_staff_desk_no_hire() -> void:
	var c := _fresh()
	c.company.coin = 200
	_check(not StaffSystem.can_hire(c)["ok"], "hire allowed at the market stall (0 desks)")
	_check(StaffSystem.hire_watcher(c) == null, "hire_watcher succeeded with no desk")

func _upgrade_adds_slots_and_enables_hiring() -> void:
	var c := _fresh()
	c.company.coin = 300
	_check(OfficeSystem.upgrade(c), "upgrade failed with enough coin")
	_check(c.office_tier == &"back_room_parlour", "office tier not advanced")
	_check(AppointmentSystem.capacity(c) == 2, "upgrade did not add an appointment slot")
	_check(StaffSystem.capacity(c) == 1, "upgrade did not add a staff desk")
	var s := StaffSystem.hire_watcher(c)
	_check(s != null and c.staff.size() == 1, "could not hire after the upgrade")

func _wages_paid_each_evening() -> void:
	var c := _fresh()
	c.company.coin = 300
	OfficeSystem.upgrade(c)
	var s := StaffSystem.hire_watcher(c)
	var coin0 := c.company.coin
	StaffSystem.run_evening(c)
	_check(c.company.coin == coin0 - s.wage, "wage not deducted at the Evening phase")

func _watcher_reduces_evidence() -> void:
	var c := _fresh()
	c.company.coin = 300
	OfficeSystem.upgrade(c)
	StaffSystem.hire_watcher(c)  # defaults to counter_investigation
	var e := EvidenceThread.new()
	e.weight = 0.5
	e.state = &"open"
	c.evidence.append(e)
	StaffSystem.run_evening(c)
	_check(e.weight < 0.5, "a counter-investigation Watcher did not reduce evidence weight")

func _end_of_run_ending_tiers() -> void:
	var c := _fresh()
	c.week = c.total_weeks + 1
	c.company.credibility = 50
	c.company.suspicion = 10
	_check(EndingSystem.check(c) == &"trusted_oracle", "success ending not reached (high cred, low susp)")
	c.company.credibility = 20
	_check(EndingSystem.check(c) == &"forgotten_street_teller", "neutral ending not reached (low cred)")

func _exposed_and_bankrupt_endings() -> void:
	var c := _fresh()
	c.company.suspicion = ContentDB.scenario.lose_suspicion
	_check(EndingSystem.check(c) == &"exposed_fraud", "suspicion at the limit did not give exposed_fraud")

	var d := _fresh()
	d.company.coin = -60
	EndingSystem.track_insolvency(d)
	EndingSystem.track_insolvency(d)
	_check(int(d.flags.get("insolvent_weeks", 0)) == 2, "insolvency not tracked across weeks")
	_check(EndingSystem.check(d) == &"bankrupt", "sustained debt did not give the bankrupt ending")

func _full_run_reaches_a_valid_ending() -> void:
	var c := _fresh(90210)
	var steps := 0
	while not c.ended and steps < 800:
		var pe := EventSystem.pending(c)
		if not String(pe).is_empty():
			var e := ContentDB.event(pe)
			EventSystem.apply_choice(c, pe, StringName(e.choices[0]["id"]))
			TimeSystem.check_ending(c)
			continue
		TimeSystem.advance_phase(c)
		steps += 1
	_check(c.ended, "a full auto-played run never ended (soft-lock)")
	_check(not String(c.ending_id).is_empty() and ContentDB.ending(c.ending_id) != null,
		"run ended with an ending id that has no EndingDef: '%s'" % c.ending_id)

func _endgame_state_survives_save_roundtrip() -> void:
	var c := _fresh()
	c.company.coin = 300
	OfficeSystem.upgrade(c)
	StaffSystem.hire_watcher(c)
	c.flags["rook_stage"] = 2
	c.flags["events_fired"] = ["rook_takes_notice"]

	var json := JSON.stringify(Serializer.to_primitive(c.to_dict()))
	var c2 := Campaign.from_dict(Serializer.from_primitive(JSON.parse_string(json)))
	_check(c2.office_tier == &"back_room_parlour", "office tier lost across save round-trip")
	_check(c2.staff.size() == 1 and c2.staff[0].role == &"watcher", "staff lost across save round-trip")
	_check(int(c2.flags.get("rook_stage", 0)) == 2, "chain flag lost across save round-trip")
