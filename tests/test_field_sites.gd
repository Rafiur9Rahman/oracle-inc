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
	_hours_gate_the_sites()
	_a_closed_site_refuses_work()
	_the_ledger_keeps_a_reason_to_exist()
	_exposure_stays_reachable_for_a_town_player()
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
		for key in ["location", "operation", "title", "prompt", "blurb",
				"shut_blurb", "hours", "action"]:
			_check(s.has(key) and str(s[key]) != "",
				"field site %s is missing %s" % [site_id, key])
		_check(ContentDB.operation(StringName(s.get("operation", &""))) != null,
			"field site %s names an operation that exists" % site_id)
		var phases: Array = s.get("open_phases", [])
		_check(not phases.is_empty(), "field site %s is never open" % site_id)
		_check(phases.size() < TimeSystem.PHASE_COUNT,
			"field site %s is open every phase, which defeats the point of hours" % site_id)
		for phase in phases:
			_check(phase is int and phase >= 0 and phase < TimeSystem.PHASE_COUNT,
				"field site %s has an out-of-range phase %s" % [site_id, phase])
	_check(FieldSiteSystem.IN_PERSON_EVIDENCE_SCALE < 1.0,
		"an in-person job must leave less evidence than the ledger, or sites are pointless")
	_check(FieldSiteSystem.IN_PERSON_EVIDENCE_SCALE > 0.0,
		"an in-person job must still leave some trail, or the ledger is pointless")
	_check(not FieldSiteSystem.exists(&"no_such_site"), "unknown site ids are rejected")

func _hours_gate_the_sites() -> void:
	# Walking between rooms costs no phase and no action points, so without
	# hours a site would beat the ledger every single time and the City tab
	# would be dead weight. These assertions are the guard on that design.
	var always_open := true
	for phase in TimeSystem.PHASE_COUNT:
		var open_here := 0
		for site_id: StringName in FieldSiteSystem.SITES:
			if FieldSiteSystem.is_open_at(site_id, phase):
				open_here += 1
		if open_here < FieldSiteSystem.SITES.size():
			always_open = false
	_check(not always_open,
		"no phase may have every field site open, or the ledger is strictly dominated")

	_check(FieldSiteSystem.is_open_at(&"permit_office", 0),
		"the permit office keeps clerk's hours and is open in the morning")
	_check(not FieldSiteSystem.is_open_at(&"permit_office", 5),
		"Civic Hall shuts for the evening, as its own signage says")
	_check(not FieldSiteSystem.is_open_at(&"market_stalls", 5),
		"the market traders are packed up by evening")
	_check(not FieldSiteSystem.is_open_at(&"square_notice_board", 0),
		"a notice posted at dawn has no crowd to read it")
	_check(not FieldSiteSystem.is_open_at(&"no_such_site", 0),
		"an unknown site is never open")

	_check(not FieldSiteSystem.open_phase_names(&"permit_office").is_empty(),
		"a site should be able to name the hours it keeps")

func _a_closed_site_refuses_work() -> void:
	GameState.new_game(810)
	var c := GameState.campaign
	c.company.coin = 200
	c.company.action_points = 8
	var p := _seal_one(c)

	# Evening: Civic Hall is shut.
	c.phase = 5
	var chk := FieldSiteSystem.can_run(c, &"permit_office", p.id)
	_check(not chk["ok"], "a closed permit office refuses work")
	_check(str(chk["reason"]).begins_with("closed"),
		"a closed site should say it is closed, not something vaguer")
	var coin_before := c.company.coin
	_check(FieldSiteSystem.run(c, &"permit_office", p.id) == null,
		"running a closed site returns null")
	_check(c.operations.is_empty(), "a closed site records no operation")
	_check(c.company.coin == coin_before, "a closed site charges nothing")

	# The same site, the same prophecy, during clerk's hours.
	c.phase = 0
	_check(FieldSiteSystem.can_run(c, &"permit_office", p.id)["ok"],
		"the same site accepts the same work once it opens")
	_check(FieldSiteSystem.run(c, &"permit_office", p.id) != null,
		"an open permit office runs the job")

