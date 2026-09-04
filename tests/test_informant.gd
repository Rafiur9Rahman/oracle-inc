extends RefCounted
## M15b: the informant's dossier trade — eligibility, cost, once-per-prophecy,
## and save persistence. Pure logic on a Campaign (no scene tree).

var failures: Array[String] = []

func run() -> Array[String]:
	failures.clear()
	ContentDB.ensure_loaded()
	_buy_reveals_and_charges()
	_cannot_buy_twice()
	_cannot_afford()
	_only_sealed_prophecies_are_eligible()
	_dossier_survives_save_reload()
	_reading_is_frozen_at_purchase()
	_a_moved_situation_makes_the_word_stale()
	_legacy_list_dossiers_still_load()
	_snapshot_survives_save_reload()
	GameState.reset()
	return failures

func _check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)

func _seal_one(c: Campaign, cid: StringName = &"mara_venn") -> ProphecyInstance:
	var tmpl: StringName = ProphecyBuilder.templates_for(cid)[0]
	var draft := ProphecyBuilder.new_draft(tmpl, cid, c.week)
	draft.deadline_id = ContentDB.template(tmpl).permitted_deadlines[0]
	draft.confidence_id = &"omen"
	ProphecyBuilder.seal(c, draft)
	return c.prophecies[-1]

func _buy_reveals_and_charges() -> void:
	GameState.new_game(700)
	var c := GameState.campaign
	c.company.coin = 50
	var p := _seal_one(c)
	var fired: Array[StringName] = [&""]
	var cb := func(pid: StringName) -> void: fired[0] = pid
	EventBus.informant_intel_bought.connect(cb)
	var ok := InformantSystem.buy_intel(c, p.id)
	EventBus.informant_intel_bought.disconnect(cb)
	_check(ok, "buy_intel should succeed with coin in hand and a sealed prophecy")
	_check(c.company.coin == 50 - InformantSystem.INTEL_COST,
		"buying a dossier should deduct exactly INTEL_COST")
	_check(InformantSystem.has_dossier(c, p.id), "the dossier should be recorded on the campaign")
	_check(fired[0] == p.id, "informant_intel_bought should carry the prophecy id")

func _cannot_buy_twice() -> void:
	GameState.new_game(701)
	var c := GameState.campaign
	c.company.coin = 50
	var p := _seal_one(c)
	InformantSystem.buy_intel(c, p.id)
	var before := c.company.coin
	_check(not InformantSystem.can_buy(c, p.id)["ok"], "a second dossier on the same prophecy is refused")
	_check(not InformantSystem.buy_intel(c, p.id), "buy_intel should fail the second time")
	_check(c.company.coin == before, "a refused re-buy must not charge")

func _cannot_afford() -> void:
	GameState.new_game(702)
	var c := GameState.campaign
	c.company.coin = InformantSystem.INTEL_COST - 1
	var p := _seal_one(c)
	_check(not InformantSystem.can_buy(c, p.id)["ok"], "can't buy a dossier you can't afford")
	_check(not InformantSystem.buy_intel(c, p.id), "buy_intel should fail when broke")
	_check(not InformantSystem.has_dossier(c, p.id), "a failed buy leaves no dossier")

func _only_sealed_prophecies_are_eligible() -> void:
	GameState.new_game(703)
	var c := GameState.campaign
	var p := _seal_one(c)
	_check(InformantSystem.eligible_prophecies(c).size() == 1, "a sealed prophecy is eligible")
	p.status = &"resolved"
	_check(InformantSystem.eligible_prophecies(c).is_empty(), "a resolved prophecy is not eligible")

func _dossier_survives_save_reload() -> void:
	GameState.new_game(704)
	var c := GameState.campaign
	c.company.coin = 50
	var p := _seal_one(c)
	InformantSystem.buy_intel(c, p.id)
	var json := JSON.stringify(Serializer.to_primitive(c.to_dict()))
	var c2 := Campaign.from_dict(Serializer.from_primitive(JSON.parse_string(json)))
	_check(InformantSystem.has_dossier(c2, p.id), "the dossier should survive a save round-trip")

