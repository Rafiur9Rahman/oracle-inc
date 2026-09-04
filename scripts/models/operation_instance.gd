class_name OperationInstance
extends RefCounted
## One operation the player launched against a prophecy. Runtime state.

var id: StringName = &""
var operation_id: StringName = &""
var prophecy_id: StringName = &""
var week_started: int = 1
var resolve_abs_phase: int = 0        ## (week-1)*6 + phase at which it resolves
var status: StringName = &"scheduled" ## scheduled / succeeded / failed / complicated
var note: String = ""
## Multiplier on the evidence weight this operation leaves behind. 1.0 is the
## ledger default; running the job in person at its field site lowers it
## (FieldSiteSystem.IN_PERSON_EVIDENCE_SCALE). Stored per instance because an
## operation with duration_phases > 0 resolves long after it was launched.
var evidence_scale: float = 1.0

func to_dict() -> Dictionary:
	return {
		"id": String(id), "operation_id": String(operation_id),
		"prophecy_id": String(prophecy_id), "week_started": week_started,
		"resolve_abs_phase": resolve_abs_phase, "status": String(status), "note": note,
		"evidence_scale": evidence_scale,
	}

static func from_dict(d: Dictionary) -> OperationInstance:
	var o := OperationInstance.new()
	o.id = StringName(d.get("id", ""))
	o.operation_id = StringName(d.get("operation_id", ""))
	o.prophecy_id = StringName(d.get("prophecy_id", ""))
	o.week_started = int(d.get("week_started", 1))
	o.resolve_abs_phase = int(d.get("resolve_abs_phase", 0))
	o.status = StringName(d.get("status", "scheduled"))
	o.note = str(d.get("note", ""))
	# Saves written before field sites existed have no key: 1.0 is the old behaviour.
	o.evidence_scale = float(d.get("evidence_scale", 1.0))
	return o