func _the_ledger_keeps_a_reason_to_exist() -> void:
	# Two guarantees, both load-bearing for the design:
	#   1. at least one operation has no site at all (private desk work), and
	#   2. the desk can do a site's job while that site is shut.
	var sited: Array = []
	for site_id: StringName in FieldSiteSystem.SITES:
		sited.append(FieldSiteSystem.operation_for(site_id))
	var unsited: Array = OperationSystem.ops_list().filter(
		func(op_id: StringName) -> bool: return not sited.has(op_id))
	_check(not unsited.is_empty(),
		"at least one operation must stay ledger-only, or the City tab has no exclusive job")

	GameState.new_game(811)
	var c := GameState.campaign
	c.company.coin = 200
	c.company.action_points = 8
	c.phase = 5   # Civic Hall shut
	var p := _seal_one(c)
	_check(not FieldSiteSystem.can_run(c, &"permit_office", p.id)["ok"],
		"test setup: the permit office should be shut at this phase")
	var oi := OperationSystem.run(c, &"bribe_official", p.id)
	_check(oi != null,
		"the desk can still do the job out of hours — that is what the ledger is for")
	if oi != null:
		_check(is_equal_approx(oi.evidence_scale, 1.0),
			"working out of hours from the desk costs the full evidence trail")

func _site_runs_the_real_operation() -> void:
	GameState.new_game(800)
	var c := GameState.campaign
	c.company.coin = 200
	c.company.action_points = 8
	c.phase = 0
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
	desk.phase = 0
	var dp := _seal_one(desk)
	var d_oi := OperationSystem.run(desk, &"bribe_official", dp.id)
	_resolve_now(desk, d_oi)
	var desk_evidence := OperationSystem.evidence_level_for(desk, dp.id)

	GameState.new_game(801)
	var field := GameState.campaign
	field.company.coin = 200
	field.company.action_points = 8
	field.phase = 0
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
	c.phase = 0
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
	c.phase = 0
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
	broke.phase = 0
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
	c.phase = 0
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
	c.phase = 0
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
	c.phase = 0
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

## Exposure must stay reachable for a player who uses the town.
##
## This is the guard on a mistake that would be very easy to make and almost
## impossible to notice: giving forge_letter a field site. It carries the
## largest suspicion_risk, and it is the only operation whose evidence a
## site-using player still pays in full. Discount it too and the best trail such
## a player can leave drops below EXPOSURE_THRESHOLD, so they can never be
## caught at all — the game's central threat quietly disappears with every test
## still green.
##
## The arithmetic mirrors ProphecySystem.resolve: concrete evidence threads
## (suspicion_risk, scaled per route) plus EVIDENCE_PER_OPERATION per operation,
## measured with no decay, which is the best case for getting caught.
func _exposure_stays_reachable_for_a_town_player() -> void:
	var ops := OperationSystem.ops_list()
	var residual: float = ProphecySystem.EVIDENCE_PER_OPERATION * ops.size()
	var scale: float = FieldSiteSystem.IN_PERSON_EVIDENCE_SCALE
	var threshold: float = ProphecySystem.EXPOSURE_THRESHOLD

	var desk_peak := residual
	var town_peak := residual
	for op_id: StringName in ops:
		var risk: float = ContentDB.operation(op_id).suspicion_risk
		desk_peak += risk
		# A town player takes the quiet route wherever one exists.
		town_peak += risk * scale if _has_site(op_id) else risk

	_check(desk_peak > threshold,
		"a desk player running every operation on one prophecy must be exposable (peak %.3f vs threshold %.2f)"
			% [desk_peak, threshold])
	_check(town_peak > threshold,
		"a player using every field site must still be exposable (peak %.3f vs threshold %.2f) — check whether an operation gained a site it should not have"
			% [town_peak, threshold])

func _has_site(op_id: StringName) -> bool:
	for site_id: StringName in FieldSiteSystem.SITES:
		if FieldSiteSystem.operation_for(site_id) == op_id:
			return true
	return false
