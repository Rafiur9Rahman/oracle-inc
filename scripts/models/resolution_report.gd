class_name ResolutionReport
extends RefCounted
## A player-readable causal breakdown of one prophecy's resolution (design doc
## §2.2, §5.4). Deterministic: same prophecy + world + RNG state -> identical
## to_dict().

const VERDICTS := [&"exact", &"interpretive", &"partial", &"fail", &"exposed"]

## Colour + symbol, so a verdict never reads by colour alone (design doc §15).
const VERDICT_ICON := {
	&"exact": "✦", &"interpretive": "❈", &"partial": "◑", &"fail": "✕", &"exposed": "‼",
}

static func verdict_label(verdict: StringName) -> String:
	return "%s  %s" % [VERDICT_ICON.get(verdict, "•"), String(verdict).to_upper()]

var prophecy_id: StringName = &""
var base_probability: float = 0.0
## Ordered. Each: {"label": String, "delta": float, "running": float}
var factors: Array = []
var final_probability: float = 0.0
var roll: float = 0.0
var verdict: StringName = &"fail"

## Influences that did not move the probability but did change the outcome —
## a temple reading widening the room to interpret, a public proclamation
## amplifying the reaction. Plain sentences, shown under the factor list so the
## player can point at why a verdict or a delta came out the way it did.
var notes: Array = []

var credibility_delta: int = 0
var suspicion_delta: int = 0
var coin_delta: int = 0
var insight_delta: int = 0

func to_dict() -> Dictionary:
	return {
		"prophecy_id": String(prophecy_id),
		"base_probability": base_probability,
		"factors": factors.duplicate(true),
		"final_probability": final_probability,
		"roll": roll,
		"verdict": String(verdict),
		"notes": notes.duplicate(),
		"credibility_delta": credibility_delta,
		"suspicion_delta": suspicion_delta,
		"coin_delta": coin_delta,
		"insight_delta": insight_delta,
	}

func readable() -> String:
	var lines: Array[String] = []
	for f in factors:
		var sign := "+" if f["delta"] >= 0.0 else ""
		lines.append("  %-38s %s%.0f%%   -> %.0f%%" % [
			f["label"], sign, f["delta"] * 100.0, f["running"] * 100.0,
		])
	lines.append("  %-38s        roll %.0f%% vs %.0f%%" % [
		"", roll * 100.0, final_probability * 100.0,
	])
	for n in notes:
		lines.append("  · %s" % n)
	lines.append("VERDICT: %s   (cred %+d, suspicion %+d, coin %+d, insight %+d)" % [
		String(verdict).to_upper(), credibility_delta, suspicion_delta, coin_delta, insight_delta,
	])
	return "\n".join(lines)
