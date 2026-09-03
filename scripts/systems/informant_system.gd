class_name InformantSystem
extends RefCounted
## The street informant's one service: sell a DOSSIER on a sealed prophecy — a
## persistent readout of its Difficulty band, Exposure band and current odds,
## which the ledger otherwise never shows after the prophecy is sealed.
##
## Pure logic on a Campaign. Bought dossiers live in flags["dossiers"] as a list
## of prophecy id strings, so they round-trip through the save untouched.

const INTEL_COST := 12  ## coin per dossier

## Sealed prophecies still awaiting resolution — the only ones worth intel.
static func eligible_prophecies(c: Campaign) -> Array:
	return c.prophecies.filter(func(p: ProphecyInstance) -> bool: return p.status == &"sealed")

static func _dossiers(c: Campaign) -> Array:
	return c.flags.get("dossiers", [])

static func has_dossier(c: Campaign, prophecy_id: StringName) -> bool:
	return _dossiers(c).has(String(prophecy_id))

static func can_buy(c: Campaign, prophecy_id: StringName) -> Dictionary:
	if c.ended:
		return {"ok": false, "reason": "the scenario has ended"}
	if has_dossier(c, prophecy_id):
		return {"ok": false, "reason": "you already have the word on this one"}
	if not c.company.can_afford(INTEL_COST, 0):
		return {"ok": false, "reason": "need %d coin" % INTEL_COST}
	return {"ok": true, "reason": ""}

## Deduct the fee and record the dossier. Returns false if the trade is not allowed.
static func buy_intel(c: Campaign, prophecy_id: StringName) -> bool:
	if not can_buy(c, prophecy_id)["ok"]:
		return false
	if not c.spend(INTEL_COST, 0):
		return false
	var bought: Array = _dossiers(c)
	bought.append(String(prophecy_id))
	c.flags["dossiers"] = bought
	EventBus.informant_intel_bought.emit(prophecy_id)
	return true
