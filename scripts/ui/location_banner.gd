extends MarginContainer
## Brief, non-blocking location card shown after room loads. It is presentation
## only and honours reduced motion without changing transition timing.

const FADE_IN_TIME := 0.16
const SLIDE_IN_TIME := 0.24
const HOLD_TIME := 1.15
const FADE_OUT_TIME := 0.38
const REDUCED_MOTION_HOLD := 1.0
## The card slides down into place, so it is briefly this far ABOVE its rest
## position. Its rest offset in the scene must leave room for that on top of the
## HUD tracker's 62 px band, or the slide clips the chips on every room entry.
## tools/room_audit.tscn asserts the worst case, including this offset.
const SLIDE_OFFSET := Vector2(0.0, -8.0)

var last_location := ""
var _rest_position := Vector2.ZERO
var _tween: Tween = null

func _ready() -> void:
	_rest_position = position
	visible = false
	modulate.a = 0.0

func show_location(display_name: String) -> void:
	last_location = display_name
	%Name.text = display_name
	if _tween != null and _tween.is_valid():
		_tween.kill()
	visible = true
	position = _rest_position
	modulate.a = 1.0

	_tween = create_tween()
	if Settings.reduced_motion:
		_tween.tween_interval(REDUCED_MOTION_HOLD)
		_tween.tween_callback(_finish)
		return

	position = _rest_position + SLIDE_OFFSET
	modulate.a = 0.0
	_tween.tween_property(self, "modulate:a", 1.0, FADE_IN_TIME) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(self, "position", _rest_position, SLIDE_IN_TIME) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_interval(HOLD_TIME)
	_tween.tween_property(self, "modulate:a", 0.0, FADE_OUT_TIME) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_callback(_finish)

func _finish() -> void:
	visible = false
	position = _rest_position
