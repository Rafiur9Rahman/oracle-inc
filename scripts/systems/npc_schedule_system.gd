class_name NPCScheduleSystem
extends RefCounted
## Spawns the clients who are physically present in the shop and keeps them in
## sync with the appointment schedule and the save. Pure logic apart from
## instancing the client scene into a room.

const CLIENT := preload("res://scenes/npcs/client.tscn")

## Called when the oracle shop loads: restore any clients mid-visit from the save.
static func populate(campaign: Campaign, room: Room) -> void:
	if room == null or room.location_id != &"oracle_shop":
		return
	var saved: Dictionary = campaign.flags.get("npcs", {})
	for cid_s in saved.keys():
		var d: Dictionary = saved[cid_s]
		_spawn(room, StringName(cid_s),
			ClientActor.state_from_name(str(d.get("fsm", "ENTERING"))),
			Vector2i(int(d.get("seat_x", -1)), int(d.get("seat_y", -1))))
	if bool(campaign.flags.get("shop_open", false)):
		_admit_scheduled(campaign, room)

## Called when the OPEN sign is flipped.
static func on_shop_opened(campaign: Campaign, room: Room) -> void:
	if room != null and room.location_id == &"oracle_shop":
		_admit_scheduled(campaign, room)

# --- internals ---------------------------------------------------------

static func _admit_scheduled(campaign: Campaign, room: Room) -> void:
	AppointmentSystem.open_week(campaign)  # make sure the offer objects exist
	var present: Dictionary = campaign.flags.get("npcs", {})
	for cid in AppointmentSystem.scheduled_clients(campaign.week):
		if present.has(String(cid)):
			continue
		if _already_handled(campaign, cid):
			continue
		_spawn(room, cid, ClientActor.St.ENTERING, Vector2i(-1, -1))

static func _already_handled(campaign: Campaign, client_id: StringName) -> bool:
	for a: Appointment in campaign.appointments:
		if a.client_id == client_id and a.status in [&"rejected", &"fulfilled"]:
			return true
	return false

static func _spawn(room: Room, client_id: StringName, start_state: int, seat: Vector2i) -> void:
	for existing in room.get_children():
		if existing is ClientActor and existing.client_id == client_id:
			return
	var actor := CLIENT.instantiate()
	room.add_child(actor)
	actor.setup(room, client_id, start_state, seat)
