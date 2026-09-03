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
