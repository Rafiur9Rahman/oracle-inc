extends Control
## Hosts the pixel-art world (a 320x180 SubViewport, integer-scaled and centred)
## and the crisp UI overlay layer. The post-menu scene.

const BASE := Vector2(320, 180)
const PLAYER := preload("res://scenes/player/player.tscn")
const LEDGER_OVERLAY := preload("res://scenes/shared/ledger_overlay.tscn")
const RESOLUTION_DIALOG := preload("res://scenes/resolution/resolution_dialog.tscn")
const EVENT_DIALOG := preload("res://scenes/event/event_dialog.tscn")
const INFORMANT_PANEL := preload("res://scenes/dialogue/informant_panel.tscn")
const FIELD_SITE_PANEL := preload("res://scenes/dialogue/field_site_panel.tscn")
const TOWN_RITE_PANEL := preload("res://scenes/dialogue/town_rite_panel.tscn")
const START_LOCATION := &"oracle_shop"
const LOCATIONS := {
	&"oracle_shop": "res://scenes/locations/oracle_shop.tscn",
	&"back_room": "res://scenes/locations/back_room.tscn",
	&"lantern_market": "res://scenes/locations/lantern_market.tscn",
	&"central_square": "res://scenes/locations/central_square.tscn",
	&"civic_temple_quarter": "res://scenes/locations/civic_temple_quarter.tscn",
}

var _player: CharacterBody2D
var _room: Room
var _ledger: CanvasLayer = null
var _informant_panel: CanvasLayer = null
var _field_site_panel: CanvasLayer = null
var _town_rite_panel: CanvasLayer = null

func _ready() -> void:
	if GameState.campaign == null:
		get_tree().change_scene_to_file("res://scenes/main_menu/main_menu.tscn")
		return

	ExplorationSystem.reset()
	AppointmentSystem.open_week(GameState.campaign)
	get_tree().root.size_changed.connect(_fit_stage)

	EventBus.door_entered.connect(_on_door)
	EventBus.ledger_requested.connect(_open_ledger)
	EventBus.informant_requested.connect(_open_informant)
	EventBus.field_site_requested.connect(_open_field_site)
	EventBus.town_rite_requested.connect(_open_town_rite)
	EventBus.build_prophecy_requested.connect(_open_builder)
	EventBus.rest_requested.connect(_on_rest)
	EventBus.scenario_ended.connect(_on_scenario_ended)
	EventBus.phase_advanced.connect(func(_w: int, _p: int) -> void:
		AppointmentSystem.open_week(GameState.campaign))
	EventBus.shop_open_changed.connect(func(is_open: bool) -> void:
		if is_open and _room != null:
			NPCScheduleSystem.on_shop_opened(GameState.campaign, _room))

	add_child(RESOLUTION_DIALOG.instantiate())
	add_child(EVENT_DIALOG.instantiate())

	_player = PLAYER.instantiate()
	%World.add_child(_player)
	_load_location(START_LOCATION, &"start")
	_fit_stage.call_deferred()
	Fx.fade_in(self, 0.25)

func _fit_stage() -> void:
	var win := Vector2(get_window().size)
	var k := maxi(1, mini(int(win.x / BASE.x), int(win.y / BASE.y)))
	%Stage.stretch_shrink = k
	%Stage.size = BASE * k
	%Stage.position = ((win - BASE * k) * 0.5).round()

