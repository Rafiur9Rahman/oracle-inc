class_name OperationSystem
extends RefCounted
## Launching, scheduling and resolving operations, and the evidence they leave.
## Pure logic on a Campaign; draws from the campaign's &"operations" RNG stream.
## Driven by TimeSystem (resolve_due each phase, decay_evidence each Evening).

const DECAY_PER_WEEK := 0.04

static func ops_list() -> Array:
	return ContentDB.ids(&"operations")

static func abs_phase(c: Campaign) -> int:
	return (c.week - 1) * TimeSystem.PHASE_COUNT + c.phase

static func already_applied(c: Campaign, prophecy_id: StringName, op_id: StringName) -> bool:
	for oi: OperationInstance in c.operations:
		if oi.prophecy_id == prophecy_id and oi.operation_id == op_id:
			return true
	return false

static func can_run(c: Campaign, op_id: StringName, prophecy_id: StringName) -> Dictionary:
	var op := ContentDB.operation(op_id)
	if op == null:
		return {"ok": false, "reason": "unknown operation"}
	if c.ended:
		return {"ok": false, "reason": "the scenario has ended"}
	if already_applied(c, prophecy_id, op_id):
		return {"ok": false, "reason": "already done for this prophecy"}
	if not c.company.can_afford(op.coin_cost, op.action_cost):
		return {"ok": false, "reason": "need %d coin and %d action%s" % [op.coin_cost, op.action_cost, "" if op.action_cost == 1 else "s"]}
	return {"ok": true, "reason": ""}

## evidence_scale multiplies the evidence weight this operation leaves behind.
## It defaults to 1.0, which is the ledger's "dispatch it from the desk" cost.
## Running the job in person at its field site (M20) passes a lower scale: the
## same work, fewer people who can name you. Coin, actions, success chance and
## the RNG stream are identical either way.
static func run(c: Campaign, op_id: StringName, prophecy_id: StringName,
		evidence_scale: float = 1.0) -> OperationInstance:
	if not can_run(c, op_id, prophecy_id)["ok"]:
		return null
	var op := ContentDB.operation(op_id)
	if not c.spend(op.coin_cost, op.action_cost):
		return null

	var oi := OperationInstance.new()
	oi.id = StringName("op_%d" % (c.operations.size() + 1))
	oi.operation_id = op_id
	oi.prophecy_id = prophecy_id
	oi.week_started = c.week
	oi.evidence_scale = maxf(0.0, evidence_scale)
	oi.resolve_abs_phase = abs_phase(c) + op.duration_phases
	c.operations.append(oi)
	EventBus.operation_scheduled.emit(op_id)

	if op.duration_phases <= 0:
		_resolve_one(c, oi)
	return oi

static func resolve_due(c: Campaign) -> void:
	for oi: OperationInstance in c.operations:
		if oi.status == &"scheduled" and abs_phase(c) >= oi.resolve_abs_phase:
			_resolve_one(c, oi)

static func decay_evidence(c: Campaign) -> void:
	for e: EvidenceThread in c.evidence:
		if e.state == &"open":
			e.weight = maxf(0.0, e.weight - DECAY_PER_WEEK)
	c.evidence = c.evidence.filter(func(e: EvidenceThread) -> bool:
		return not (e.state == &"open" and e.weight < 0.05))
	EventBus.evidence_changed.emit()

## Total open evidence pointing at one prophecy — feeds resolution exposure (M6).
static func evidence_level_for(c: Campaign, prophecy_id: StringName) -> float:
	var total := 0.0
	for e: EvidenceThread in c.evidence:
		if e.state == &"open" and e.prophecy_id == prophecy_id:
			total += e.weight
	return clampf(total, 0.0, 1.5)

static func total_open_evidence(c: Campaign) -> float:
	var t := 0.0
	for e: EvidenceThread in c.evidence:
		if e.state == &"open":
			t += e.weight
	return t

# --- internals ---------------------------------------------------------

static func _resolve_one(c: Campaign, oi: OperationInstance) -> void:
	var op := ContentDB.operation(oi.operation_id)
	var rng := c.rng.stream(&"operations")
	var succeeded := rng.randf() < op.base_success_chance

	if succeeded:
		oi.status = &"succeeded"
		oi.note = "%s — done cleanly." % op.display
		_record_on_prophecy(c, oi)
		_add_evidence(c, oi, op, op.suspicion_risk)
	else:
		# A failure is a new situation, not a dead end (design doc §10).
		if rng.randf() < 0.5:
			oi.status = &"failed"
			var refund := int(op.coin_cost / 2.0)
			oi.note = "%s — refused. %d coin came back." % [op.display, refund]
			if refund > 0:
				c.grant({"coin": refund})
		else:
			oi.status = &"complicated"
			oi.note = "%s — botched, and word got around." % op.display
			c.grant({"suspicion": 3})
			_add_evidence(c, oi, op, op.suspicion_risk + 0.15)

	EventBus.operation_resolved.emit(oi.operation_id)
	EventBus.evidence_changed.emit()

static func _record_on_prophecy(c: Campaign, oi: OperationInstance) -> void:
	for p: ProphecyInstance in c.prophecies:
		if p.id == oi.prophecy_id and not p.operations.has(oi.operation_id):
			p.operations.append(oi.operation_id)
			return

static func _add_evidence(c: Campaign, oi: OperationInstance, op: OperationDef, weight: float) -> void:
	if op.evidence_type == &"none" or weight * oi.evidence_scale <= 0.02:
		return
	var e := EvidenceThread.new()
	e.id = StringName("ev_%d" % (c.evidence.size() + 1))
	e.type = op.evidence_type
	e.description = _describe(op.evidence_type)
	e.weight = clampf(weight * oi.evidence_scale, 0.0, 1.0)
	e.prophecy_id = oi.prophecy_id
	e.source_operation = oi.operation_id
	e.week_created = c.week
	c.evidence.append(e)

static func _describe(evidence_type: StringName) -> String:
	match evidence_type:
		&"financial": return "A payment recorded in the wrong ledger."
		&"document": return "A forged letter that could be traced to your hand."
		&"rumour_pattern": return "A rumour that runs back to your door."
		&"witness": return "Someone who saw more than they should have."
	return "A loose thread."
