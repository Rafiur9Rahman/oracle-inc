extends Node
## Headless balance sweep for the M20 town layer.
##   godot --headless res://tools/balance_sweep.tscn
##   godot --headless res://tools/balance_sweep.tscn -- --seeds 200
##
## Dev tool, not a test: it asserts nothing and always exits 0. It answers the
## questions the M20 tuning numbers cannot be reasoned about from the code —
##
##   Does the ledger still have a job once field sites exist?
##   Is walking to a site worth the trip?
##   Is the square proclamation ever worth its risk, or is it a trap?
##
## Each strategy is an auto-player driven through the real systems, so the
## numbers below come from the same code the game runs. Same seed + same
## strategy always produces the same campaign.

const DEFAULT_SEEDS := 120

## Every strategy plays identically except for how it reaches the city.
##   ops    — run operations at all
##   sites  — prefer a field site when one is open for that operation
##   rites  — town rites to perform on each sealed prophecy
const STRATEGIES := {
	"quiet": {
		"blurb": "seal prophecies, never touch the city",
		"ops": false, "sites": false, "rites": [],
	},
	"desk": {
		"blurb": "operations from the ledger only (pre-M20 behaviour)",
		"ops": true, "sites": false, "rites": [],
	},
	"walker": {
		"blurb": "operations in person when a site is open, else the desk",
		"ops": true, "sites": true, "rites": [],
	},
	"devout": {
		"blurb": "walker + a temple reading on every prophecy",
		"ops": true, "sites": true, "rites": [&"temple_reading"],
	},
	"loudmouth": {
		"blurb": "devout + proclaim every prophecy in the square",
		"ops": true, "sites": true,
		"rites": [&"temple_reading", &"square_proclamation"],
	},
}

func _ready() -> void:
	ContentDB.ensure_loaded()
	var seeds := _seed_count()
	print("Oracle Inc. — M20 town balance sweep")
	print("%d seeds per strategy, 7-week scenario, all through the real systems.\n" % seeds)
	_print_tuning()

	var rows: Array = []
	for name: String in STRATEGIES:
		rows.append(_run_strategy(name, seeds))

	_print_exposure_math()
	_print_outcomes(rows)
	_print_routes(rows)
	_print_verdicts(rows)
	_print_reading(rows)
	get_tree().quit(0)

func _seed_count() -> int:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--seeds")
	if i >= 0 and i + 1 < args.size() and args[i + 1].is_valid_int():
		return maxi(1, args[i + 1].to_int())
	return DEFAULT_SEEDS

func _print_tuning() -> void:
	print("Tuning under test:")
	print("  IN_PERSON_EVIDENCE_SCALE  %.2f" % FieldSiteSystem.IN_PERSON_EVIDENCE_SCALE)
	print("  TEMPLE_INTERPRETIVE_AID   %.2f" % TownRiteSystem.TEMPLE_INTERPRETIVE_AID)
	print("  SQUARE_PUBLICITY          %.2f" % TownRiteSystem.SQUARE_PUBLICITY)
	for site_id: StringName in FieldSiteSystem.SITES:
		print("  %-24s open %s -> %s" % [
			site_id,
			str(FieldSiteSystem.SITES[site_id]["open_phases"]),
			FieldSiteSystem.operation_for(site_id),
		])
	print("")

## Exposure is the game's central threat, and whether it can fire at all is a
## property of the content numbers, not of play. This works it out directly from
## suspicion_risk, the per-operation residual and EXPOSURE_THRESHOLD, so it stays
## correct when any of them are tuned.
func _print_exposure_math() -> void:
	print("CAN EXPOSURE HAPPEN AT ALL?")
	var ops := OperationSystem.ops_list()
	var residual: float = ProphecySystem.EVIDENCE_PER_OPERATION * ops.size()

	var full := 0.0
	var sited := 0.0
	var unsited := 0.0
	for op_id: StringName in ops:
		var risk: float = ContentDB.operation(op_id).suspicion_risk
		full += risk
		if _site_for(op_id) != &"":
			sited += risk
		else:
			unsited += risk

	var scale: float = FieldSiteSystem.IN_PERSON_EVIDENCE_SCALE
	var desk_peak := full + residual
	var mixed_peak := sited * scale + unsited + residual
	var all_person_peak := full * scale + residual
	var threshold: float = ProphecySystem.EXPOSURE_THRESHOLD

	print("  every operation on one prophecy, no decay — the best case for getting caught:")
	print("    all from the desk        %.3f   %s" % [desk_peak, _verdict_line(desk_peak, threshold)])
	print("    in person where possible %.3f   %s" % [mixed_peak, _verdict_line(mixed_peak, threshold)])
	print("    in person hypothetically %.3f   %s" % [all_person_peak, _verdict_line(all_person_peak, threshold)])
	print("  (threshold %.2f, per-operation residual %.2f, evidence also decays %.2f/week)" % [
		threshold, residual, OperationSystem.DECAY_PER_WEEK])
	print("  Reaching any of these means running all %d operations on ONE prophecy," % ops.size())
	var cost := 0
	for op_id: StringName in ops:
		cost += ContentDB.operation(op_id).coin_cost
	print("  which costs %d coin. Compare that with what a whole campaign spends below." % cost)
	print("")

