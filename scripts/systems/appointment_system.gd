class_name AppointmentSystem
extends RefCounted
## Which clients are offered this week and what the player decided. Pure logic on
## a Campaign; emits EventBus.appointments_changed after any decision.

## Read this week's scheduled client ids from the scenario.
static func scheduled_clients(week: int) -> Array:
	var s := ContentDB.scenario
	if s == null:
		return []
	for row in s.appearance_schedule:
		if int(row.get("week", -1)) == week:
			return (row.get("clients", []) as Array).map(func(x): return StringName(x))
	return []

static func capacity(c: Campaign) -> int:
	var tier := ContentDB.office_tier(c.office_tier)
	return tier.appointment_slots if tier != null else 1

static func active_count(c: Campaign) -> int:
	return c.appointments.filter(func(a: Appointment) -> bool: return a.status == &"accepted").size()

static func can_accept(c: Campaign) -> bool:
	return active_count(c) < capacity(c)

static func decisions_open(c: Campaign) -> bool:
	return not c.ended and c.phase <= TimeSystem.Phase.APPOINTMENTS

## Idempotent. Ensures every scheduled (and every postponed) client has a pending
## offer for the current week. Call on scene load and on phase_advanced.
static func open_week(c: Campaign) -> void:
	if c == null:
		return
	for a: Appointment in c.appointments:
		if a.status == &"postponed":
			a.status = &"offered"
			a.offered_week = c.week
	for cid in scheduled_clients(c.week):
		if not _in_play(c, cid):
			var a := Appointment.new()
			a.client_id = cid
			a.offered_week = c.week
			a.status = &"offered"
			c.appointments.append(a)

## Appointments to show on the panel this week: this week's offers/decisions plus
## any client still on the books from an earlier week.
static func visible_this_week(c: Campaign) -> Array:
	return c.appointments.filter(func(a: Appointment) -> bool:
		return a.offered_week == c.week or a.status == &"accepted")

static func accept(c: Campaign, client_id: StringName) -> bool:
	if not decisions_open(c) or not can_accept(c):
		return false
	var a := _pending_for(c, client_id)
	if a == null:
		return false
	a.status = &"accepted"
	a.offered_week = c.week
	EventBus.appointments_changed.emit()
	return true

static func reject(c: Campaign, client_id: StringName) -> bool:
	return _set_status(c, client_id, &"rejected")

static func postpone(c: Campaign, client_id: StringName) -> bool:
	return _set_status(c, client_id, &"postponed")

# --- internals ---------------------------------------------------------

static func _set_status(c: Campaign, client_id: StringName, status: StringName) -> bool:
	if not decisions_open(c):
		return false
	var a := _pending_for(c, client_id)
	if a == null:
		return false
	a.status = status
	EventBus.appointments_changed.emit()
	return true

static func _pending_for(c: Campaign, client_id: StringName) -> Appointment:
	for a: Appointment in c.appointments:
		if a.client_id == client_id and a.is_pending():
			return a
	return null

## Should this client NOT get a fresh offer this week? True if they are still on
## the books (pending or accepted) OR were already dealt with this same week.
## Rejected / fulfilled clients from an earlier week can be re-offered later.
static func _in_play(c: Campaign, client_id: StringName) -> bool:
	for a: Appointment in c.appointments:
		if a.client_id != client_id:
			continue
		if a.is_pending() or a.status == &"accepted":
			return true
		if a.offered_week == c.week:
			return true
	return false
