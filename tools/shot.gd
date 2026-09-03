extends Node
## Windowed capture of the live world for eyeballing sprites / layout.
##   godot res://tools/shot.tscn
## Writes user://shot.png then quits. Dev-only, not part of the test suite.

func _ready() -> void:
	ContentDB.ensure_loaded()
	GameState.new_game(7)
	GameState.campaign.flags["shop_open"] = true
	var root: Node = load("res://scenes/world/game_root.tscn").instantiate()
	get_tree().root.add_child.call_deferred(root)
	await _frames(20)

	var world: Node = root.get_node("Stage/World")
	var room: Node = world.get_child(0)
	NPCScheduleSystem.on_shop_opened(GameState.campaign, room)
	var player: CharacterBody2D = world.get_node_or_null("Player")
	if player:
		player.teleport(Vector2(150, 120), &"down")

	await _frames(240)  # let Mara walk in and settle

	var img: Image = get_tree().root.get_viewport().get_texture().get_image()
	img.save_png("user://shot.png")
	print("saved ", OS.get_user_data_dir(), "/shot.png")
	get_tree().quit(0)

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