func _verdict_line(peak: float, threshold: float) -> String:
	if peak <= threshold:
		return "<- CANNOT be exposed, ever"
	return "-> up to %.0f%% exposure chance" % (100.0 * minf(
		peak - threshold, ProphecySystem.EXPOSURE_MAX_CHANCE))

# --- the auto-player -----------------------------------------------------

func _run_strategy(name: String, seeds: int) -> Dictionary:
	var s: Dictionary = STRATEGIES[name]
	var acc := {
		"name": name, "blurb": str(s["blurb"]),
		"endings": {}, "verdicts": {},
		"credibility": 0.0, "suspicion": 0.0, "coin": 0.0,
		"ops_desk": 0, "ops_site": 0, "ops_blocked_shut": 0,
		"rites": 0, "evidence": 0.0, "prophecies": 0,
		# Peak evidence is what the "exposed" check actually reads; end-of-run
		# open evidence has already decayed and says almost nothing.
		"peak_evidence": 0.0, "ops_coin": 0,
	}
	for i in seeds:
		var c := Campaign.new_from_scenario(ContentDB.scenario, 20000 + i * 97)
		acc["_run_peak"] = 0.0
		acc["_run_spend"] = 0
		_play(c, s, acc)
		acc["peak_evidence"] += float(acc["_run_peak"])
		acc["ops_coin"] += int(acc["_run_spend"])
		acc["endings"][c.ending_id] = int(acc["endings"].get(c.ending_id, 0)) + 1
		acc["credibility"] += c.company.credibility
		acc["suspicion"] += c.company.suspicion
		acc["coin"] += c.company.coin
		acc["prophecies"] += c.prophecies.size()
		acc["evidence"] += OperationSystem.total_open_evidence(c)
		for p: ProphecyInstance in c.prophecies:
			var v := str((p.report as Dictionary).get("verdict", "unresolved"))
			acc["verdicts"][v] = int(acc["verdicts"].get(v, 0)) + 1
	acc["seeds"] = seeds
	return acc

func _play(c: Campaign, s: Dictionary, acc: Dictionary) -> void:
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

		# Rites first: they cost an action, and a player who wants one would
		# secure it before spending the rest of the day on operations.
		for rite_id: StringName in (s["rites"] as Array):
			for p: ProphecyInstance in c.prophecies:
				if p.status != &"sealed":
					continue
				if TownRiteSystem.can_perform(c, rite_id, p.id)["ok"]:
					if TownRiteSystem.perform(c, rite_id, p.id):
						acc["rites"] = int(acc["rites"]) + 1

		# Operations, attempted every phase rather than only at the Operations
		# phase — the whole point of site hours is that *when* you act matters,
		# and a player who plans will act in the morning if the traders are
		# only there in the morning.
		if bool(s["ops"]):
			_try_operations(c, s, acc)

		# Sample the trail every phase and keep the high-water mark.
		for p: ProphecyInstance in c.prophecies:
			if p.status == &"sealed":
				var lvl := OperationSystem.evidence_level_for(c, p.id) + 0.04 * p.operations.size()
				acc["_run_peak"] = maxf(float(acc["_run_peak"]), lvl)

		TimeSystem.advance_phase(c)

func _try_operations(c: Campaign, s: Dictionary, acc: Dictionary) -> void:
	for p: ProphecyInstance in c.prophecies:
		if p.status != &"sealed":
			continue
		for op_id: StringName in OperationSystem.ops_list():
			if OperationSystem.already_applied(c, p.id, op_id):
				continue
			if not OperationSystem.can_run(c, op_id, p.id)["ok"]:
				continue

			var site := _site_for(op_id)
			if bool(s["sites"]) and site != &"":
				if FieldSiteSystem.can_run(c, site, p.id)["ok"]:
					if FieldSiteSystem.run(c, site, p.id) != null:
						acc["ops_site"] = int(acc["ops_site"]) + 1
						acc["_run_spend"] = int(acc["_run_spend"]) + ContentDB.operation(op_id).coin_cost
					continue
				# The site exists but is shut. A player who wants the quieter
				# route waits; this strategy waits too, and we count the wait.
				acc["ops_blocked_shut"] = int(acc["ops_blocked_shut"]) + 1
				continue
			if OperationSystem.run(c, op_id, p.id) != null:
				acc["ops_desk"] = int(acc["ops_desk"]) + 1
				acc["_run_spend"] = int(acc["_run_spend"]) + ContentDB.operation(op_id).coin_cost

func _site_for(op_id: StringName) -> StringName:
	for site_id: StringName in FieldSiteSystem.SITES:
		if FieldSiteSystem.operation_for(site_id) == op_id:
			return site_id
	return &""

# --- reporting -----------------------------------------------------------

