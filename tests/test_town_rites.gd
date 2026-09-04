extends RefCounted
## M20c: town rites — the temple reading and the square proclamation.
##
## The contract under test: a rite costs no coin and leaves no evidence, cannot
## fail, never moves the probability, and changes how the verdict is read and
## what it pays out. The last part is what makes the square and the temple worth
## walking to at all.

var failures: Array[String] = []

func run() -> Array[String]:
	failures.clear()
	ContentDB.ensure_loaded()
	_catalogue_is_coherent()
	_a_rite_costs_what_it_says_and_records_itself()
	_a_rite_cannot_be_repeated_or_afforded_from_nothing()
	_rites_never_move_the_probability()
	_a_temple_reading_widens_interpretation()
	_a_proclamation_amplifies_both_directions()
	_rites_leave_no_evidence()
	_rites_survive_save_reload()
	_resolution_defaults_are_unchanged()
	GameState.reset()
	return failures

func _check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)

func _seal_one(c: Campaign, cid: StringName = &"mara_venn") -> ProphecyInstance:
	var tmpl: StringName = ProphecyBuilder.templates_for(cid)[0]
	var draft := ProphecyBuilder.new_draft(tmpl, cid, c.week)
	draft.deadline_id = ContentDB.template(tmpl).permitted_deadlines[0]
	draft.confidence_id = &"omen"
	ProphecyBuilder.seal(c, draft)
	return c.prophecies[-1]

func _fresh(seed_value: int) -> Campaign:
	GameState.new_game(seed_value)
	var c := GameState.campaign
	c.company.coin = 200
	c.company.insight = 10
	c.company.action_points = 12
	c.phase = 0
	return c

func _catalogue_is_coherent() -> void:
	for rite_id: StringName in TownRiteSystem.RITES:
		var r: Dictionary = TownRiteSystem.RITES[rite_id]
		for key in ["location", "title", "prompt", "blurb", "action", "effect"]:
			_check(r.has(key) and str(r[key]) != "",
				"town rite %s is missing %s" % [rite_id, key])
		_check(int(r.get("coin_cost", 0)) == 0,
			"a rite is social, not an operation: %s should cost no coin" % rite_id)
	_check(not TownRiteSystem.exists(&"no_such_rite"), "unknown rite ids are rejected")
	_check(TownRiteSystem.TEMPLE_INTERPRETIVE_AID > 0.0,
		"a temple reading must actually widen interpretation")
	_check(TownRiteSystem.SQUARE_PUBLICITY > 1.0,
		"a proclamation must actually amplify the reaction")

func _a_rite_costs_what_it_says_and_records_itself() -> void:
	var c := _fresh(900)
	var p := _seal_one(c)
	var r: Dictionary = TownRiteSystem.RITES[&"temple_reading"]
	var insight_before := c.company.insight
	var ap_before := c.company.action_points
	var coin_before := c.company.coin

	var fired: Array = [&"", &""]
	var cb := func(rid: StringName, pid: StringName) -> void:
		fired[0] = rid
		fired[1] = pid
	EventBus.town_rite_performed.connect(cb)
	var ok := TownRiteSystem.perform(c, &"temple_reading", p.id)
	EventBus.town_rite_performed.disconnect(cb)

	_check(ok, "the temple reading should succeed with insight and an action to spare")
	_check(c.company.insight == insight_before - int(r["insight_cost"]),
		"the temple reading debits exactly its insight cost")
	_check(c.company.action_points == ap_before - int(r["action_cost"]),
		"the temple reading debits exactly its action cost")
	_check(c.company.coin == coin_before, "a rite never costs coin")
	_check(TownRiteSystem.has_rite(c, p.id, &"temple_reading"),
		"the rite is recorded against the prophecy")
	_check(fired[0] == &"temple_reading" and fired[1] == p.id,
		"town_rite_performed should carry the rite and the prophecy")

