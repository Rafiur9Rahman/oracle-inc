extends RefCounted
## M2: TimeSystem clock — phase/week cadence, AP refill, scenario termination
## with no soft-lock, hard fail, RNG surviving the save boundary, and autosave
## firing on a phase advance.

var failures: Array[String] = []

func run() -> Array[String]:
	failures.clear()
	ContentDB.ensure_loaded()
	_fresh_campaign()
	_week_rollover_refills_action_points()
	_full_scenario_terminates_without_softlock()
	_hard_fail_on_suspicion_limit()
	_resolution_survives_the_save_boundary()
	_autosave_fires_on_phase_advance()
	return failures

func _check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)

func _scenario() -> ScenarioDef:
	return ContentDB.scenario

func _fresh_campaign() -> void:
	var c := Campaign.new_from_scenario(_scenario(), 42)
	_check(c.week == 1 and c.phase == 0, "new campaign is not at week 1, phase 0")
	_check(c.company.coin == _scenario().start_coin, "start coin does not match the scenario")
	_check(not c.ended, "a new campaign is already ended")

func _week_rollover_refills_action_points() -> void:
	var c := Campaign.new_from_scenario(_scenario(), 1)
	c.company.action_points = 0
	for i in TimeSystem.PHASE_COUNT:
		TimeSystem.advance_phase(c)
	_check(c.week == 2 and c.phase == 0, "six phases did not land on week 2 phase 0")
	_check(c.company.action_points == _scenario().action_points_per_week,
		"action points were not refilled at the start of the new week")

func _full_scenario_terminates_without_softlock() -> void:
	var c := Campaign.new_from_scenario(_scenario(), 7)
	var steps := 0
	while not c.ended and steps < 1000:
		TimeSystem.advance_phase(c)
		steps += 1
	_check(c.ended, "the scenario never ended (soft-lock)")
	_check(steps <= _scenario().weeks * TimeSystem.PHASE_COUNT + TimeSystem.PHASE_COUNT,
		"scenario took an unreasonable %d phases to end" % steps)
	_check(c.ending_id in [&"trusted_oracle", &"forgotten_street_teller"],
		"unexpected end-of-run ending id: %s" % c.ending_id)

	var w := c.week
	var p := c.phase
	_check(not TimeSystem.advance_phase(c), "advance_phase on an ended campaign returned true")
	_check(c.week == w and c.phase == p, "advance_phase mutated an already-ended campaign")

func _hard_fail_on_suspicion_limit() -> void:
	var c := Campaign.new_from_scenario(_scenario(), 1)
	c.company.suspicion = _scenario().lose_suspicion
	TimeSystem.advance_phase(c)
	_check(c.ended and c.ending_id == &"exposed_fraud",
		"suspicion at the scenario limit did not end the campaign as exposed_fraud")

func _resolution_survives_the_save_boundary() -> void:
	var c := Campaign.new_from_scenario(_scenario(), 123456)
	c.rng.stream(&"resolution").randi()
	c.rng.stream(&"resolution").randf()

	var tmpl := ContentDB.template(&"grain_gambit")
	var p := ProphecyInstance.new()
	p.id = &"x"
	p.template_id = &"grain_gambit"
	p.client_id = &"toma_scrivener"
	p.subject_id = tmpl.subject_id
	p.confidence_id = &"omen"
	p.deadline_id = tmpl.permitted_deadlines[0]
	c.prophecies.append(p)

	var json := JSON.stringify(Serializer.to_primitive(c.to_dict()))
	var c2 := Campaign.from_dict(Serializer.from_primitive(JSON.parse_string(json)))

	var r1 := ProphecySystem.resolve(p, c.world_view(), c.rng.stream(&"resolution"))
	var r2 := ProphecySystem.resolve(c2.prophecies[0], c2.world_view(), c2.rng.stream(&"resolution"))
	_check(r1.to_dict() == r2.to_dict(), "resolution differs after a Campaign to_dict -> JSON -> from_dict round-trip")

func _autosave_fires_on_phase_advance() -> void:
	_clear_saves()
	GameState.new_game(999)
	_check(GameState.active, "GameState.new_game did not activate a campaign")

	for i in 9:  # a week and a half
		TimeSystem.advance_phase(GameState.campaign)
	_check(SaveManager.has_any_save(), "no autosave was written after phases advanced")

	var week := GameState.campaign.week
	var phase := GameState.campaign.phase
	var coin := GameState.campaign.company.coin
	var ap := GameState.campaign.company.action_points

	# Reload the newest autosave through the real file path.
	var data := SaveManager.read(SaveManager.newest_slot())
	GameState.reset()
	GameState.from_dict(data)
	_check(GameState.campaign != null, "reloaded autosave produced no campaign")
	_check(GameState.campaign.week == week and GameState.campaign.phase == phase,
		"reloaded week/phase does not match what was saved")
	_check(GameState.campaign.company.coin == coin and GameState.campaign.company.action_points == ap,
		"reloaded resources do not match what was saved")

	GameState.reset()
	_clear_saves()

func _clear_saves() -> void:
	var d := DirAccess.open("user://saves")
	if d == null:
		return
	for f in d.get_files():
		d.remove(f)
