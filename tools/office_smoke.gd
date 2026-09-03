extends Node
## Headless integration smoke for the office UI: builds a live campaign, mounts
## the office scene, switches every tab, accepts a client, advances a phase.
## Fails loudly on any missing node path / broken wiring.
##
##   godot --headless res://tools/office_smoke.tscn

func _ready() -> void:
	ContentDB.ensure_loaded()
	GameState.new_game(12345)

	var office: Node = load("res://scenes/office/office.tscn").instantiate()
	add_child(office)
	await get_tree().process_frame
	await get_tree().process_frame

	var ok := true

	for t in ["appointments", "prophecies", "city", "company", "archive", "appointments"]:
		office._show_tab(StringName(t))
		await get_tree().process_frame

	AppointmentSystem.open_week(GameState.campaign)
	var before := AppointmentSystem.active_count(GameState.campaign)
	AppointmentSystem.accept(GameState.campaign, &"mara_venn")
	await get_tree().process_frame
	if AppointmentSystem.active_count(GameState.campaign) != before + 1:
		push_error("office_smoke: accept did not register")
		ok = false

	# open the builder, fill it, seal
	EventBus.build_prophecy_requested.emit(&"mara_venn")
	await get_tree().process_frame
	await get_tree().process_frame
	var draft := ProphecyBuilder.new_draft(&"market_permit", &"mara_venn", GameState.campaign.week)
	draft.deadline_id = &"this_week"
	draft.confidence_id = &"omen"
	if not ProphecyBuilder.seal(GameState.campaign, draft):
		push_error("office_smoke: seal failed")
		ok = false
	await get_tree().process_frame
	office._show_tab(&"prophecies")
	await get_tree().process_frame
	if GameState.campaign.prophecies.size() != 1:
		push_error("office_smoke: prophecy not recorded")
		ok = false

	# run the week forward through resolution
	var guard := 0
	while not GameState.campaign.ended and GameState.campaign.prophecies[0].status == &"sealed" and guard < 40:
		TimeSystem.advance_phase(GameState.campaign)
		await get_tree().process_frame
		guard += 1
	if GameState.campaign.prophecies[0].status != &"resolved":
		push_error("office_smoke: prophecy never resolved")
		ok = false
	office._show_tab(&"archive")
	await get_tree().process_frame

	# pause menu opens and closes without error
	var pm := office.get_node("PauseMenu")
	pm.open()
	await get_tree().process_frame
	pm.close()
	await get_tree().process_frame

	print("office_smoke: ", "OK" if ok else "FAIL")
	GameState.reset()
	var d := DirAccess.open("user://saves")
	if d != null:
		for f in d.get_files():
			d.remove(f)
	get_tree().quit(0 if ok else 1)
