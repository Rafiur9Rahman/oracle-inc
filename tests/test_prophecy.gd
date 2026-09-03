extends RefCounted
## M1: prophecy scoring monotonicity + resolution determinism.

var failures: Array[String] = []
var _world := WorldState.new()

func run() -> Array[String]:
	failures.clear()
	ContentDB.ensure_loaded()
	_world = WorldState.new()
	_specificity_rises_with_condition()
	_specificity_rises_with_tighter_deadline()
	_reward_and_exposure_rise_with_confidence()
	_flexibility_rises_with_symbol()
	_resolution_is_deterministic()
	_resolution_survives_rng_json_roundtrip()
	_resolution_consumes_fixed_draws()
	_success_rate_tracks_probability()
	return failures

func _check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)

func _mk(template_id: StringName, confidence_id: StringName, deadline_id := &"", condition_id := &"", symbol_id := &"", ops: Array = []) -> ProphecyInstance:
	var t := ContentDB.template(template_id)
	var p := ProphecyInstance.new()
	p.id = &"test_prophecy"
	p.template_id = template_id
	p.client_id = &"mara_venn"
	p.subject_id = t.subject_id
	p.confidence_id = confidence_id
	p.deadline_id = deadline_id if deadline_id != &"" else t.permitted_deadlines[0]
	p.condition_id = condition_id
	p.symbol_id = symbol_id
	p.operations.assign(ops)
	return p

# --- scoring monotonicity -----------------------------------------------

func _specificity_rises_with_condition() -> void:
	var without := ProphecySystem.score(_mk(&"market_permit", &"omen", &"next_market_day"), _world)
	var with_c := ProphecySystem.score(_mk(&"market_permit", &"omen", &"next_market_day", &"sign_from_harbour"), _world)
	_check(with_c.specificity > without.specificity, "adding a condition did not raise specificity")
	_check(with_c.difficulty > without.difficulty, "adding a condition did not raise difficulty")
	_check(with_c.flexibility > without.flexibility, "adding a condition did not raise flexibility")

func _specificity_rises_with_tighter_deadline() -> void:
	var tight := ProphecySystem.score(_mk(&"market_permit", &"omen", &"this_week"), _world)
	var loose := ProphecySystem.score(_mk(&"market_permit", &"omen", &"before_full_moon"), _world)
	_check(tight.specificity > loose.specificity, "tighter deadline did not raise specificity")

func _reward_and_exposure_rise_with_confidence() -> void:
	var low := ProphecySystem.score(_mk(&"seat_on_the_council", &"possibility", &"before_full_moon"), _world)
	var high := ProphecySystem.score(_mk(&"seat_on_the_council", &"sacred", &"before_full_moon"), _world)
	_check(high.reward > low.reward, "higher confidence did not raise reward")
	_check(high.exposure > low.exposure, "higher confidence did not raise exposure")

func _flexibility_rises_with_symbol() -> void:
	var plain := ProphecySystem.score(_mk(&"harbour_omen", &"omen", &"this_week"), _world)
	var symbolic := ProphecySystem.score(_mk(&"harbour_omen", &"omen", &"this_week", &"", &"red_bird"), _world)
	_check(symbolic.flexibility > plain.flexibility, "adding a symbol did not raise flexibility")
	_check(symbolic.drama > plain.drama, "adding a symbol did not raise drama")

# --- resolution determinism -------------------------------------------

func _resolution_is_deterministic() -> void:
	var p := _mk(&"fall_of_a_rival", &"certain", &"before_full_moon", &"bells_ring_thrice", &"broken_wheel", [&"spread_rumour", &"bribe_official"])
	for test_seed in [1, 99, 500000, 7777777]:
		var a := RandomNumberGenerator.new()
		var b := RandomNumberGenerator.new()
		a.seed = test_seed
		b.seed = test_seed
		var ra := ProphecySystem.resolve(p, _world, a)
		var rb := ProphecySystem.resolve(p, _world, b)
		_check(ra.to_dict() == rb.to_dict(), "resolve() not deterministic at seed %d" % test_seed)

func _resolution_survives_rng_json_roundtrip() -> void:
	var streams := RngStreams.new(24680)
	streams.stream(&"resolution").randi()  # advance a little
	var snap: Variant = JSON.parse_string(JSON.stringify(streams.snapshot()))

	var p := _mk(&"grain_gambit", &"omen", &"next_market_day", &"watch_looks_away")
	var direct := ProphecySystem.resolve(p, _world, streams.stream(&"resolution"))

	var restored := RngStreams.new(0)
	restored.restore(snap)
	var after := ProphecySystem.resolve(p, _world, restored.stream(&"resolution"))
	_check(direct.to_dict() == after.to_dict(), "resolution differs after RNG snapshot -> JSON -> restore")

func _resolution_consumes_fixed_draws() -> void:
	# Different prophecies land on different verdicts, but resolve() must draw
	# the same number of RNG values, so the generator ends in the same state.
	var likely_hit := _mk(&"the_fever_breaks", &"possibility", &"this_week")
	var likely_miss := _mk(&"a_public_shaming", &"sacred", &"within_the_season", &"bells_ring_thrice", &"broken_wheel")

	var g1 := RandomNumberGenerator.new()
	var g2 := RandomNumberGenerator.new()
	g1.seed = 314159
	g2.seed = 314159
	ProphecySystem.resolve(likely_hit, _world, g1)
	ProphecySystem.resolve(likely_miss, _world, g2)
	_check(g1.state == g2.state, "resolve() consumed a different number of RNG draws depending on the prophecy")

func _success_rate_tracks_probability() -> void:
	var total := 400
	var non_fail := 0
	var prob_sum := 0.0
	var p := _mk(&"grain_gambit", &"omen", &"next_market_day")
	for i in total:
		var rng := RandomNumberGenerator.new()
		rng.seed = 100000 + i
		var r := ProphecySystem.resolve(p, _world, rng)
		prob_sum += r.final_probability
		if r.verdict != &"fail":
			non_fail += 1
	var rate := float(non_fail) / total
	var mean_p := prob_sum / total
	_check(absf(rate - mean_p) < 0.10,
		"success rate %.3f drifts from mean probability %.3f" % [rate, mean_p])