func _reading_is_frozen_at_purchase() -> void:
	# The exploit this closes: before M20 the ledger recomputed the estimate on
	# every draw, so one purchase bought permanently self-updating odds.
	GameState.new_game(710)
	var c := GameState.campaign
	c.company.coin = 200
	c.company.action_points = 8
	c.phase = 0
	var p := _seal_one(c)
	InformantSystem.buy_intel(c, p.id)

	var d := InformantSystem.dossier(c, p.id)
	_check(not d.is_empty(), "buying a dossier should record a reading")
	_check(not d.get("legacy", false), "a fresh purchase is not a legacy dossier")
	for key in ["week", "phase", "odds", "difficulty", "exposure", "ops"]:
		_check(d.has(key), "a recorded reading should carry %s" % key)
	_check(int(d["week"]) == c.week, "the reading records the week it was taken")
	var frozen_odds := float(d["odds"])
	var live_before := ProphecySystem.estimate(p, c.world_view())
	_check(is_equal_approx(frozen_odds, live_before),
		"the reading should match the live estimate at the moment of purchase")

	# Move the world: run an operation and let it resolve.
	var oi := OperationSystem.run(c, &"bribe_official", p.id)
	_check(oi != null, "test setup: the operation should launch")
	var guard := 0
	while oi != null and oi.status == &"scheduled" and guard < 64:
		guard += 1
		c.phase += 1
		if c.phase >= TimeSystem.PHASE_COUNT:
			c.phase = 0
			c.week += 1
		OperationSystem.resolve_due(c)

	var after := InformantSystem.dossier(c, p.id)
	_check(is_equal_approx(float(after["odds"]), frozen_odds),
		"the recorded odds must not drift after an operation — that was the exploit")
	_check(int(after["week"]) == int(d["week"]),
		"the recorded week must not drift either")

func _a_moved_situation_makes_the_word_stale() -> void:
	GameState.new_game(711)
	var c := GameState.campaign
	c.company.coin = 200
	c.company.action_points = 8
	c.phase = 0
	var p := _seal_one(c)
	InformantSystem.buy_intel(c, p.id)
	_check(not InformantSystem.is_stale(c, p.id),
		"a reading taken just now is not stale")
	_check(not InformantSystem.can_buy(c, p.id)["ok"],
		"he will not sell the same unchanged word twice")

	OperationSystem.run(c, &"bribe_official", p.id)
	_check(InformantSystem.is_stale(c, p.id),
		"running an operation should make the recorded reading stale")
	_check(InformantSystem.can_buy(c, p.id)["ok"],
		"once the situation moves he has something new to sell")

	var coin_before := c.company.coin
	var old_ops := int(InformantSystem.dossier(c, p.id)["ops"])
	_check(InformantSystem.buy_intel(c, p.id), "a refresh should succeed")
	_check(c.company.coin == coin_before - InformantSystem.INTEL_COST,
		"a refreshed reading costs the same fee again")
	var fresh := InformantSystem.dossier(c, p.id)
	_check(int(fresh["ops"]) > old_ops,
		"the refreshed reading records the new operation count")
	_check(not InformantSystem.is_stale(c, p.id),
		"a just-refreshed reading is current again")
	_check(InformantSystem.has_dossier(c, p.id),
		"refreshing replaces the reading rather than removing the dossier")

func _legacy_list_dossiers_still_load() -> void:
	# Saves written before M20 stored flags["dossiers"] as a plain list of ids.
	# The player paid for those, so they stay valid; they simply carry no
	# snapshot and are treated as stale so a real reading can be bought.
	GameState.new_game(712)
	var c := GameState.campaign
	c.company.coin = 200
	var p := _seal_one(c)
	c.flags["dossiers"] = [String(p.id)]

	_check(InformantSystem.has_dossier(c, p.id), "a legacy dossier is still held")
	_check(InformantSystem.is_legacy(c, p.id), "a legacy dossier is marked as such")
	_check(InformantSystem.is_stale(c, p.id),
		"a legacy dossier has no reading, so a fresh one is always an upgrade")
	_check(InformantSystem.can_buy(c, p.id)["ok"],
		"the player can buy a real reading to replace a legacy dossier")
	_check(c.flags["dossiers"] is Dictionary,
		"reading a legacy save should migrate the flag in place")

	InformantSystem.buy_intel(c, p.id)
	_check(not InformantSystem.is_legacy(c, p.id),
		"buying replaces the legacy marker with a real reading")

func _snapshot_survives_save_reload() -> void:
	GameState.new_game(713)
	var c := GameState.campaign
	c.company.coin = 200
	var p := _seal_one(c)
	InformantSystem.buy_intel(c, p.id)
	var before := InformantSystem.dossier(c, p.id)

	var json := JSON.stringify(Serializer.to_primitive(c.to_dict()))
	var c2 := Campaign.from_dict(Serializer.from_primitive(JSON.parse_string(json)))
	var after := InformantSystem.dossier(c2, p.id)
	_check(not after.is_empty(), "the recorded reading survives a save round-trip")
	_check(is_equal_approx(float(after.get("odds", -1.0)), float(before["odds"])),
		"the recorded odds survive a save round-trip")
	_check(str(after.get("difficulty", "")) == str(before["difficulty"]),
		"the recorded bands survive a save round-trip")
