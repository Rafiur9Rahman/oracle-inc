class_name EventSystem
extends RefCounted
## Selects one authored event to present, by condition + priority + cooldown +
## one-shot, and applies the chosen effects. Pure logic on a Campaign.
## Bookkeeping lives in campaign.flags.

static func pick(c: Campaign) -> EventDef:
	if not String(c.flags.get("pending_event", "")).is_empty():
		return null
	var best: EventDef = null
	for e: EventDef in ContentDB.all(&"events"):
		if not _eligible(c, e):
			continue
		if best == null or e.priority > best.priority \
				or (e.priority == best.priority and String(e.id) < String(best.id)):
			best = e
	return best

## Called by TimeSystem at the Morning Intelligence phase.
static func tick(c: Campaign) -> void:
	if c.ended:
		return
	var e := pick(c)
	if e == null:
		return
	c.flags["pending_event"] = String(e.id)
	EventBus.event_triggered.emit(e.id)

static func pending(c: Campaign) -> StringName:
	return StringName(c.flags.get("pending_event", ""))

static func apply_choice(c: Campaign, event_id: StringName, choice_id: StringName) -> void:
	var e := ContentDB.event(event_id)
	if e == null:
		return
	var effects: Dictionary = {}
	for ch in e.choices:
		if String(ch.get("id", "")) == String(choice_id):
			effects = ch.get("effects", {})
			break

	c.grant({
		"suspicion": int(effects.get("suspicion", 0)),
		"credibility": int(effects.get("credibility", 0)),
		"coin": int(effects.get("coin", 0)),
		"insight": int(effects.get("insight", 0)),
	})
	for k in (effects.get("set_flags", {}) as Dictionary):
		c.flags[k] = effects["set_flags"][k]
	if not String(effects.get("end", "")).is_empty():
		c.flags["forced_ending"] = String(effects["end"])

	var fired: Array = (c.flags.get("events_fired", []) as Array).duplicate()
	fired.append(String(event_id))
	c.flags["events_fired"] = fired
	if e.cooldown_weeks > 0:
		var cd: Dictionary = (c.flags.get("event_cooldowns", {}) as Dictionary).duplicate()
		cd[String(event_id)] = c.week + e.cooldown_weeks
		c.flags["event_cooldowns"] = cd

	c.flags["pending_event"] = ""
	EventBus.event_resolved.emit(event_id, choice_id)

# --- internals ---------------------------------------------------------

static func _eligible(c: Campaign, e: EventDef) -> bool:
	if e.one_shot and (c.flags.get("events_fired", []) as Array).has(String(e.id)):
		return false
	var cd: Dictionary = c.flags.get("event_cooldowns", {})
	if int(cd.get(String(e.id), 0)) > c.week:
		return false
	for clause in e.trigger_conditions:
		var v := _value(c, String(clause.get("key", "")))
		if not _holds(v, String(clause.get("op", ">=")), float(clause.get("value", 0))):
			return false
	return true

static func _value(c: Campaign, key: String) -> float:
	if key.begins_with("flag:"):
		return float(c.flags.get(key.substr(5), 0))
	match key:
		"suspicion": return float(c.company.suspicion)
		"credibility": return float(c.company.credibility)
		"coin": return float(c.company.coin)
		"insight": return float(c.company.insight)
		"week": return float(c.week)
		"evidence_total": return OperationSystem.total_open_evidence(c)
		"prophecies_resolved":
			return float(c.prophecies.filter(func(p: ProphecyInstance) -> bool: return p.status == &"resolved").size())
	return 0.0

static func _holds(a: float, op: String, b: float) -> bool:
	match op:
		">=": return a >= b
		"<=": return a <= b
		">": return a > b
		"<": return a < b
		"==", "=": return is_equal_approx(a, b)
		"!=": return not is_equal_approx(a, b)
	return false