func _a_rite_cannot_be_repeated_or_afforded_from_nothing() -> void:
	var c := _fresh(901)
	var p := _seal_one(c)
	TownRiteSystem.perform(c, &"temple_reading", p.id)
	_check(not TownRiteSystem.can_perform(c, &"temple_reading", p.id)["ok"],
		"one reading per prophecy")
	_check(not TownRiteSystem.perform(c, &"temple_reading", p.id),
		"a repeated rite returns false")
	_check(TownRiteSystem.rites_on(c, p.id).size() == 1,
		"a refused rite is not recorded twice")

	var broke := _fresh(902)
	broke.company.insight = 0
	var bp := _seal_one(broke)
	var chk := TownRiteSystem.can_perform(broke, &"temple_reading", bp.id)
	_check(not chk["ok"], "no insight, no reading")
	_check(str(chk["reason"]).contains("insight"), "the refusal should name the missing insight")
	_check(not TownRiteSystem.perform(broke, &"temple_reading", bp.id),
		"an unaffordable rite returns false")
	# The square proclamation costs no insight, so it is still available.
	_check(TownRiteSystem.can_perform(broke, &"square_proclamation", bp.id)["ok"],
		"the proclamation costs only an action, so being out of insight does not block it")

	_check(not TownRiteSystem.perform(broke, &"no_such_rite", bp.id),
		"an unknown rite never does anything")

func _rites_never_move_the_probability() -> void:
	# The load-bearing guarantee: rites change how a result is read, never the
	# chance of it. Same seed, same prophecy, with and without both rites.
	var plain := _fresh(903)
	var pp := _seal_one(plain)
	var plain_report := ProphecySystem.resolve(
		pp, plain.world_view(), plain.rng.stream(&"resolution"), 0.0)

	var rited := _fresh(903)
	var rp := _seal_one(rited)
	TownRiteSystem.perform(rited, &"temple_reading", rp.id)
	TownRiteSystem.perform(rited, &"square_proclamation", rp.id)
	var rited_report := ProphecySystem.resolve(
		rp, rited.world_view(), rited.rng.stream(&"resolution"), 0.0,
		TownRiteSystem.interpretive_aid(rited, rp.id),
		TownRiteSystem.publicity(rited, rp.id))

	_check(is_equal_approx(plain_report.final_probability, rited_report.final_probability),
		"rites must not change the probability (%f vs %f)"
			% [plain_report.final_probability, rited_report.final_probability])
	_check(is_equal_approx(plain_report.roll, rited_report.roll),
		"rites must not disturb the RNG draw order")

func _a_temple_reading_widens_interpretation() -> void:
	# Drive resolve directly across many seeds: with the aid, "fail" should give
	# ground to "partial" and "exact" to "interpretive". Never the reverse.
	var c := _fresh(904)
	var p := _seal_one(c)
	var world := c.world_view()

	var soft_without := 0
	var soft_with := 0
	for seed_value in range(200):
		var a := RandomNumberGenerator.new()
		a.seed = seed_value
		var without := ProphecySystem.resolve(p, world, a, 0.0)
		var b := RandomNumberGenerator.new()
		b.seed = seed_value
		var with_aid := ProphecySystem.resolve(
			p, world, b, 0.0, TownRiteSystem.TEMPLE_INTERPRETIVE_AID)

		_check(is_equal_approx(without.final_probability, with_aid.final_probability),
			"the aid must not move the probability at seed %d" % seed_value)
		if without.verdict in [&"interpretive", &"partial"]:
			soft_without += 1
		if with_aid.verdict in [&"interpretive", &"partial"]:
			soft_with += 1
		# A reading can only ever soften a verdict, never harden one.
		if without.verdict == &"partial":
			_check(with_aid.verdict == &"partial",
				"a reading must not turn a partial back into a failure (seed %d)" % seed_value)

	_check(soft_with > soft_without,
		"a temple reading should produce more interpretive/partial verdicts (%d vs %d)"
			% [soft_with, soft_without])

