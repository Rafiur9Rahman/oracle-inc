class_name StaffMember
extends RefCounted
## An employee. The slice ships one role (Watcher). Authored character with a
## little procedural variation, not a disposable stat block (design doc §9).

var id: StringName = &""
var role: StringName = &"watcher"
var display_name: String = ""
var trait_tag: StringName = &"discreet"
var wage: int = 8                       ## coin per week
var loyalty: float = 0.6
var assignment: StringName = &"idle"    ## idle / counter_investigation / rival_watch
var week_hired: int = 1

func to_dict() -> Dictionary:
	return {
		"id": String(id), "role": String(role), "display_name": display_name,
		"trait_tag": String(trait_tag), "wage": wage, "loyalty": loyalty,
		"assignment": String(assignment), "week_hired": week_hired,
	}

static func from_dict(d: Dictionary) -> StaffMember:
	var s := StaffMember.new()
	s.id = StringName(d.get("id", ""))
	s.role = StringName(d.get("role", "watcher"))
	s.display_name = str(d.get("display_name", ""))
	s.trait_tag = StringName(d.get("trait_tag", "discreet"))
	s.wage = int(d.get("wage", 8))
	s.loyalty = float(d.get("loyalty", 0.6))
	s.assignment = StringName(d.get("assignment", "idle"))
	s.week_hired = int(d.get("week_hired", 1))
	return s
