extends RefCounted
## M13: the client FSM side-effects and persistence, driven state-by-state
## (physics/pathing timing is covered by tools/world_smoke.tscn).

var failures: Array[String] = []

func run() -> Array[String]:
	failures.clear()
	ContentDB.ensure_loaded()
	await _mara_full_sequence()
	await _save_reload_mid_visit()
	await _rejected_client_is_not_re_admitted()
	return failures

func _check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)

func _root() -> Node:
	return Engine.get_main_loop().root

func _shop() -> Room:
	var s := load("res://scenes/locations/oracle_shop.tscn").instantiate() as Room
	_root().add_child(s)
	await Engine.get_main_loop().process_frame
	return s

func _client_in(room: Room, cid: StringName) -> ClientActor:
	for ch in room.get_children():
		if ch is ClientActor and ch.client_id == cid:
			return ch
	return null

func _mara_full_sequence() -> void:
	GameState.new_game(101)
	var c := GameState.campaign
	c.flags["shop_open"] = true
	var shop := await _shop()

	NPCScheduleSystem.on_shop_opened(c, shop)
	var mara := _client_in(shop, &"mara_venn")
	_check(mara != null, "Mara did not spawn when the shop opened")
	if mara == null:
		shop.queue_free()
		return

	# walk her to the seat by hand, then greet
	mara._enter(ClientActor.St.WAITING)
	_check(String(c.flags.get("npcs", {}).get("mara_venn", {}).get("fsm", "")) == "WAITING",
		"waiting state not persisted to campaign flags")

	mara.interact()
	_check(AppointmentSystem.active_count(c) == 1, "greeting Mara did not accept her appointment")
	EventBus.dialogue_dismissed.emit()          # dismiss the greeting
	_check(mara.state == ClientActor.St.TO_DESK, "Mara did not head to the desk after the greeting")

	var got_builder := [false]
	var probe := func(_id: StringName) -> void: got_builder[0] = true
	EventBus.build_prophecy_requested.connect(probe)
	mara._enter(ClientActor.St.CONSULTING)
	EventBus.build_prophecy_requested.disconnect(probe)
	_check(got_builder[0], "reaching the desk did not open the prophecy builder")

	# seal a prophecy for her
	var tmpl: StringName = ProphecyBuilder.templates_for(&"mara_venn")[0]
	var draft := ProphecyBuilder.new_draft(tmpl, &"mara_venn", c.week)
	draft.deadline_id = ContentDB.template(tmpl).permitted_deadlines[0]
	draft.confidence_id = &"omen"
	ProphecyBuilder.seal(c, draft)
	await Engine.get_main_loop().process_frame
	_check(mara.state == ClientActor.St.REACTING, "Mara did not react to her sealed prophecy")

	mara._enter(ClientActor.St.LEAVING)
	mara._enter(ClientActor.St.DONE)
	await Engine.get_main_loop().process_frame
	_check(not is_instance_valid(mara) or mara.is_queued_for_deletion(), "Mara did not leave (free) after DONE")
	_check(not (c.flags.get("npcs", {}) as Dictionary).has("mara_venn"), "a departed client should be cleared from flags")
	var linked := c.appointments.filter(func(a: Appointment) -> bool:
		return a.client_id == &"mara_venn" and not String(a.prophecy_id).is_empty())
	_check(linked.size() == 1, "Mara's appointment was not linked to the sealed prophecy")

	shop.queue_free()
	await Engine.get_main_loop().process_frame

func _save_reload_mid_visit() -> void:
	GameState.new_game(202)
	var c := GameState.campaign
	c.flags["shop_open"] = true
	var shop := await _shop()
	NPCScheduleSystem.on_shop_opened(c, shop)
	var mara := _client_in(shop, &"mara_venn")
	mara._enter(ClientActor.St.WAITING)
	shop.queue_free()
	await Engine.get_main_loop().process_frame

	var json := JSON.stringify(Serializer.to_primitive(c.to_dict()))
	var c2 := Campaign.from_dict(Serializer.from_primitive(JSON.parse_string(json)))
	GameState.campaign = c2
	_check(String((c2.flags.get("npcs", {}) as Dictionary).get("mara_venn", {}).get("fsm", "")) == "WAITING",
		"Mara's FSM state was lost across a save round-trip")

	var shop2 := await _shop()
	NPCScheduleSystem.populate(c2, shop2)
	var mara2 := _client_in(shop2, &"mara_venn")
	_check(mara2 != null and mara2.state == ClientActor.St.WAITING,
		"reloading did not restore Mara mid-visit in the WAITING state")
	shop2.queue_free()
	await Engine.get_main_loop().process_frame

func _rejected_client_is_not_re_admitted() -> void:
	GameState.new_game(303)
	var c := GameState.campaign
	c.flags["shop_open"] = true
	AppointmentSystem.open_week(c)
	AppointmentSystem.reject(c, &"mara_venn")
	var shop := await _shop()
	NPCScheduleSystem.on_shop_opened(c, shop)
	_check(_client_in(shop, &"mara_venn") == null, "a rejected client should not walk into the shop")
	shop.queue_free()
	await Engine.get_main_loop().process_frame
	GameState.reset()
