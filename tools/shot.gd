extends Node
## Windowed screenshot harness for manual visual review.
##   godot res://tools/shot.tscn -- <what>       (what: office | builder | prophecies)
## Writes user://shot_<w>x<h>.png then quits.

func _ready() -> void:
	ContentDB.ensure_loaded()
	GameState.new_game(20260903)
	var camp := GameState.campaign
	AppointmentSystem.open_week(camp)
	AppointmentSystem.accept(camp, &"mara_venn")

	var what := "office"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		what = args[0]

	var office: Node = load("res://scenes/office/office.tscn").instantiate()
	get_tree().root.add_child.call_deferred(office)
	for i in 15:
		await get_tree().process_frame

	var d := ProphecyBuilder.new_draft(&"market_permit", &"mara_venn", camp.week)
	d.deadline_id = &"this_week"
	d.condition_id = &"sign_from_harbour"
	d.confidence_id = &"certain"
	ProphecyBuilder.seal(camp, d)

	match what:
		"builder":
			EventBus.build_prophecy_requested.emit(&"mara_venn")
		"prophecies":
			office._show_tab(&"prophecies")
		"city":
			OperationSystem.run(camp, &"bribe_official", camp.prophecies[0].id)
			office._show_tab(&"city")
		"company":
			camp.company.coin = 300
			OfficeSystem.upgrade(camp)
			StaffSystem.hire_watcher(camp)
			camp.phase = TimeSystem.Phase.OPERATIONS
			OperationSystem.run(camp, &"forge_letter", camp.prophecies[0].id)
			TimeSystem.advance_phase(camp)
			office._show_tab(&"company")
		"resolution", "archive":
			camp.phase = TimeSystem.Phase.OPERATIONS
			OperationSystem.run(camp, &"bribe_official", camp.prophecies[0].id)
			var g := 0
			while camp.prophecies[0].status == &"sealed" and g < 30:
				TimeSystem.advance_phase(camp)
				g += 1
			if what == "archive":
				office._show_tab(&"archive")
		"event":
			camp.company.suspicion = 22
			camp.phase = TimeSystem.Phase.EVENING
			TimeSystem.advance_phase(camp)  # -> next week Morning Intelligence -> event tick
		"ending":
			camp.company.credibility = 55
			camp.company.suspicion = 8
			camp.week = camp.total_weeks
			var g2 := 0
			while not camp.ended and g2 < 30:
				var pe := EventSystem.pending(camp)
				if not String(pe).is_empty():
					EventSystem.apply_choice(camp, pe, StringName(ContentDB.event(pe).choices[0]["id"]))
					TimeSystem.check_ending(camp)
					continue
				TimeSystem.advance_phase(camp)
				g2 += 1
	for i in 15:
		await get_tree().process_frame

	var img := get_viewport().get_texture().get_image()
	var path := "user://shot_%s_%dx%d.png" % [what, img.get_width(), img.get_height()]
	img.save_png(path)
	print("wrote ", ProjectSettings.globalize_path(path))
	get_tree().quit()
