class_name OfficeSystem
extends RefCounted
## Office tier progression. The slice ships one upgrade: market stall ->
## back-room parlour (+1 appointment slot, +1 staff desk).

const ORDER: Array[StringName] = [&"market_stall", &"back_room_parlour"]

static func next_tier(c: Campaign) -> StringName:
	var i := ORDER.find(c.office_tier)
	if i >= 0 and i + 1 < ORDER.size():
		return ORDER[i + 1]
	return &""

static func can_upgrade(c: Campaign) -> Dictionary:
	if c.ended:
		return {"ok": false, "reason": "the scenario has ended"}
	var nxt := next_tier(c)
	if String(nxt).is_empty():
		return {"ok": false, "reason": "no further upgrades"}
	var t := ContentDB.office_tier(nxt)
	if c.company.coin < t.upgrade_cost:
		return {"ok": false, "reason": "need %d coin" % t.upgrade_cost}
	return {"ok": true, "reason": ""}

static func upgrade(c: Campaign) -> bool:
	if not can_upgrade(c)["ok"]:
		return false
	var nxt := next_tier(c)
	var t := ContentDB.office_tier(nxt)
	if not c.spend(t.upgrade_cost, 0):
		return false
	c.office_tier = nxt
	EventBus.office_upgraded.emit(nxt)
	return true
