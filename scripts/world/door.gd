class_name Door
extends Area2D
## Walk onto it or interact from the threshold to transition. Layer 8 marks a
## door; layer 4 lets the player's forward probe show the destination prompt.

@export var target_location: StringName
@export var target_spawn: StringName
@export var enter_facing: StringName = &"down"

var _used := false

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node) -> void:
	if body is CharacterBody2D:
		_enter()

func get_prompt() -> String:
	return "Travel to %s" % Room.display_name_for(target_location)

func interact() -> void:
	_enter()

func _enter() -> void:
	if _used or ExplorationSystem.is_locked():
		return
	_used = true
	EventBus.door_entered.emit(target_location, target_spawn, enter_facing)
