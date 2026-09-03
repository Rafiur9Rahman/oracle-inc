class_name ProphecyBuilder
extends RefCounted
## Pure helpers for assembling a prophecy from a template's permitted components,
## scoring the draft, and sealing it into the campaign. No nodes.

const SLOT_PROP := {
	&"deadline": "deadline_id",
	&"condition": "condition_id",
	&"symbol": "symbol_id",
	&"confidence": "confidence_id",
}

static func templates_for(client_id: StringName) -> Array:
	var cd := ContentDB.client(client_id)
	return cd.requestable_templates.duplicate() if cd != null else []

static func new_draft(template_id: StringName, client_id: StringName, week: int) -> ProphecyInstance:
	var t := ContentDB.template(template_id)
	var p := ProphecyInstance.new()
	p.template_id = template_id
	p.client_id = client_id
	p.subject_id = t.subject_id if t != null else &""
	p.created_week = week
	p.status = &"draft"
	return p

static func permitted(template_id: StringName, slot: StringName) -> Array:
	var t := ContentDB.template(template_id)
	if t == null:
		return []
	match slot:
		&"deadline": return t.permitted_deadlines.duplicate()
		&"condition": return t.permitted_conditions.duplicate()
		&"symbol": return t.permitted_symbols.duplicate()
		&"confidence": return ContentDB.ids(&"confidence")
	return []

static func validate(p: ProphecyInstance) -> Array:
	var errs: Array = []
	var t := ContentDB.template(p.template_id)
	if t == null:
		return ["This prophecy shape is unknown."]
	if String(p.deadline_id).is_empty():
		errs.append("Choose a time window.")
	elif not t.permitted_deadlines.has(p.deadline_id):
		errs.append("That time window is not allowed for this prophecy.")
	if String(p.confidence_id).is_empty():
		errs.append("Choose how strongly to state it.")
	if not String(p.condition_id).is_empty() and not t.permitted_conditions.has(p.condition_id):
		errs.append("That precondition does not belong to this prophecy.")
	if not String(p.symbol_id).is_empty() and not t.permitted_symbols.has(p.symbol_id):
		errs.append("That symbol does not belong to this prophecy.")
	return errs

static func is_complete(p: ProphecyInstance) -> bool:
	return validate(p).is_empty()

static func compose_sentence(p: ProphecyInstance) -> String:
	var t := ContentDB.template(p.template_id)
	if t == null:
		return ""
	var subj := ContentDB.subject(t.subject_id)
	var out := ContentDB.outcome(t.outcome_id)
	var dl := ContentDB.deadline(p.deadline_id)
	var cond := ContentDB.condition(p.condition_id)
	var sym := ContentDB.symbol(p.symbol_id)
	var s := t.sentence_pattern
	s = s.replace("{subject}", subj.display if subj != null else "?")
	s = s.replace("{outcome}", out.display if out != null else "?")
	s = s.replace("{deadline}", dl.display if dl != null else "…")
	s = s.replace("{condition}", (", " + cond.display) if cond != null else "")
	s = s.replace("{symbol}", ("; " + sym.display) if sym != null else "")
	while s.contains("  "):
		s = s.replace("  ", " ")
	return s.strip_edges()

## Seven qualities as display rows: {name, value01, band}. Bands, not raw
## decimals, so the UI shows a reading rather than false precision (§15).
static func reading(p: ProphecyInstance, world: WorldState) -> Array:
	var q := ProphecySystem.score(p, world)
	return [
		_band_row("Specificity", q.specificity),
		_band_row("Difficulty", q.difficulty),
		_band_row("Public drama", q.drama),
		_band_row("Client belief", q.plausibility),
		_band_row("Exposure risk", q.exposure),
		_band_row("Room to interpret", q.flexibility),
		{
			"name": "Likely fee",
			"value01": clampf(float(q.reward) / 140.0, 0.0, 1.0),
			"band": "≈ %d coin  (%d–%d)" % [q.reward, int(round(q.reward * 0.88)), int(round(q.reward * 1.12))],
		},
	]

static func _band_row(name: String, v: float) -> Dictionary:
	var band := "Low"
	if v >= 0.66:
		band = "High"
	elif v >= 0.33:
		band = "Moderate"
	return {"name": name, "value01": clampf(v, 0.0, 1.0), "band": band}

## Commit the draft. Returns false if incomplete/invalid.
static func seal(campaign: Campaign, p: ProphecyInstance) -> bool:
	if not is_complete(p):
		return false
	p.id = StringName("prophecy_%d" % (campaign.prophecies.size() + 1))
	p.status = &"sealed"
	p.created_week = campaign.week
	var dl := ContentDB.deadline(p.deadline_id)
	var weeks_ahead := maxi(0, ceili(dl.phases_ahead / 6.0) - 1)
	p.due_week = campaign.week + weeks_ahead
	p.qualities = ProphecySystem.score(p, campaign.world_view()).to_dict()
	campaign.prophecies.append(p)
	for a: Appointment in campaign.appointments:
		if a.client_id == p.client_id and a.status == &"accepted" and String(a.prophecy_id).is_empty():
			a.prophecy_id = p.id
			break
	EventBus.prophecy_sealed.emit(p.id)
	return true
