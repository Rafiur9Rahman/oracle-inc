class_name ProphecySystem
extends RefCounted
## Pure prophecy scoring and resolution. No nodes, no autoloads, no global RNG.
## Callers pass a WorldState and a seeded RandomNumberGenerator.
##
## DETERMINISM CONTRACT: resolve() consumes exactly RNG_DRAWS values from the
## generator, in a fixed order, BEFORE any branch. Same generator state + same
## prophecy + same world -> identical ResolutionReport.

const RNG_DRAWS := 4

## --- Verdict thresholds (design doc §5.4) --------------------------------
## Named because these are the dials that decide how often each verdict can
## happen at all, and the M20 balance sweep (tools/balance_sweep.tscn) reads
## EXPOSURE_THRESHOLD to say whether exposure is reachable under current play.
## Behaviour is unchanged from when these were inline literals.

## Evidence must exceed this before a successful prophecy can be exposed at all.
## Above it, each further point of evidence adds directly to the exposure roll.
const EXPOSURE_THRESHOLD := 0.6
## Ceiling on the exposure chance however damning the trail gets.
const EXPOSURE_MAX_CHANCE := 0.85
## Residual suspicion per operation run, on top of concrete evidence threads.
const EVIDENCE_PER_OPERATION := 0.04
## Share of a prophecy's flexibility that can turn a success interpretive.
const INTERPRETIVE_SHARE := 0.6
## A success this close under the line is the "near-miss" an interpretation saves.
const INTERPRETIVE_MARGIN := 0.12
## Below this flexibility a failed prophecy cannot be salvaged as partial.
const PARTIAL_FLEXIBILITY_FLOOR := 0.35
## A failure this close over the line can still be read as partial.
const PARTIAL_MARGIN := 0.10

## An incomplete draft (no deadline / confidence yet) still scores, using neutral
## stand-ins, so the builder can show a live reading before every slot is filled.
static func _deadline_or_default(id: StringName) -> DeadlineDef:
	var d := ContentDB.deadline(id)
	if d != null:
		return d
	var stand_in := DeadlineDef.new()
	stand_in.specificity = 0.4
	stand_in.phases_ahead = 12
	return stand_in

static func _confidence_or_default(id: StringName) -> ConfidenceDef:
	var c := ContentDB.confidence(id)
	if c != null:
		return c
	var stand_in := ConfidenceDef.new()
	stand_in.rank = 0
	stand_in.reward_mult = 1.0
	stand_in.exposure_mult = 1.0
	stand_in.credibility_gain = 2
	stand_in.credibility_loss = 3
	return stand_in

# --- Scoring -------------------------------------------------------------

static func score(p: ProphecyInstance, world: WorldState) -> ProphecyQualities:
	var tmpl := ContentDB.template(p.template_id)
	var outcome := ContentDB.outcome(tmpl.outcome_id)
	var subject := ContentDB.subject(tmpl.subject_id)
	var deadline := _deadline_or_default(p.deadline_id)
	var conf := _confidence_or_default(p.confidence_id)
	var cond := ContentDB.condition(p.condition_id)
	var sym := ContentDB.symbol(p.symbol_id)
	var client := ContentDB.client(p.client_id)

	var q := ProphecyQualities.new()
	var conf_rank01 := float(conf.rank) / 3.0

	# Specificity -- naming a person, a tight deadline, a precondition.
	q.specificity = clampf(
		0.22
		+ 0.18 * (1.0 if subject.kind == &"person" else 0.5)
		+ 0.34 * deadline.specificity
		+ (cond.specificity_add if cond else 0.0)
		+ 0.10 * conf_rank01,
		0.0, 1.0)

	# Natural probability -> difficulty.
	var natural := outcome.base_probability
	if cond:
		natural += cond.probability_mod
	natural += world.outcome_modifier(outcome.id)
	natural = clampf(natural, 0.02, 0.98)
	q.difficulty = clampf(1.0 - natural + 0.22 * (q.specificity - 0.5), 0.0, 1.0)

	# Drama -- template, outcome, prominence, symbol, condition, boldness.
	q.drama = clampf(
		0.35 * tmpl.drama + 0.35 * outcome.drama
		+ 0.30 * subject.prominence
		+ (sym.drama_add if sym else 0.0)
		+ (cond.drama_add if cond else 0.0)
		+ 0.10 * conf_rank01,
		0.0, 1.0)

	# Plausibility -- will the client believe it.
	var cred01 := clampf(float(world.credibility) / 100.0, 0.0, 1.0)
	var over_spec := maxf(0.0, q.specificity - client.vagueness_tolerance)
	q.plausibility = clampf(
		0.34 + 0.38 * client.trust + 0.30 * cred01
		- 0.55 * over_spec
		- 0.16 * client.scepticism
		- 0.12 * conf_rank01 * (1.0 - cred01),
		0.0, 1.0)

	# Flexibility -- symbol, loose condition, vague confidence.
	q.flexibility = clampf(
		0.10
		+ (sym.flexibility_add if sym else 0.0)
		+ (cond.flexibility_add if cond else 0.0)
		+ conf.flexibility_mod,
		0.0, 1.0)

	# Exposure -- how bad fulfilment looks if it was engineered.
	q.exposure = clampf(
		0.14
		+ 0.42 * q.specificity * outcome.exposure_weight
		+ 0.28 * subject.prominence
		+ 0.10 * conf.exposure_mult
		+ 0.06 * p.operations.size(),
		0.0, 1.0)

	# Reward -- client budget scaled by specificity, drama, confidence.
	var budget := 8 + client.wealth * 6
	q.reward = int(round(
		budget
		* (0.6 + 0.8 * q.specificity)
		* (0.8 + 0.6 * q.drama)
		* conf.reward_mult
	))

	return q

