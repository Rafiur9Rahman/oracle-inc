class_name ResolutionSystem
extends RefCounted
## End-of-week resolution. TimeSystem calls resolve_week() at the RESOLUTION
## phase. Pure logic on a Campaign; draws from the &"resolution" RNG stream in a
## fixed prophecy order, so a reloaded save produces identical reports.

static func due_prophecies(c: Campaign) -> Array:
	return c.prophecies.filter(func(p: ProphecyInstance) -> bool:
		return p.status == &"sealed" and p.due_week <= c.week)

static func resolve_week(c: Campaign) -> void:
	var due := due_prophecies(c)
	due.sort_custom(func(a: ProphecyInstance, b: ProphecyInstance) -> bool:
		return c.prophecies.find(a) < c.prophecies.find(b))
	for p in due:
		_resolve_one(c, p)

static func _resolve_one(c: Campaign, p: ProphecyInstance) -> void:
	var evidence_level := OperationSystem.evidence_level_for(c, p.id)
	# Town rites change how the result is read, not whether it happens.
	var report := ProphecySystem.resolve(
		p, c.world_view(), c.rng.stream(&"resolution"), evidence_level,
		TownRiteSystem.interpretive_aid(c, p.id),
		TownRiteSystem.publicity(c, p.id))

	p.status = &"resolved"
	p.report = report.to_dict()

	c.grant({
		"credibility": report.credibility_delta,
		"suspicion": report.suspicion_delta,
		"coin": report.coin_delta,
		"insight": report.insight_delta,
	})

	# Exposure firms up the case that was already being built.
	if report.verdict == &"exposed":
		for e: EvidenceThread in c.evidence:
			if e.prophecy_id == p.id and e.state == &"open":
				e.weight = clampf(e.weight + 0.12, 0.0, 1.0)

	# The client is served — free the appointment slot.
	for a: Appointment in c.appointments:
		if a.prophecy_id == p.id:
			a.status = &"fulfilled"

	EventBus.prophecy_resolved.emit(p.id, p.report)
	EventBus.appointments_changed.emit()
