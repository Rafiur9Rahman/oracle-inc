extends RefCounted
## M20: field sites — running an operation in person at its place in the town
## instead of dispatching it from the ledger's City tab.
##
## The contract under test: a site spends the same resources and goes through
## the same OperationSystem as the ledger, but leaves a lighter evidence trail,
## and that lighter trail survives to resolution time and through a save.

var failures: Array[String] = []

func run() -> Array[String]:
	failures.clear()
	ContentDB.ensure_loaded()
	_catalogue_is_coherent()
	_site_runs_the_real_operation()
	_site_leaves_less_evidence_than_the_ledger()
	_site_costs_the_same_as_the_ledger()
	_site_refuses_what_the_ledger_refuses()
	_scale_survives_a_delayed_resolution()
	_scale_survives_save_reload()
	_ledger_path_is_unchanged()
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

## Push time forward until a scheduled operation resolves.
func _resolve_now(c: Campaign, oi: OperationInstance) -> void:
	var guard := 0
	while oi.status == &"scheduled" and guard < 64:
		guard += 1
		c.phase += 1
		if c.phase >= TimeSystem.PHASE_COUNT:
			c.phase = 0
			c.week += 1
		OperationSystem.resolve_due(c)

func _catalogue_is_coherent() -> void:
	for site_id: StringName in FieldSiteSystem.SITES:
		var s: Dictionary = FieldSiteSystem.SITES[site_id]
		for key in ["location", "operation", "title", "prompt", "blurb", "action"]:
			_check(s.has(key) and str(s[key]) != "",
				"field site %s is missing %s" % [site_id, key])
		_check(ContentDB.operation(StringName(s.get("operation", &""))) != null,
			"field site %s names an operation that exists" % site_id)
	_check(FieldSiteSystem.IN_PERSON_EVIDENCE_SCALE < 1.0,
		"an in-person job must leave less evidence than the ledger, or sites are pointless")
	_check(FieldSiteSystem.IN_PERSON_EVIDENCE_SCALE > 0.0,
		"an in-person job must still leave some trail, or the ledger is pointless")
	_check(not FieldSiteSystem.exists(&"no_such_site"), "unknown site ids are rejected")

func _site_runs_the_real_operation() -> void:
	GameState.new_game(800)
	var c := GameState.campaign
	c.company.coin = 200
	c.company.action_points = 8
	var p := _seal_one(c)
	var oi := FieldSiteSystem.run(c, &"permit_office", p.id)
	_check(oi != null, "the permit office should launch its operation")
	if oi == null:
		return
	_check(oi.operation_id == &"bribe_official",
		"the permit office runs bribe_official, the operation its fiction describes")
	_check(oi.prophecy_id == p.id, "the operation is aimed at the chosen prophecy")
	_check(c.operations.size() == 1, "the operation is recorded on the campaign like any other")

func _site_leaves_less_evidence_than_the_ledger() -> void:
	# Same seed, same prophecy, same operation: only the route differs.
	GameState.new_game(801)
	var desk := GameState.campaign
	desk.company.coin = 200
	desk.company.action_points = 8
	var dp := _seal_one(desk)
	var d_oi := OperationSystem.run(desk, &"bribe_official", dp.id)
	_resolve_now(desk, d_oi)
	var desk_evidence := OperationSystem.evidence_level_for(desk, dp.id)

	GameState.new_game(801)
	var field := GameState.campaign
	field.company.coin = 200
	field.company.action_points = 8
	var fp := _seal_one(field)
	var f_oi := FieldSiteSystem.run(field, &"permit_office", fp.id)
	_resolve_now(field, f_oi)
	var field_evidence := OperationSystem.evidence_level_for(field, fp.id)

	_check(d_oi.status == f_oi.status,
		"the same seed must produce the same operation outcome by either route")
	if desk_evidence <= 0.0:
		failures.append("test setup: the desk run left no evidence to compare against")
		return
	_check(field_evidence < desk_evidence,
		"the in-person job must leave less evidence (%f) than the desk job (%f)"
			% [field_evidence, desk_evidence])
	_check(is_equal_approx(field_evidence,
			desk_evidence * FieldSiteSystem.IN_PERSON_EVIDENCE_SCALE),
		"the in-person evidence should be exactly the scaled desk evidence")

