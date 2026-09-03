class_name EvidenceThread
extends RefCounted
## Concrete investigative progress left by a manipulation (design doc §10).
## Separate from suspicion: suspicion is public pressure; this is a real trail
## that must be buried or discredited (or left to decay).

var id: StringName = &""
var type: StringName = &"rumour_pattern"   ## financial / document / rumour_pattern / witness
var description: String = ""
var weight: float = 0.3                     ## how damning, 0..1
var prophecy_id: StringName = &""
var source_operation: StringName = &""
var week_created: int = 1
var state: StringName = &"open"             ## open / buried / discredited

func to_dict() -> Dictionary:
	return {
		"id": String(id), "type": String(type), "description": description,
		"weight": weight, "prophecy_id": String(prophecy_id),
		"source_operation": String(source_operation), "week_created": week_created,
		"state": String(state),
	}

static func from_dict(d: Dictionary) -> EvidenceThread:
	var e := EvidenceThread.new()
	e.id = StringName(d.get("id", ""))
	e.type = StringName(d.get("type", "rumour_pattern"))
	e.description = str(d.get("description", ""))
	e.weight = float(d.get("weight", 0.3))
	e.prophecy_id = StringName(d.get("prophecy_id", ""))
	e.source_operation = StringName(d.get("source_operation", ""))
	e.week_created = int(d.get("week_created", 1))
	e.state = StringName(d.get("state", "open"))
	return e