# --- Resolution -------------------------------------------------------------

## The deterministic factor chain (everything except the noise draw and roll).
## Returns the ordered factor list; the last entry's `running` is the pre-noise
## probability. Shared by estimate() and resolve() so the UI preview and the
## real result never disagree about the causal story.
static func _base_factors(p: ProphecyInstance, world: WorldState) -> Array:
	var tmpl := ContentDB.template(p.template_id)
	var outcome := ContentDB.outcome(tmpl.outcome_id)
	var subject := ContentDB.subject(tmpl.subject_id)
	var conf := _confidence_or_default(p.confidence_id)
	var cond := ContentDB.condition(p.condition_id)
	var client := ContentDB.client(p.client_id)

	var factors: Array = []
	var running := clampf(outcome.base_probability, 0.0, 1.0)
	factors.append({"label": "Base chance: %s" % outcome.display, "delta": running, "running": running})
	running = _chain(factors, "World conditions", running, world.outcome_modifier(outcome.id))
	if cond != null:
		running = _chain(factors, "Precondition: %s" % cond.display, running, cond.probability_mod)
	running = _chain(factors, "Disposition of %s" % subject.display, running, (client.courage - 0.5) * 0.12)
	for op_id in p.operations:
		var op := ContentDB.operation(op_id)
		if op != null:
			running = _chain(factors, "Operation: %s" % op.display, running, op.probability_effect)
	var conf_mod := 0.03 * (1.0 if conf.rank <= 1 else -1.0) * float(absi(conf.rank - 1))
	running = _chain(factors, "Stated as %s" % conf.display, running, conf_mod)
	return factors

## Best guess at the odds without rolling — for the builder / operations UI.
static func estimate(p: ProphecyInstance, world: WorldState) -> float:
	var factors := _base_factors(p, world)
	return clampf(factors[-1]["running"], 0.02, 0.98)