func _print_outcomes(rows: Array) -> void:
	print("OUTCOMES  (mean per run)")
	print("  %-11s %8s %8s %8s %9s %9s   %s" % [
		"strategy", "cred", "susp", "coin", "op spend", "peak evid", "endings"])
	for r in rows:
		var n := float(r["seeds"])
		print("  %-11s %8.1f %8.1f %8.1f %9.1f %9.2f   %s" % [
			r["name"], float(r["credibility"]) / n, float(r["suspicion"]) / n,
			float(r["coin"]) / n, float(r["ops_coin"]) / n,
			float(r["peak_evidence"]) / n, _top(r["endings"]),
		])
	print("")

func _print_routes(rows: Array) -> void:
	print("ROUTES  (total across all runs)")
	print("  %-11s %10s %10s %12s %8s" % ["strategy", "desk ops", "site ops", "waited/shut", "rites"])
	for r in rows:
		print("  %-11s %10d %10d %12d %8d" % [
			r["name"], r["ops_desk"], r["ops_site"], r["ops_blocked_shut"], r["rites"],
		])
	print("")

func _print_verdicts(rows: Array) -> void:
	print("VERDICTS  (%% of resolved prophecies)")
	var keys := ["exact", "interpretive", "partial", "fail", "exposed"]
	print("  %-11s %s" % ["strategy", " ".join(keys.map(func(k: String) -> String: return "%12s" % k))])
	for r in rows:
		var total := 0
		for k in r["verdicts"]:
			total += int(r["verdicts"][k])
		var cells: Array[String] = []
		for k in keys:
			var v := int(r["verdicts"].get(k, 0))
			cells.append("%11.1f%%" % (100.0 * v / maxf(1.0, total)))
		print("  %-11s %s" % [r["name"], " ".join(cells)])
	print("")

## The part a human actually needs: does each route still have a job?
func _print_reading(rows: Array) -> void:
	print("READING")
	var by_name := {}
	for r in rows:
		by_name[r["name"]] = r

	var desk: Dictionary = by_name["desk"]
	var walker: Dictionary = by_name["walker"]
	var loud: Dictionary = by_name["loudmouth"]
	var devout: Dictionary = by_name["devout"]
	var n := float(desk["seeds"])

	var ev_desk := float(desk["peak_evidence"]) / n
	var ev_walk := float(walker["peak_evidence"]) / n
	print("  · peak evidence on one prophecy: desk %.2f vs walker %.2f (%+.0f%%)" % [
		ev_desk, ev_walk, 100.0 * (ev_walk - ev_desk) / maxf(0.01, ev_desk)])
	print("    exposure needs peak > %.2f before it can fire at all." % ProphecySystem.EXPOSURE_THRESHOLD)

	var quiet: Dictionary = by_name["quiet"]
	print("  · coin: doing nothing %.1f vs desk %.1f vs walker %.1f" % [
		float(quiet["coin"]) / n, float(desk["coin"]) / n, float(walker["coin"]) / n])
	if float(quiet["coin"]) > float(desk["coin"]) and float(quiet["coin"]) > float(walker["coin"]):
		print("    ! doing nothing is the richest line — operations are still coin-negative")
	if int(walker["ops_desk"]) == 0:
		print("    ! the walker never used the ledger: hours are too generous, sites dominate")
	elif int(walker["ops_site"]) == 0:
		print("    ! the walker never reached a site: hours are too tight, sites are decoration")
	else:
		print("    ok: the walker used both routes (%d desk / %d in person)" % [
			walker["ops_desk"], walker["ops_site"]])

	var soft := func(r: Dictionary) -> float:
		var total := 0
		for k in r["verdicts"]:
			total += int(r["verdicts"][k])
		var s := int(r["verdicts"].get("interpretive", 0)) + int(r["verdicts"].get("partial", 0))
		return 100.0 * s / maxf(1.0, total)
	print("  · softened verdicts (interpretive+partial): walker %.1f%% vs devout %.1f%%" % [
		soft.call(walker), soft.call(devout)])

	print("  · proclaiming: credibility %.1f -> %.1f, suspicion %.1f -> %.1f" % [
		float(devout["credibility"]) / n, float(loud["credibility"]) / n,
		float(devout["suspicion"]) / n, float(loud["suspicion"]) / n])
	if float(loud["credibility"]) <= float(devout["credibility"]):
		print("    ! proclaiming lost credibility on average — a trap unless the risk is priced in")
	else:
		print("    proclaiming paid off on average for this auto-player's prophecy choices")
	print("")
	print("Numbers are one crude auto-player, not a real player. Treat as a")
	print("dominance check, not a fun check.")

func _top(counts: Dictionary) -> String:
	var best := ""
	var best_n := -1
	var parts: Array[String] = []
	for k in counts:
		if int(counts[k]) > best_n:
			best_n = int(counts[k])
			best = str(k)
	for k in counts:
		parts.append("%s %d" % [k, int(counts[k])])
	parts.sort()
	return ", ".join(parts)
