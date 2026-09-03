class_name Door
extends Area2D
## Walk onto it to transition to another location. On layer 8, monitors the
## player body (layer 2).

@export var target_location: StringName
@export var target_spawn: StringName
@export var enter_facing: StringName = &"down"

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node) -> void:
	if body is CharacterBody2D and not ExplorationSystem.is_locked():
		EventBus.door_entered.emit(target_location, target_spawn, enter_facing)