## `evidence_level` is the sum of open evidence weights pointing at this prophecy
## (OperationSystem.evidence_level_for). 0 for an unmanipulated prophecy.
##
## `interpretive_aid` widens the room to interpret without touching the odds —
## a temple reading that publicly agrees a symbolic fulfilment counts. It makes
## a near-miss land as "interpretive" and an outright miss as "partial".
##
## `publicity` scales the credibility and suspicion the verdict pays out, in
## both directions: proclaim a prophecy in the square and the city hears how it
## turns out, whichever way that is.
##
## Both default to the untouched values, so a resolution with no town rites
## behaves exactly as it did before M20. Neither draws from the RNG, so the
## determinism contract's fixed draw order is unchanged.
static func resolve(p: ProphecyInstance, world: WorldState, rng: RandomNumberGenerator,
		evidence_level: float = 0.0, interpretive_aid: float = 0.0,
		publicity: float = 1.0) -> ResolutionReport:
	var outcome := ContentDB.outcome(ContentDB.template(p.template_id).outcome_id)
	var conf := _confidence_or_default(p.confidence_id)
	var q := score(p, world)

	# --- all randomness drawn up front, fixed order (see DETERMINISM CONTRACT) ---
	var noise := rng.randfn(0.0, 0.05)
	var roll := rng.randf()
	var exposure_roll := rng.randf()
	var interp_roll := rng.randf()

	var r := ResolutionReport.new()
	r.prophecy_id = p.id
	r.base_probability = outcome.base_probability
	r.factors = _base_factors(p, world)

	var running: float = r.factors[-1]["running"]
	running = _push(r, "Unforeseen factors", running, noise)
	r.final_probability = clampf(running, 0.02, 0.98)
	r.roll = roll
	var success := roll < r.final_probability

	# Concrete trail (evidence threads) + a small residual from having acted.
	var evidence := evidence_level + EVIDENCE_PER_OPERATION * p.operations.size()

	# A temple reading widens the room to interpret. q itself is left alone so
	# the prophecy's own qualities stay the prophecy's own qualities.
	var flexibility := clampf(q.flexibility + interpretive_aid, 0.0, 1.0)

	if success:
		if p.operations.size() > 0 and exposure_roll < clampf(
				evidence - EXPOSURE_THRESHOLD, 0.0, EXPOSURE_MAX_CHANCE):
			r.verdict = &"exposed"
		elif interp_roll < flexibility * INTERPRETIVE_SHARE 				and roll > r.final_probability - INTERPRETIVE_MARGIN:
			r.verdict = &"interpretive"
		else:
			r.verdict = &"exact"
	else:
		if flexibility > PARTIAL_FLEXIBILITY_FLOOR and roll < r.final_probability + PARTIAL_MARGIN:
			r.verdict = &"partial"
		else:
			r.verdict = &"fail"

	_apply_rewards(r, q, conf, evidence, p.operations.size(), outcome.base_probability)

	if interpretive_aid > 0.0:
		r.notes.append("A temple reading stood behind it, widening what could count as fulfilment.")
	if not is_equal_approx(publicity, 1.0):
		r.credibility_delta = int(round(r.credibility_delta * publicity))
		r.suspicion_delta = int(round(r.suspicion_delta * publicity))
		r.notes.append("You proclaimed it in the square, so the city heard how it ended.")
	return r

# --- helpers -------------------------------------------------------------

static func _chain(factors: Array, label: String, running: float, delta: float) -> float:
	var next := clampf(running + delta, 0.0, 1.0)
	factors.append({"label": label, "delta": delta, "running": next})
	return next

static func _push(r: ResolutionReport, label: String, running: float, delta: float) -> float:
	var next := clampf(running + delta, 0.0, 1.0)
	r.factors.append({"label": label, "delta": delta, "running": next})
	return next

static func _apply_rewards(r: ResolutionReport, q: ProphecyQualities, conf: ConfidenceDef, evidence: float, op_count: int, base_prob: float) -> void:
	match r.verdict:
		&"exact":
			r.coin_delta = q.reward
			r.credibility_delta = conf.credibility_gain
			r.suspicion_delta = int(round(evidence * 6.0)) if op_count > 0 else 0
		&"interpretive":
			r.coin_delta = int(round(q.reward * 0.85))
			r.credibility_delta = int(round(conf.credibility_gain * 0.6))
			r.suspicion_delta = int(round(evidence * 4.0))
		&"partial":
			r.coin_delta = int(round(q.reward * 0.4))
			r.credibility_delta = 0
			r.suspicion_delta = int(round(evidence * 3.0))
		&"fail":
			r.coin_delta = int(round(q.reward * 0.15))
			r.credibility_delta = -conf.credibility_loss
			r.suspicion_delta = 0
		&"exposed":
			r.coin_delta = int(round(q.reward * 0.5))
			r.credibility_delta = int(round(conf.credibility_gain * 0.3))
			r.suspicion_delta = int(round(evidence * 10.0))
	r.insight_delta = 1
	if base_prob < 0.3:
		r.insight_delta += 1
	if r.verdict == &"exposed":
		r.insight_delta += 1
