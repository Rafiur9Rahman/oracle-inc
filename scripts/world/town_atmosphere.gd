extends Node2D
## Reusable exterior presentation layer. Rain and lamp flicker are intentionally
## local and cosmetic: they never consume campaign RNG or affect navigation.

@export var area_size := Vector2(320.0, 180.0)
@export var lamp_points := PackedVector2Array()

const DROP_AREA_PX := 1600.0
const MIN_DROPS := 28
const MAX_DROPS := 140
const RAIN_SPEED_MIN := 78.0
const RAIN_SPEED_MAX := 118.0
const RAIN_DRIFT := -12.0
const RAIN_LENGTH := 5.0
const RAIN_WRAP_MARGIN := 8.0
const RAIN_WIDTH := 1.0
const RAIN_COLOR := Color(0.56, 0.72, 0.92, 0.30)

const LAMP_COLOR := Color(1.0, 0.58, 0.20, 1.0)
const LAMP_ENERGY := 0.42
const LAMP_FLICKER := 0.055
const LAMP_FLICKER_SPEED := 2.1
const LAMP_TEXTURE_SIZE := 64
const LAMP_TEXTURE_SCALE := 0.9

var _rng := RandomNumberGenerator.new()
var _drops: Array[Vector2] = []
var _speeds: Array[float] = []
var _lamps: Array[PointLight2D] = []
var _elapsed := 0.0

func _ready() -> void:
	var room := get_parent() as Room
	_rng.seed = hash(String(room.location_id)) if room != null else 1
	_build_rain()
	_build_lamps()
	EventBus.reduced_motion_changed.connect(_on_reduced_motion_changed)
	queue_redraw()

func _process(delta: float) -> void:
	_elapsed += delta
	if not Settings.reduced_motion:
		_move_rain(delta)
		queue_redraw()
	_update_lamps()

func _draw() -> void:
	if Settings.reduced_motion:
		return
	var tail := Vector2(-RAIN_DRIFT * RAIN_LENGTH / RAIN_SPEED_MIN, RAIN_LENGTH)
	for drop: Vector2 in _drops:
		draw_line(drop, drop - tail, RAIN_COLOR, RAIN_WIDTH, false)

func rain_drop_count() -> int:
	return _drops.size()

func lamp_count() -> int:
	return _lamps.size()

func _build_rain() -> void:
	var count := clampi(int(ceil(area_size.x * area_size.y / DROP_AREA_PX)), MIN_DROPS, MAX_DROPS)
	for _i in count:
		_drops.append(Vector2(
			_rng.randf_range(0.0, area_size.x),
			_rng.randf_range(0.0, area_size.y)))
		_speeds.append(_rng.randf_range(RAIN_SPEED_MIN, RAIN_SPEED_MAX))

func _move_rain(delta: float) -> void:
	for i in _drops.size():
		var drop := _drops[i]
		drop += Vector2(RAIN_DRIFT, _speeds[i]) * delta
		if drop.y > area_size.y + RAIN_WRAP_MARGIN:
			drop.y = -RAIN_WRAP_MARGIN
			drop.x = _rng.randf_range(0.0, area_size.x)
		elif drop.x < -RAIN_WRAP_MARGIN:
			drop.x += area_size.x + RAIN_WRAP_MARGIN * 2.0
		_drops[i] = drop

func _build_lamps() -> void:
	var texture := _make_glow_texture()
	for point: Vector2 in lamp_points:
		var light := PointLight2D.new()
		light.position = point
		light.texture = texture
		light.texture_scale = LAMP_TEXTURE_SCALE
		light.color = LAMP_COLOR
		light.energy = LAMP_ENERGY
		light.shadow_enabled = false
		add_child(light)
		_lamps.append(light)

func _make_glow_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	gradient.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 0.82),
		Color(1.0, 0.72, 0.35, 0.30),
		Color(1.0, 0.55, 0.18, 0.0),
	])
	var texture := GradientTexture2D.new()
	texture.width = LAMP_TEXTURE_SIZE
	texture.height = LAMP_TEXTURE_SIZE
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.gradient = gradient
	return texture

func _update_lamps() -> void:
	for i in _lamps.size():
		var flicker := 0.0
		if not Settings.reduced_motion:
			flicker = sin(_elapsed * LAMP_FLICKER_SPEED + float(i) * 1.7) * LAMP_FLICKER
		_lamps[i].energy = LAMP_ENERGY + flicker

func _on_reduced_motion_changed(_enabled: bool) -> void:
	queue_redraw()