func _load_location(location_id: StringName, spawn_id: StringName) -> void:
	if not LOCATIONS.has(location_id):
		push_error("Unknown location: %s" % location_id)
		return
	if _room != null:
		_room.queue_free()
	var scene: PackedScene = load(LOCATIONS[location_id])
	_room = scene.instantiate() as Room
	%World.add_child(_room)
	%World.move_child(_room, 0)

	var sp := _room.spawn(spawn_id)
	if sp != null:
		_player.teleport(sp.global_position, StringName(sp.facing))
	else:
		_player.teleport(_room.bounds.get_center(), &"down")

	var cam: Camera2D = _player.get_node(^"Camera2D")
	cam.limit_left = int(_room.bounds.position.x)
	cam.limit_top = int(_room.bounds.position.y)
	cam.limit_right = int(_room.bounds.end.x)
	cam.limit_bottom = int(_room.bounds.end.y)
	cam.reset_smoothing()
	cam.force_update_scroll()
	ExplorationSystem.set_location(location_id)
	NPCScheduleSystem.populate(GameState.campaign, _room)
	MarketNpcSystem.populate(GameState.campaign, _room)
	%LocationBanner.show_location(Room.display_name_for(location_id))

func _on_door(location_id: StringName, spawn_id: StringName, _facing: StringName) -> void:
	if ExplorationSystem.held_tags().has(&"transition"):
		return
	ExplorationSystem.push_lock(&"transition")
	if Settings.reduced_motion:
		_load_location(location_id, spawn_id)
	else:
		var out := create_tween()
		out.tween_property(%Fade, "color:a", 1.0, 0.16)
		await out.finished
		_load_location(location_id, spawn_id)
		var back := create_tween()
		back.tween_property(%Fade, "color:a", 0.0, 0.16)
		await back.finished
	ExplorationSystem.pop_lock(&"transition")

func _open_ledger(route: StringName) -> void:
	_ensure_ledger()
	_ledger.open(route)

func _open_builder(client_id: StringName) -> void:
	_ensure_ledger()
	_ledger.open_builder(client_id)

func _ensure_ledger() -> void:
	if _ledger != null and is_instance_valid(_ledger):
		return
	_ledger = LEDGER_OVERLAY.instantiate()
	add_child(_ledger)
	_ledger.tree_exited.connect(func() -> void: _ledger = null)

func _open_informant() -> void:
	if _informant_panel != null and is_instance_valid(_informant_panel):
		return
	_informant_panel = INFORMANT_PANEL.instantiate()
	add_child(_informant_panel)
	_informant_panel.tree_exited.connect(func() -> void: _informant_panel = null)

func _open_field_site(site_id: StringName) -> void:
	if _field_site_panel != null and is_instance_valid(_field_site_panel):
		return
	if not FieldSiteSystem.exists(site_id):
		push_warning("Unknown field site: %s" % site_id)
		return
	_field_site_panel = FIELD_SITE_PANEL.instantiate()
	_field_site_panel.site_id = site_id
	add_child(_field_site_panel)
	_field_site_panel.tree_exited.connect(func() -> void: _field_site_panel = null)

func _open_town_rite(rite_id: StringName) -> void:
	if _town_rite_panel != null and is_instance_valid(_town_rite_panel):
		return
	if not TownRiteSystem.exists(rite_id):
		push_warning("Unknown town rite: %s" % rite_id)
		return
	_town_rite_panel = TOWN_RITE_PANEL.instantiate()
	_town_rite_panel.rite_id = rite_id
	add_child(_town_rite_panel)
	_town_rite_panel.tree_exited.connect(func() -> void: _town_rite_panel = null)

func _on_rest() -> void:
	if ExplorationSystem.is_locked() or GameState.campaign.ended:
		return
	ExplorationSystem.push_lock(&"cutscene")
	if not Settings.reduced_motion:
		var t := create_tween()
		t.tween_property(%Fade, "color:a", 1.0, 0.25)
		await t.finished
	TimeSystem.advance_phase(GameState.campaign)
	if not Settings.reduced_motion:
		await get_tree().create_timer(0.3).timeout
		var b := create_tween()
		b.tween_property(%Fade, "color:a", 0.0, 0.25)
		await b.finished
	else:
		%Fade.color.a = 0.0
	ExplorationSystem.pop_lock(&"cutscene")

func _on_scenario_ended(_ending_id: StringName) -> void:
	get_tree().create_timer(0.15).timeout.connect(func() -> void:
		get_tree().change_scene_to_file("res://scenes/ending/ending_screen.tscn"))
