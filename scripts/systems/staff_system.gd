class_name StaffSystem
extends RefCounted
## Hiring, wages and assignments. The slice ships the Watcher role. Pure logic on
## a Campaign; draws names/traits from the &"staff" RNG stream.

const SIGNING_COST := 25
const NAMES := ["Perrin Slate", "Odd Farrow", "Junia Marsh", "Kell Ninestone", "Wick Aldermann"]
const TRAITS: Array[StringName] = [&"discreet", &"connected", &"greedy", &"devout", &"reckless"]
const ASSIGNMENTS: Array[StringName] = [&"idle", &"counter_investigation", &"rival_watch"]

static func capacity(c: Campaign) -> int:
	var t := ContentDB.office_tier(c.office_tier)
	return t.staff_slots if t != null else 0

static func can_hire(c: Campaign) -> Dictionary:
	if c.ended:
		return {"ok": false, "reason": "the scenario has ended"}
	if c.staff.size() >= capacity(c):
		return {"ok": false, "reason": "no free desk — upgrade the office first"}
	if c.company.coin < SIGNING_COST:
		return {"ok": false, "reason": "need %d coin to sign a contract" % SIGNING_COST}
	return {"ok": true, "reason": ""}

static func hire_watcher(c: Campaign) -> StaffMember:
	if not can_hire(c)["ok"]:
		return null
	if not c.spend(SIGNING_COST, 0):
		return null
	var rng := c.rng.stream(&"staff")
	var s := StaffMember.new()
	s.id = StringName("staff_%d" % (c.staff.size() + 1))
	s.role = &"watcher"
	s.display_name = NAMES[rng.randi() % NAMES.size()]
	s.trait_tag = TRAITS[rng.randi() % TRAITS.size()]
	s.wage = 6 + rng.randi() % 5
	s.loyalty = 0.55 + rng.randf() * 0.25
	s.assignment = &"counter_investigation"
	s.week_hired = c.week
	c.staff.append(s)
	EventBus.staff_changed.emit()
	return s

static func assign(c: Campaign, staff_id: StringName, assignment: StringName) -> void:
	if not ASSIGNMENTS.has(assignment):
		return
	for s: StaffMember in c.staff:
		if s.id == staff_id:
			s.assignment = assignment
			EventBus.staff_changed.emit()
			return

static func weekly_wages(c: Campaign) -> int:
	var total := 0
	for s: StaffMember in c.staff:
		total += s.wage
	return total

## TimeSystem calls this at the Evening phase: pay wages, apply assignments.
static func run_evening(c: Campaign) -> void:
	var wages := weekly_wages(c)
	if wages > 0:
		c.grant({"coin": -wages})
	for s: StaffMember in c.staff:
		match s.assignment:
			&"counter_investigation":
				for e: EvidenceThread in c.evidence:
					if e.state == &"open":
						e.weight = maxf(0.0, e.weight - 0.06)
			&"rival_watch":
				c.grant({"insight": 1})
	c.evidence = c.evidence.filter(func(e: EvidenceThread) -> bool:
		return not (e.state == &"open" and e.weight < 0.05))