func _a_proclamation_amplifies_both_directions() -> void:
	var c := _fresh(905)
	var p := _seal_one(c)
	var world := c.world_view()
	var amplified_up := 0
	var amplified_down := 0

	for seed_value in range(200):
		var a := RandomNumberGenerator.new()
		a.seed = seed_value
		var quiet := ProphecySystem.resolve(p, world, a, 0.0)
		var b := RandomNumberGenerator.new()
		b.seed = seed_value
		var loud := ProphecySystem.resolve(
			p, world, b, 0.0, 0.0, TownRiteSystem.SQUARE_PUBLICITY)

		_check(loud.verdict == quiet.verdict,
			"publicity must not change the verdict itself at seed %d" % seed_value)
		_check(loud.coin_delta == quiet.coin_delta,
			"publicity is reputation, not money, at seed %d" % seed_value)
		if quiet.credibility_delta > 0:
			_check(loud.credibility_delta >= quiet.credibility_delta,
				"a proclaimed success should pay more credibility")
			if loud.credibility_delta > quiet.credibility_delta:
				amplified_up += 1
		if quiet.credibility_delta < 0:
			_check(loud.credibility_delta <= quiet.credibility_delta,
				"a proclaimed failure should cost more credibility")
			if loud.credibility_delta < quiet.credibility_delta:
				amplified_down += 1

	_check(amplified_up > 0, "some proclaimed successes should pay more")
	_check(amplified_down > 0,
		"some proclaimed failures should cost more — the risk is the point")

func _rites_leave_no_evidence() -> void:
	var c := _fresh(906)
	var p := _seal_one(c)
	TownRiteSystem.perform(c, &"temple_reading", p.id)
	TownRiteSystem.perform(c, &"square_proclamation", p.id)
	_check(c.evidence.is_empty(), "a rite files no evidence thread")
	_check(is_equal_approx(OperationSystem.evidence_level_for(c, p.id), 0.0),
		"a rite adds nothing to a prophecy's evidence level")
	_check(c.operations.is_empty(), "a rite is not an operation and records none")

func _rites_survive_save_reload() -> void:
	var c := _fresh(907)
	var p := _seal_one(c)
	TownRiteSystem.perform(c, &"temple_reading", p.id)
	var json := JSON.stringify(Serializer.to_primitive(c.to_dict()))
	var c2 := Campaign.from_dict(Serializer.from_primitive(JSON.parse_string(json)))
	_check(TownRiteSystem.has_rite(c2, p.id, &"temple_reading"),
		"a performed rite survives a save round-trip")
	_check(is_equal_approx(TownRiteSystem.interpretive_aid(c2, p.id),
			TownRiteSystem.TEMPLE_INTERPRETIVE_AID),
		"the reading still applies after a reload")
	_check(is_equal_approx(TownRiteSystem.publicity(c2, p.id), 1.0),
		"a rite that was never performed does not appear from nowhere")

func _resolution_defaults_are_unchanged() -> void:
	# The new parameters default to the pre-M20 values, so an untouched
	# prophecy must resolve exactly as it always did.
	var c := _fresh(908)
	var p := _seal_one(c)
	var world := c.world_view()
	for seed_value in range(50):
		var a := RandomNumberGenerator.new()
		a.seed = seed_value
		var implicit := ProphecySystem.resolve(p, world, a, 0.0)
		var b := RandomNumberGenerator.new()
		b.seed = seed_value
		var explicit := ProphecySystem.resolve(p, world, b, 0.0, 0.0, 1.0)
		_check(implicit.verdict == explicit.verdict
				and implicit.credibility_delta == explicit.credibility_delta
				and implicit.suspicion_delta == explicit.suspicion_delta,
			"defaulted resolve must match the explicit no-rite call at seed %d" % seed_value)
		_check(implicit.notes.is_empty(),
			"a prophecy with no rites carries no notes at seed %d" % seed_value)
