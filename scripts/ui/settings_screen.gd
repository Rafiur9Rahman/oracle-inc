class_name SettingsScreen
extends Control
## Settings: accessibility, interface scale, window mode, remappable core keys.
## Reachable from the main menu and the in-office pause menu; Back returns to
## whichever set `return_to`.

static var return_to: String = "res://scenes/main_menu/main_menu.tscn"

var _capturing: StringName = &""

func _ready() -> void:
	%ReducedMotion.button_pressed = Settings.reduced_motion
	%HighContrast.button_pressed = Settings.high_contrast
	%Fullscreen.button_pressed = Settings.fullscreen
	%Scale.value = Settings.interface_scale
	_update_scale_label(Settings.interface_scale)

	%ReducedMotion.toggled.connect(Settings.set_reduced_motion)
	%HighContrast.toggled.connect(Settings.set_high_contrast)
	%Fullscreen.toggled.connect(Settings.set_fullscreen)
	%Scale.value_changed.connect(func(v: float) -> void:
		Settings.set_interface_scale(v)
		_update_scale_label(v))
	%BackButton.pressed.connect(func() -> void:
		get_tree().change_scene_to_file(return_to))

	_build_rebinds()
	Fx.fade_in(self)
	%BackButton.grab_focus()

func _update_scale_label(v: float) -> void:
	%ScaleValue.text = "%d%%" % roundi(v * 100.0)

func _build_rebinds() -> void:
	for child in %Rebinds.get_children():
		child.queue_free()
	for action in Settings.DEFAULT_KEYS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var label := Label.new()
		label.text = String(action).capitalize()
		label.custom_minimum_size = Vector2(180, 0)
		row.add_child(label)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(180, 0)
		btn.text = "press a key…" if _capturing == action else OS.get_keycode_string(Settings.key_for(action))
		btn.pressed.connect(func() -> void:
			_capturing = action
			_build_rebinds())
		row.add_child(btn)
		%Rebinds.add_child(row)

func _unhandled_key_input(event: InputEvent) -> void:
	if _capturing == &"":
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo:
		Settings.rebind(_capturing, key.physical_keycode)
		_capturing = &""
		_build_rebinds()
		get_viewport().set_input_as_handled()
