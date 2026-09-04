class_name FieldSiteSystem
extends RefCounted
## Field sites (M20): the places in town where an operation can be run in
## person instead of dispatched from the ledger's City tab.
##
## The point is a real trade-off, not a second button for the same thing:
##   - Ledger  — any operation, any phase, from the desk. Full evidence.
##   - In person — walk to the district that owns the operation, during the
##     hours that place is actually open. Same coin, same action points, same
##     success chance, but a lighter evidence trail.
##
## WHY HOURS EXIST. Walking between rooms costs no phase and no action points.
## Without opening hours a site would be strictly better than the ledger every
## time, the City tab would become dead weight, and the "choice" would be fake.
## Hours make the two routes trade against each other: the clerk goes home, the
## traders pack up, and a rumour needs an evening crowd — but your own desk is
## always there, at full exposure.
##
## forge_letter deliberately has no site at all, for two reasons. The first is
## fiction: forging is private desk work, and it keeps one job exclusive to the
## ledger. The second is load-bearing and easy to break by accident —
##
##   DO NOT GIVE forge_letter A FIELD SITE without re-checking exposure.
##
## forge_letter carries the largest suspicion_risk (0.28). With it run from the
## desk at full weight, a player who does everything else in person peaks at
## ~0.63 evidence, just over EXPOSURE_THRESHOLD (0.60), so they can still be
## caught. Give it a site and that peak drops to ~0.49 — below the threshold —
## and an all-in-person player becomes literally impossible to expose, which
## removes the game's central threat. tools/balance_sweep.tscn prints this
## calculation from the live constants; run it after changing any of them.
##
## Pure logic on a Campaign. The work itself is still OperationSystem's job;
## this system only decides *where* and *when* an operation can be done by hand
## and how much quieter that is. Nothing here is stored in the save: a site is
## authored world data, and the discount is already baked into the
## OperationInstance's evidence_scale at launch time.

## How much of the usual evidence an in-person job leaves behind.
## 1.0 would make sites pointless; 0.0 would make the ledger pointless.
## TUNING: this is the single number that decides how much walking is worth.
const IN_PERSON_EVIDENCE_SCALE := 0.5

## Authored site catalogue. Add a row here and drop a FieldSite node into the
## matching room scene — no other code changes are needed.
##
## location    the room the site lives in. The tests assert against it, so a
##             site can never quietly drift to the wrong district.
## open_phases which of TimeSystem's six phases this place is staffed/useful.
##             Chosen so no single phase has every site open.
const SITES := {
	&"permit_office": {
		"location": &"civic_temple_quarter",
		"operation": &"bribe_official",
		"open_phases": [0, 1, 2, 3],
		"hours": "Civic Hall keeps clerk's hours and shuts for the evening.",
		"title": "The permit office",
		"prompt": "Approach the permit clerk",
		"blurb": "The clerk does not look up. A queue of petitioners shuffles behind you, and the stamp on his desk decides which of them go home happy.",
		"shut_blurb": "The records window is shuttered. A lamp still burns somewhere behind it, but nobody answers.",
		"action": "Have a word",
	},
	&"market_stalls": {
		"location": &"lantern_market",
		"operation": &"gather_information",
		"open_phases": [0, 1],
		"hours": "The traders work the morning and are packed up by afternoon.",
		"title": "The Lantern Market stalls",
		"prompt": "Ask around the stalls",
		"blurb": "Crates come off the carts, awnings go up, and everyone talks while their hands are busy. Nobody here thinks twice about a question asked early.",
		"shut_blurb": "The awnings are down and the crates are gone. Whatever was being said here was said hours ago.",
		"action": "Ask around",
	},
	&"square_notice_board": {
		"location": &"central_square",
		"operation": &"spread_rumour",
		"open_phases": [3, 4, 5],
		"hours": "A notice needs the evening crowd; the square is empty before then.",
		"title": "The square notice board",
		"prompt": "Post an unsigned notice",
		"blurb": "Permit appeals, evening observances, a gate closed for repairs. Nobody checks who pinned what, and by dusk half the district reads this board on its way home.",
		"shut_blurb": "The square is bare. A notice posted now would be read by the rain and nobody else.",
		"action": "Pin it up",
	},
}

static func site(site_id: StringName) -> Dictionary:
	return SITES.get(site_id, {})

static func exists(site_id: StringName) -> bool:
	return SITES.has(site_id)

static func operation_for(site_id: StringName) -> StringName:
	return StringName(site(site_id).get("operation", &""))

## Is this place open during the given phase? Unknown sites are never open.
static func is_open_at(site_id: StringName, phase: int) -> bool:
	var s := site(site_id)
	if s.is_empty():
		return false
	return (s.get("open_phases", []) as Array).has(phase)

static func is_open(c: Campaign, site_id: StringName) -> bool:
	return c != null and is_open_at(site_id, c.phase)

## The phase names this site is open, for the panel and the prompt.
static func open_phase_names(site_id: StringName) -> PackedStringArray:
	var names := PackedStringArray()
	for phase: int in site(site_id).get("open_phases", []):
		names.append(TimeSystem.phase_name(phase))
	return names

## The prophecies this site can be pointed at: sealed and still unresolved,
## the same set the ledger's City tab works on.
static func eligible_prophecies(c: Campaign) -> Array:
	return c.prophecies.filter(func(p: ProphecyInstance) -> bool: return p.status == &"sealed")

## Whether the player can run this site's operation against this prophecy now.
## Hours are checked here; everything else defers to OperationSystem so the site
## can never disagree with the ledger about affordability, duplicates or a
## finished scenario.
static func can_run(c: Campaign, site_id: StringName, prophecy_id: StringName) -> Dictionary:
	if not exists(site_id):
		return {"ok": false, "reason": "unknown site"}
	if not is_open(c, site_id):
		return {"ok": false, "reason": "closed until %s" % _next_open_name(site_id)}
	return OperationSystem.can_run(c, operation_for(site_id), prophecy_id)

## Run this site's operation in person. Returns the instance, or null if refused.
static func run(c: Campaign, site_id: StringName, prophecy_id: StringName) -> OperationInstance:
	if not can_run(c, site_id, prophecy_id)["ok"]:
		return null
	return OperationSystem.run(c, operation_for(site_id), prophecy_id, IN_PERSON_EVIDENCE_SCALE)

# --- internals ---------------------------------------------------------

static func _next_open_name(site_id: StringName) -> String:
	var names := open_phase_names(site_id)
	return names[0] if not names.is_empty() else "never"
