extends RefCounted
## M5: operations spend once, delayed ones resolve on schedule, evidence threads
## are created and decay, failures become situations, and it all round-trips.

var failures: Array[String] = []

func run() -> Array[String]:
	failures.clear()
	ContentDB.ensure_loaded()
	_immediate_op_spends_once_and_records()
	_cannot_afford_is_a_no_op()
	_no_double_apply_same_op()
	_delayed_op_resolves_on_schedule()
	_failed_op_is_always_a_situation()
	_evidence_decays_and_is_swept()
	_evidence_level_sums_open_threads_for_a_prophecy()
	_everything_survives_a_save_roundtrip()
	return failures

func _check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)

func _campaign_with_prophecy(seed_val: int = 1) -> Campaign:
	var c := Campaign.new_from_scenario(ContentDB.scenario, seed_val)
	c.company.coin = 200
	c.company.action_points = 8
	var p := ProphecyBuilder.new_draft(&"market_permit", &"mara_venn", c.week)
	p.deadline_id = &"before_full_moon"
	p.confidence_id = &"omen"
	ProphecyBuilder.seal(c, p)
	return c

func _immediate_op_spends_once_and_records() -> void:
	var c := _campaign_with_prophecy()
	var pid := c.prophecies[0].id
	var op := ContentDB.operation(&"gather_information")
	var coin0 := c.company.coin
	var ap0 := c.company.action_points
	var oi := OperationSystem.run(c, &"gather_information", pid)
	_check(oi != null, "run() returned null for an affordable operation")
	_check(c.company.coin == coin0 - op.coin_cost, "coin not debited exactly once")
	_check(c.company.action_points == ap0 - op.action_cost, "action points not debited exactly once")
	_check(oi.status != &"scheduled", "a 0-duration op should resolve immediately")
	if oi.status == &"succeeded":
		_check(c.prophecies[0].operations.has(&"gather_information"), "successful op not recorded on the prophecy")
	_check(c.evidence.is_empty(), "gather_information (evidence_type none) still left a thread")

func _cannot_afford_is_a_no_op() -> void:
	var c := _campaign_with_prophecy()
	c.company.coin = 1
	var coin0 := c.company.coin
	var oi := OperationSystem.run(c, &"bribe_official", c.prophecies[0].id)
	_check(oi == null, "run() succeeded without enough coin")
	_check(c.company.coin == coin0, "a failed run() still changed the ledger")
	_check(c.operations.is_empty(), "a failed run() still recorded an operation")

func _no_double_apply_same_op() -> void:
	var c := _campaign_with_prophecy()
	var pid := c.prophecies[0].id
	OperationSystem.run(c, &"gather_information", pid)
	var again := OperationSystem.run(c, &"gather_information", pid)
	_check(again == null, "the same operation was applied twice to one prophecy")

func _delayed_op_resolves_on_schedule() -> void:
	var c := _campaign_with_prophecy()
	c.phase = TimeSystem.Phase.OPERATIONS
	var pid := c.prophecies[0].id
	var oi := OperationSystem.run(c, &"spread_rumour", pid)  # duration 1
	_check(oi.status == &"scheduled", "a duration-1 op resolved immediately")
	OperationSystem.resolve_due(c)  # same phase, not due yet
	_check(oi.status == &"scheduled", "op resolved before its time")
	TimeSystem.advance_phase(c)  # advance one phase -> resolve_due runs inside
	_check(oi.status != &"scheduled", "scheduled op did not resolve on the next phase")

func _failed_op_is_always_a_situation() -> void:
	# forge_letter has a 0.7 success chance; over many seeds every failure must
	# land on 'failed' (with refund) or 'complicated' (with suspicion), never a
	# bare scheduled/none.
	var situations := 0
	var clean := 0
	for i in 60:
		var c := _campaign_with_prophecy(1000 + i)
		c.phase = TimeSystem.Phase.OPERATIONS
		var oi := OperationSystem.run(c, &"forge_letter", c.prophecies[0].id)
		TimeSystem.advance_phase(c)  # resolve_due runs inside
		match oi.status:
			&"succeeded": clean += 1
			&"failed":
				situations += 1
				_check(oi.note.length() > 0, "a failed op had no note")
			&"complicated":
				situations += 1
				_check(c.company.suspicion >= 3, "a complicated op did not raise suspicion")
			_:
				_check(false, "forge_letter left status '%s'" % oi.status)
	_check(situations > 0 and clean > 0, "expected a mix of outcomes over 60 seeds (got %d clean / %d situations)" % [clean, situations])

func _evidence_decays_and_is_swept() -> void:
	var c := _campaign_with_prophecy()
	var e := EvidenceThread.new()
	e.id = &"ev_x"
	e.weight = 0.3
	e.state = &"open"
	e.prophecy_id = c.prophecies[0].id
	c.evidence.append(e)
	for i in 8:
		OperationSystem.decay_evidence(c)
	_check(c.evidence.is_empty(), "a light evidence thread was not swept after enough decay")

func _evidence_level_sums_open_threads_for_a_prophecy() -> void:
	var c := _campaign_with_prophecy()
	var pid := c.prophecies[0].id
	for w in [0.2, 0.3, 0.1]:
		var e := EvidenceThread.new()
		e.weight = w
		e.state = &"open"
		e.prophecy_id = pid
		c.evidence.append(e)
	var other := EvidenceThread.new()
	other.weight = 0.9
	other.state = &"open"
	other.prophecy_id = &"someone_else"
	c.evidence.append(other)
	_check(abs(OperationSystem.evidence_level_for(c, pid) - 0.6) < 0.001,
		"evidence_level_for should sum only this prophecy's open threads")

func _everything_survives_a_save_roundtrip() -> void:
	var c := _campaign_with_prophecy(77)
	c.phase = TimeSystem.Phase.OPERATIONS
	OperationSystem.run(c, &"gather_information", c.prophecies[0].id)
	OperationSystem.run(c, &"bribe_official", c.prophecies[0].id)

	var json := JSON.stringify(Serializer.to_primitive(c.to_dict()))
	var c2 := Campaign.from_dict(Serializer.from_primitive(JSON.parse_string(json)))
	_check(c2.operations.size() == c.operations.size(), "operations lost across save round-trip")
	_check(c2.evidence.size() == c.evidence.size(), "evidence lost across save round-trip")
	if not c.evidence.is_empty():
		_check(abs(c2.evidence[0].weight - c.evidence[0].weight) < 0.0001, "evidence weight not preserved")
