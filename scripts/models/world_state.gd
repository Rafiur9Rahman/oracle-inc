class_name WorldState
extends RefCounted
## Minimal world context for M1 scoring/resolution. M2 expands this with faction
## values, district heat over time and scheduled shifts.

var week: int = 1
var credibility: int = 20
var suspicion: int = 0

## StringName -> float. A standing world nudge toward or away from an outcome.
var outcome_bias: Dictionary = {}

func outcome_modifier(outcome_id: StringName) -> float:
	return float(outcome_bias.get(outcome_id, 0.0))

func to_dict() -> Dictionary:
	return {
		"week": week,
		"credibility": credibility,
		"suspicion": suspicion,
		"outcome_bias": _bias_as_strings(),
	}

static func from_dict(d: Dictionary) -> WorldState:
	var w := WorldState.new()
	w.week = int(d.get("week", 1))
	w.credibility = int(d.get("credibility", 20))
	w.suspicion = int(d.get("suspicion", 0))
	for k in (d.get("outcome_bias", {}) as Dictionary):
		w.outcome_bias[StringName(k)] = float(d["outcome_bias"][k])
	return w

func _bias_as_strings() -> Dictionary:
	var out := {}
	for k in outcome_bias:
		out[String(k)] = outcome_bias[k]
	return out