func _site_costs_the_same_as_the_ledger() -> void:
	var op := ContentDB.operation(&"bribe_official")
	GameState.new_game(802)
	var c := GameState.campaign
	c.company.coin = 200
	c.company.action_points = 8
	var p := _seal_one(c)
	var coin_before := c.company.coin
	var ap_before := c.company.action_points
	FieldSiteSystem.run(c, &"permit_office", p.id)
	_check(c.company.coin == coin_before - op.coin_cost,
		"a field site charges full coin — it discounts exposure, not price")
	_check(c.company.action_points == ap_before - op.action_cost,
		"a field site spends the operation's action points")

func _site_refuses_what_the_ledger_refuses() -> void:
	GameState.new_game(803)
	var c := GameState.campaign
	c.company.coin = 200
	c.company.action_points = 8
	var p := _seal_one(c)
	FieldSiteSystem.run(c, &"permit_office", p.id)
	_check(not FieldSiteSystem.can_run(c, &"permit_office", p.id)["ok"],
		"the same operation cannot be run twice against one prophecy, by any route")
	_check(FieldSiteSystem.run(c, &"permit_office", p.id) == null,
		"a refused field-site run returns null")
	_check(c.operations.size() == 1, "a refused run must not record a second operation")

	GameState.new_game(804)
	var broke := GameState.campaign
	broke.company.coin = 0
	broke.company.action_points = 8
	var bp := _seal_one(broke)
	_check(not FieldSiteSystem.can_run(broke, &"permit_office", bp.id)["ok"],
		"you cannot bribe an official with no coin")
	_check(FieldSiteSystem.run(broke, &"permit_office", bp.id) == null,
		"a broke field-site run returns null")
	_check(FieldSiteSystem.run(broke, &"no_such_site", bp.id) == null,
		"an unknown site never runs anything")

func _scale_survives_a_delayed_resolution() -> void:
	# bribe_official has duration_phases > 0, so the discount has to live on the
	# instance until resolve_due fires — this is the regression that matters.
	var op := ContentDB.operation(&"bribe_official")
	_check(op.duration_phases > 0,
		"test assumes bribe_official resolves later; update this test if that changes")
	GameState.new_game(805)
	var c := GameState.campaign
	c.company.coin = 200
	c.company.action_points = 8
	var p := _seal_one(c)
	var oi := FieldSiteSystem.run(c, &"permit_office", p.id)
	_check(oi.status == &"scheduled", "a delayed operation does not resolve at launch")
	_check(is_equal_approx(oi.evidence_scale, FieldSiteSystem.IN_PERSON_EVIDENCE_SCALE),
		"the launch records the in-person scale on the instance")
	_resolve_now(c, oi)
	_check(oi.status != &"scheduled", "the operation eventually resolves")
	# The worst case the resolver can file is the botched branch: risk + 0.15.
	var worst := (op.suspicion_risk + 0.15) * FieldSiteSystem.IN_PERSON_EVIDENCE_SCALE
	for e: EvidenceThread in c.evidence:
		if e.source_operation == oi.operation_id:
			_check(e.weight <= worst + 0.0001,
				"evidence filed at resolution respects the in-person scale")

func _scale_survives_save_reload() -> void:
	GameState.new_game(806)
	var c := GameState.campaign
	c.company.coin = 200
	c.company.action_points = 8
	var p := _seal_one(c)
	FieldSiteSystem.run(c, &"permit_office", p.id)
	var json := JSON.stringify(Serializer.to_primitive(c.to_dict()))
	var c2 := Campaign.from_dict(Serializer.from_primitive(JSON.parse_string(json)))
	_check(c2.operations.size() == 1, "the operation survives the save round-trip")
	_check(is_equal_approx(c2.operations[0].evidence_scale,
			FieldSiteSystem.IN_PERSON_EVIDENCE_SCALE),
		"the in-person evidence scale survives the save round-trip")

func _ledger_path_is_unchanged() -> void:
	# The defaulted parameter must not have altered how the City tab behaves.
	GameState.new_game(807)
	var c := GameState.campaign
	c.company.coin = 200
	c.company.action_points = 8
	var p := _seal_one(c)
	var oi := OperationSystem.run(c, &"bribe_official", p.id)
	_check(is_equal_approx(oi.evidence_scale, 1.0),
		"a ledger-dispatched operation still leaves a full evidence trail")
	# A save written before field sites existed carries no key at all.
	var legacy := OperationInstance.from_dict({
		"id": "op_1", "operation_id": "bribe_official", "prophecy_id": "p_1",
		"week_started": 1, "resolve_abs_phase": 2, "status": "scheduled", "note": "",
	})
	_check(is_equal_approx(legacy.evidence_scale, 1.0),
		"an old save with no evidence_scale key loads as the full trail")
