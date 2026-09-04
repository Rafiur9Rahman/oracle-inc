class_name FieldSiteSystem
extends RefCounted
## Field sites (M20): the places in town where an operation can be run in
## person instead of dispatched from the ledger's City tab.
##
## The point is a real trade-off, not a second button for the same thing:
##   - Ledger  — run any operation from the desk. Convenient. Full evidence.
##   - In person — walk to the district that owns the operation. Same coin,
##     same action points, same success chance, but a lighter evidence trail.
##
## Pure logic on a Campaign. The work itself is still OperationSystem's job;
## this system only decides *where* an operation can be done by hand and how
## much quieter that is. Nothing here is stored in the save: a site is authored
## world data, and the discount is already baked into the OperationInstance's
## evidence_scale at launch time.

## How much of the usual evidence an in-person job leaves behind.
## 1.0 would make sites pointless; 0.0 would make the ledger pointless.
## TUNING: this is the single number that decides how much walking is worth.
const IN_PERSON_EVIDENCE_SCALE := 0.5

## Authored site catalogue. Add a row here and drop a FieldSite node into the
## matching room scene — no other code changes are needed.
## location is the room the site lives in; it is what the tests assert against
## so a site can never quietly drift to the wrong district.
const SITES := {
	&"permit_office": {
		"location": &"civic_temple_quarter",
		"operation": &"bribe_official",
		"title": "The permit office",
		"prompt": "Approach the permit clerk",
		"blurb": "The clerk does not look up. A queue of petitioners shuffles behind you, and the stamp on his desk decides which of them go home happy.",
		"action": "Have a word",
	},
}

static func site(site_id: StringName) -> Dictionary:
	return SITES.get(site_id, {})

static func exists(site_id: StringName) -> bool:
	return SITES.has(site_id)

static func operation_for(site_id: StringName) -> StringName:
	return StringName(site(site_id).get("operation", &""))

## The prophecies this site can be pointed at: sealed and still unresolved,
## the same set the ledger's City tab works on.
static func eligible_prophecies(c: Campaign) -> Array:
	return c.prophecies.filter(func(p: ProphecyInstance) -> bool: return p.status == &"sealed")

## Whether the player can run this site's operation against this prophecy now.
## Defers to OperationSystem so the site can never disagree with the ledger
## about affordability, duplicates or a finished scenario.
static func can_run(c: Campaign, site_id: StringName, prophecy_id: StringName) -> Dictionary:
	if not exists(site_id):
		return {"ok": false, "reason": "unknown site"}
	return OperationSystem.can_run(c, operation_for(site_id), prophecy_id)

## Run this site's operation in person. Returns the instance, or null if refused.
static func run(c: Campaign, site_id: StringName, prophecy_id: StringName) -> OperationInstance:
	if not can_run(c, site_id, prophecy_id)["ok"]:
		return null
	return OperationSystem.run(c, operation_for(site_id), prophecy_id, IN_PERSON_EVIDENCE_SCALE)
