extends RefCounted
## M2: CompanyState ledger — atomic spends, no double-charge, floors, and the
## Campaign spend/grant chokepoint emitting resources_changed.

var failures: Array[String] = []

func run() -> Array[String]:
	failures.clear()
	ContentDB.ensure_loaded()
	_spend_is_atomic()
	_cannot_double_spend()
	_deltas_and_floors()
	_campaign_spend_emits_on_success_only()
	_roundtrip()
	return failures

func _check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)

func _spend_is_atomic() -> void:
	var s := CompanyState.new()
	s.coin = 20
	s.action_points = 2
	_check(not s.spend(25, 1), "spend succeeded without enough coin")
	_check(s.coin == 20 and s.action_points == 2, "a failed coin spend still mutated the ledger")
	_check(not s.spend(10, 3), "spend succeeded without enough action points")
	_check(s.coin == 20 and s.action_points == 2, "a failed AP spend still mutated the ledger")
	_check(s.spend(20, 2), "exact-cost spend was rejected")
	_check(s.coin == 0 and s.action_points == 0, "exact spend left a wrong balance")

func _cannot_double_spend() -> void:
	var s := CompanyState.new()
	s.coin = 30
	s.action_points = 1
	_check(s.spend(30, 1), "first spend failed")
	_check(not s.spend(30, 1), "second, unaffordable spend succeeded — resource paid twice")
	_check(s.coin == 0 and s.action_points == 0, "the failed second spend changed the ledger")

func _deltas_and_floors() -> void:
	var s := CompanyState.new()
	s.suspicion = 5
	s.credibility = 2
	s.apply_deltas({"suspicion": -20, "credibility": 4, "coin": -50})
	_check(s.suspicion == 0, "suspicion did not floor at 0")
	_check(s.credibility == 6, "credibility delta applied wrong")
	_check(s.coin == -50, "coin should be allowed to go negative (debt)")

func _campaign_spend_emits_on_success_only() -> void:
	var camp := Campaign.new_from_scenario(ContentDB.scenario, 1)
	var seen: Array = []
	var cb := func(snap: Dictionary) -> void: seen.append(snap)
	EventBus.resources_changed.connect(cb)

	var start_coin := camp.company.coin
	_check(not camp.spend(1_000_000, 0), "campaign.spend allowed an unaffordable spend")
	_check(seen.is_empty(), "resources_changed fired on a failed spend")

	_check(camp.spend(5, 0), "campaign.spend rejected an affordable spend")
	_check(seen.size() == 1, "resources_changed did not fire once after a successful spend")
	_check(int(seen[0]["coin"]) == start_coin - 5, "resources_changed payload has the wrong coin")

	EventBus.resources_changed.disconnect(cb)

func _roundtrip() -> void:
	var s := CompanyState.new()
	s.coin = 12
	s.insight = 3
	s.action_points = 2
	s.credibility = 44
	s.suspicion = 9
	var text := JSON.stringify(s.to_dict())
	var back := CompanyState.from_dict(JSON.parse_string(text))
	_check(back.snapshot() == s.snapshot(), "CompanyState did not survive a JSON round-trip")
