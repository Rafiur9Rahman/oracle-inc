class_name InformantSystem
extends RefCounted
## The street informant's one service: sell a DOSSIER on a sealed prophecy — a
## reading of its Difficulty band, Exposure band and odds, which the ledger
## otherwise never shows after the prophecy is sealed.
##
## WHAT A DOSSIER IS. It is a reading *taken at the moment you paid for it*, not
## a live feed. Before M20 the ledger recomputed the estimate on every draw, so
## one purchase bought permanently self-updating odds: you could buy the word
## once, run three operations, and watch the numbers improve for free. Now the
## reading is frozen into the campaign at buy time and displayed with the week
## it was taken, which is both the honest fiction (this is what the streets were
## saying *then*) and the fix for that exploit.
##
## Because a frozen reading goes stale, the informant will sell a fresh one on a
## prophecy whose situation has actually moved — see `is_stale`. That keeps him
## a recurring service and gives coin somewhere to go, without ever handing out
## an update the player did not pay for.
##
## Pure logic on a Campaign. Dossiers live in flags["dossiers"] as
##   { prophecy_id_string: {week, phase, odds, difficulty, exposure, ops} }
## so they round-trip through the save as plain JSON.

const INTEL_COST := 12  ## coin per dossier

## Sealed prophecies still awaiting resolution — the only ones worth intel.
static func eligible_prophecies(c: Campaign) -> Array:
	return c.prophecies.filter(func(p: ProphecyInstance) -> bool: return p.status == &"sealed")

static func _dossiers(c: Campaign) -> Dictionary:
	var raw: Variant = c.flags.get("dossiers", {})
	# Saves written before readings were snapshotted stored a plain list of ids.
	# Keep those dossiers valid — the player paid for them — but mark them so the
	# ledger shows a live reading rather than inventing numbers for a purchase
	# whose moment was never recorded.
	if raw is Array:
		var migrated := {}
		for pid in raw:
			migrated[str(pid)] = {"legacy": true}
		c.flags["dossiers"] = migrated
		return migrated
	return raw as Dictionary

static func has_dossier(c: Campaign, prophecy_id: StringName) -> bool:
	return _dossiers(c).has(String(prophecy_id))

## The reading recorded when this dossier was bought, or {} if there is none.
## A legacy dossier returns its {"legacy": true} marker, which callers should
## treat as "no snapshot, fall back to the live estimate".
static func dossier(c: Campaign, prophecy_id: StringName) -> Dictionary:
	return _dossiers(c).get(String(prophecy_id), {})

static func is_legacy(c: Campaign, prophecy_id: StringName) -> bool:
	return bool(dossier(c, prophecy_id).get("legacy", false))

## Has the situation moved since this reading was taken? Operations are the only
## thing the player does that changes a sealed prophecy's odds, so the count of
## them is an exact, deterministic staleness test — no clocks, no guessing.
static func is_stale(c: Campaign, prophecy_id: StringName) -> bool:
	var d := dossier(c, prophecy_id)
	if d.is_empty():
		return false
	if d.get("legacy", false):
		return true   # never had a snapshot; a fresh reading is always an upgrade
	return int(d.get("ops", 0)) != _ops_count(c, prophecy_id)

static func can_buy(c: Campaign, prophecy_id: StringName) -> Dictionary:
	if c.ended:
		return {"ok": false, "reason": "the scenario has ended"}
	if has_dossier(c, prophecy_id) and not is_stale(c, prophecy_id):
		return {"ok": false, "reason": "nothing has changed since he last told you"}
	if not c.company.can_afford(INTEL_COST, 0):
		return {"ok": false, "reason": "need %d coin" % INTEL_COST}
	return {"ok": true, "reason": ""}

## Deduct the fee and record the reading as it stands right now. Returns false
## if the trade is not allowed.
static func buy_intel(c: Campaign, prophecy_id: StringName) -> bool:
	if not can_buy(c, prophecy_id)["ok"]:
		return false
	if not c.spend(INTEL_COST, 0):
		return false
	var bought := _dossiers(c)
	bought[String(prophecy_id)] = _take_reading(c, prophecy_id)
	c.flags["dossiers"] = bought
	EventBus.informant_intel_bought.emit(prophecy_id)
	return true

# --- internals ---------------------------------------------------------

static func _ops_count(c: Campaign, prophecy_id: StringName) -> int:
	var n := 0
	for oi: OperationInstance in c.operations:
		if oi.prophecy_id == prophecy_id:
			n += 1
	return n

## Freeze the bands and odds exactly as the ledger would draw them now.
static func _take_reading(c: Campaign, prophecy_id: StringName) -> Dictionary:
	var target: ProphecyInstance = null
	for p: ProphecyInstance in c.prophecies:
		if p.id == prophecy_id:
			target = p
			break
	if target == null:
		return {"legacy": true}

	var world := c.world_view()
	var bands := {}
	for r in ProphecyBuilder.reading(target, world):
		bands[r["name"]] = r["band"]
	return {
		"week": c.week,
		"phase": c.phase,
		"odds": ProphecySystem.estimate(target, world),
		"difficulty": str(bands.get("Difficulty", "?")),
		"exposure": str(bands.get("Exposure risk", "?")),
		"ops": _ops_count(c, prophecy_id),
	}
