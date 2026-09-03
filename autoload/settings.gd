extends Node
## User settings: accessibility, interface scale, window mode, and remappable
## core keys. Backed by user://settings.cfg. Applied on boot.

const PATH := "user://settings.cfg"
const DEFAULT_KEYS := {
	&"pause_menu": KEY_ESCAPE,
	&"advance_phase": KEY_SPACE,
}

var reduced_motion: bool = false
var high_contrast: bool = false
var interface_scale: float = 1.0     ## 0.8 .. 1.5
var fullscreen: bool = false

signal high_contrast_changed(enabled: bool)

func _ready() -> void:
	for action in DEFAULT_KEYS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	load_from_disk()
	apply()

# --- values -------------------------------------------------------------

func set_reduced_motion(v: bool) -> void:
	reduced_motion = v
	save_to_disk()
	EventBus.reduced_motion_changed.emit(v)

func set_high_contrast(v: bool) -> void:
	high_contrast = v
	save_to_disk()
	high_contrast_changed.emit(v)

func set_interface_scale(v: float) -> void:
	interface_scale = clampf(v, 0.8, 1.5)
	save_to_disk()
	_apply_scale()

func set_fullscreen(v: bool) -> void:
	fullscreen = v
	save_to_disk()
	_apply_window()

# --- key bindings -------------------------------------------------------

func key_for(action: StringName) -> int:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			return (ev as InputEventKey).physical_keycode
	return 0

func rebind(action: StringName, physical_keycode: int) -> void:
	_bind(action, physical_keycode)
	save_to_disk()

func _bind(action: StringName, physical_keycode: int) -> void:
	InputMap.action_erase_events(action)
	var ev := InputEventKey.new()
	ev.physical_keycode = physical_keycode
	InputMap.action_add_event(action, ev)

# --- persistence -------------------------------------------------------

func load_from_disk() -> void:
	var cfg := ConfigFile.new()
	var loaded := cfg.load(PATH) == OK
	reduced_motion = cfg.get_value("accessibility", "reduced_motion", false)
	high_contrast = cfg.get_value("accessibility", "high_contrast", false)
	interface_scale = float(cfg.get_value("display", "interface_scale", 1.0))
	fullscreen = cfg.get_value("display", "fullscreen", false)
	for action in DEFAULT_KEYS:
		var kc := int(cfg.get_value("input", String(action), DEFAULT_KEYS[action]))
		_bind(action, kc)
	if not loaded:
		save_to_disk()

func save_to_disk() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("accessibility", "reduced_motion", reduced_motion)
	cfg.set_value("accessibility", "high_contrast", high_contrast)
	cfg.set_value("display", "interface_scale", interface_scale)
	cfg.set_value("display", "fullscreen", fullscreen)
	for action in DEFAULT_KEYS:
		cfg.set_value("input", String(action), key_for(action))
	cfg.save(PATH)

func apply() -> void:
	_apply_scale()
	_apply_window()
	EventBus.reduced_motion_changed.emit(reduced_motion)
	high_contrast_changed.emit(high_contrast)

func _apply_scale() -> void:
	var w := get_window()
	if w != null:
		w.content_scale_factor = interface_scale

func _apply_window() -> void:
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
