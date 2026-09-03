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

	match what:
		"builder":
			EventBus.build_prophecy_requested.emit(&"mara_venn")
		"prophecies":
			var d := ProphecyBuilder.new_draft(&"market_permit", &"mara_venn", camp.week)
			d.deadline_id = &"this_week"
			d.condition_id = &"sign_from_harbour"
			d.confidence_id = &"certain"
			ProphecyBuilder.seal(camp, d)
			office._show_tab(&"prophecies")
	for i in 15:
		await get_tree().process_frame

	var img := get_viewport().get_texture().get_image()
	var path := "user://shot_%s_%dx%d.png" % [what, img.get_width(), img.get_height()]
	img.save_png(path)
	print("wrote ", ProjectSettings.globalize_path(path))
	get_tree().quit()
