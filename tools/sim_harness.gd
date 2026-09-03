extends Node
## Batch prophecy simulation — surfaces dominant strategies before any UI exists
## (design doc §19 M1). Not a test; run it by hand:
##
##   godot --headless res://tools/sim_harness.tscn
##
## For every template x confidence x operation-count it resolves many seeded
## prophecies and prints mean coin / credibility / suspicion / probability and
## the verdict mix, then flags rows that look too strong (high coin, low
## suspicion) as candidate dominant strategies.

const SEEDS_PER_CELL := 200
const OP_CHAIN: Array[StringName] = [&"gather_information", &"spread_rumour", &"bribe_official", &"forge_letter"]

func _ready() -> void:
	ContentDB.ensure_loaded(true)
	if not ContentDB.errors.is_empty():
		for e in ContentDB.errors:
			push_error(e)
		get_tree().quit(1)
		return

	var world := WorldState.new()
	var rows: Array = []

	for template_id in ContentDB.ids(&"templates"):
		var tmpl := ContentDB.template(template_id)
		for conf_id in _confidence_ids_by_rank():
			for op_count in range(0, OP_CHAIN.size() + 1):
				rows.append(_run_cell(template_id, tmpl, conf_id, op_count, world))

	_print_table(rows)
	_flag_dominant(rows)
	get_tree().quit(0)

func _confidence_ids_by_rank() -> Array:
	var confs := ContentDB.all(&"confidence")
	confs.sort_custom(func(a, b): return a.rank < b.rank)
	return confs.map(func(c): return c.id)

func _run_cell(template_id: StringName, tmpl: ProphecyTemplateDef, conf_id: StringName, op_count: int, world: WorldState) -> Dictionary:
	var verdicts := {&"exact": 0, &"interpretive": 0, &"partial": 0, &"fail": 0, &"exposed": 0}
	var coin := 0.0
	var cred := 0.0
	var susp := 0.0
	var prob := 0.0
	var reward_quote := 0

	for i in SEEDS_PER_CELL:
		var p := ProphecyInstance.new()
		p.id = &"sim"
		p.template_id = template_id
		p.client_id = &"mara_venn"
		p.subject_id = tmpl.subject_id
		p.confidence_id = conf_id
		p.deadline_id = tmpl.permitted_deadlines[0]
		if not tmpl.permitted_conditions.is_empty():
			p.condition_id = tmpl.permitted_conditions[0]
		if not tmpl.permitted_symbols.is_empty():
			p.symbol_id = tmpl.permitted_symbols[0]
		for k in op_count:
			p.operations.append(OP_CHAIN[k])

		if i == 0:
			reward_quote = ProphecySystem.score(p, world).reward

		var rng := RandomNumberGenerator.new()
		rng.seed = hash("%s|%s|%d|%d" % [template_id, conf_id, op_count, i])
		var ev := 0.0
		for k in op_count:
			ev += ContentDB.operation(OP_CHAIN[k]).suspicion_risk * 0.9
		var r := ProphecySystem.resolve(p, world, rng, ev)
		verdicts[r.verdict] += 1
		coin += r.coin_delta
		cred += r.credibility_delta
		susp += r.suspicion_delta
		prob += r.final_probability

	var op_spend := 0
	for k in op_count:
		op_spend += ContentDB.operation(OP_CHAIN[k]).coin_cost

	var n := float(SEEDS_PER_CELL)
	return {
		"template": String(template_id),
		"confidence": String(conf_id),
		"ops": op_count,
		"quote": reward_quote,
		"mean_prob": prob / n,
		"net_coin": coin / n - op_spend,
		"mean_cred": cred / n,
		"mean_susp": susp / n,
		"verdicts": verdicts,
	}

func _print_table(rows: Array) -> void:
	print("template               confidence     ops  quote  P(win)  netCoin  cred   susp   verdicts(ex/in/pa/fa/xp)")
	print("".lpad(110, "-"))
	for r in rows:
		var v: Dictionary = r["verdicts"]
		print("%-22s %-13s  %d    %4d   %5.2f   %+6.1f  %+5.1f  %5.1f   %d/%d/%d/%d/%d" % [
			r["template"], r["confidence"], r["ops"], r["quote"],
			r["mean_prob"], r["net_coin"], r["mean_cred"], r["mean_susp"],
			v[&"exact"], v[&"interpretive"], v[&"partial"], v[&"fail"], v[&"exposed"],
		])

func _flag_dominant(rows: Array) -> void:
	print("")
	print("Candidate dominant strategies (net coin >= 55 and mean suspicion < 8):")
	var any := false
	for r in rows:
		if r["net_coin"] >= 55.0 and r["mean_susp"] < 8.0:
			any = true
			print("  * %s / %s / %d ops  ->  net %.1f coin, susp %.1f, cred %+.1f" % [
				r["template"], r["confidence"], r["ops"], r["net_coin"], r["mean_susp"], r["mean_cred"],
			])
	if not any:
		print("  (none)")
