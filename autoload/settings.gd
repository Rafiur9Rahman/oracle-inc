extends Node
## User settings: accessibility, interface scale, window mode, and remappable
## core keys. Backed by user://settings.cfg. Applied on boot.

const PATH := "user://settings.cfg"
const DEFAULT_KEYS := {
	&"pause_menu": KEY_ESCAPE,
}

## Exploration actions — keyboard + gamepad, not exposed in the rebind UI for the
## slice. Registered at runtime so project.godot stays free of the fragile
## InputEvent serialisation.
const GAME_ACTIONS := {
	&"move_up":    {"keys": [KEY_W, KEY_UP],    "buttons": [JOY_BUTTON_DPAD_UP],    "axis": [JOY_AXIS_LEFT_Y, -1.0]},
	&"move_down":  {"keys": [KEY_S, KEY_DOWN],  "buttons": [JOY_BUTTON_DPAD_DOWN],  "axis": [JOY_AXIS_LEFT_Y, 1.0]},
	&"move_left":  {"keys": [KEY_A, KEY_LEFT],  "buttons": [JOY_BUTTON_DPAD_LEFT],  "axis": [JOY_AXIS_LEFT_X, -1.0]},
	&"move_right": {"keys": [KEY_D, KEY_RIGHT], "buttons": [JOY_BUTTON_DPAD_RIGHT], "axis": [JOY_AXIS_LEFT_X, 1.0]},
	&"interact":   {"keys": [KEY_E, KEY_SPACE, KEY_ENTER], "buttons": [JOY_BUTTON_A]},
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
	_register_game_actions()
	load_from_disk()
	apply()

func _register_game_actions() -> void:
	for action: StringName in GAME_ACTIONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.35)
		InputMap.action_erase_events(action)
		var spec: Dictionary = GAME_ACTIONS[action]
		for kc in spec.get("keys", []):
			var ev := InputEventKey.new()
			ev.physical_keycode = kc
			InputMap.action_add_event(action, ev)
		for btn in spec.get("buttons", []):
			var jb := InputEventJoypadButton.new()
			jb.button_index = btn
			InputMap.action_add_event(action, jb)
		if spec.has("axis"):
			var jm := InputEventJoypadMotion.new()
			jm.axis = spec["axis"][0]
			jm.axis_value = spec["axis"][1]
			InputMap.action_add_event(action, jm)

# --- values -------------------------------------------------------------

func set_reduced_motion(v: bool) -> void:
	reduced_motion = v
	save_to_disk()
	EventBus.reduced_motion_changed.emit(v)

func set_high_contrast(v: bool) -> void:
	high_contrast = v
	save_to_disk()
	_apply_high_contrast()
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
	_apply_high_contrast()
	EventBus.reduced_motion_changed.emit(reduced_motion)
	high_contrast_changed.emit(high_contrast)

## High contrast: brighter body/muted text and heavier interactive outlines.
## Mutates the shared project theme; a screen already on-screen picks it up on
## its next rebuild.
func _apply_high_contrast() -> void:
	var theme := load("res://data/theme/oracle_theme.tres") as Theme
	if theme == null:
		return
	theme.set_color(&"font_color", &"Label",
		Color(0.95, 0.92, 0.85) if high_contrast else Color(0.8471, 0.7882, 0.6471))
	theme.set_color(&"font_color", &"Muted",
		Color(0.86, 0.8, 0.66) if high_contrast else Color(0.6118, 0.5373, 0.3961))
	var focus := theme.get_stylebox(&"focus", &"Button") as StyleBoxFlat
	if focus != null:
		focus.set_border_width_all(3 if high_contrast else 2)

func _apply_scale() -> void:
	var w := get_window()
	if w != null:
		w.content_scale_factor = interface_scale

func _apply_window() -> void:
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
