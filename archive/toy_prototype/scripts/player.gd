extends CharacterBody2D
## Top-down walk. Arrow keys or WASD. `frozen` is set by World while the
## prophecy overlay is open.

@export var speed: float = 190.0
var frozen: bool = false

@onready var _sprite: Sprite2D = $Sprite2D

func _physics_process(_delta: float) -> void:
	if frozen:
		velocity = Vector2.ZERO
		return

	var dir := Vector2(
		Input.get_axis("ui_left", "ui_right"),
		Input.get_axis("ui_up", "ui_down"),
	)
	if dir == Vector2.ZERO:
		dir.x = _key(KEY_D) - _key(KEY_A)
		dir.y = _key(KEY_S) - _key(KEY_W)

	velocity = dir.normalized() * speed
	move_and_slide()

	if dir.x != 0.0:
		_sprite.flip_h = dir.x < 0.0

func _key(code: Key) -> float:
	return 1.0 if Input.is_physical_key_pressed(code) else 0.0
