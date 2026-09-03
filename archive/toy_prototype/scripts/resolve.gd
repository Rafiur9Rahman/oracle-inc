class_name Resolve
extends RefCounted
## Pure resolution logic. No state, no nodes. Given a boldness + action + rng,
## return what should happen. The caller applies it to GameState.

static func run(boldness: String, action: String, rng: RandomNumberGenerator) -> Dictionary:
	var b: Dictionary = Balance.BOLDNESS[boldness]
	var a: Dictionary = Balance.ACTION[action]

	var chance: float = minf(float(b["base"]) + float(a["bonus"]), Balance.SUCCESS_CAP)
	var success: bool = rng.randf() < chance

	var gold_delta: int = -int(a["cost"])
	var suspicion_delta: int = int(a["suspicion"])
	var rep_delta: int

	if success:
		gold_delta += int(b["win_gold"])
		rep_delta = int(b["win_rep"])
	else:
		rep_delta = int(b["loss_rep"])
		suspicion_delta += Balance.FAIL_SUSPICION

	return {
		"success": success,
		"chance": chance,
		"gold_delta": gold_delta,
		"rep_delta": rep_delta,
		"suspicion_delta": suspicion_delta,
	}
