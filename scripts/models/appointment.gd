class_name Appointment
extends RefCounted
## One client's appearance and the player's decision about it. Runtime state.

var client_id: StringName = &""
var offered_week: int = 1
## offered / accepted / postponed / rejected / fulfilled
var status: StringName = &"offered"
var prophecy_id: StringName = &""    ## set when a prophecy is built for this client (M4)

func is_pending() -> bool:
	return status == &"offered" or status == &"postponed"

func to_dict() -> Dictionary:
	return {
		"client_id": String(client_id),
		"offered_week": offered_week,
		"status": String(status),
		"prophecy_id": String(prophecy_id),
	}

static func from_dict(d: Dictionary) -> Appointment:
	var a := Appointment.new()
	a.client_id = StringName(d.get("client_id", ""))
	a.offered_week = int(d.get("offered_week", 1))
	a.status = StringName(d.get("status", "offered"))
	a.prophecy_id = StringName(d.get("prophecy_id", ""))
	return a
