class_name Seat
extends Area2D
## A visible chair/bench interaction. The chair remains part of the map art;
## this node owns its sit point, exit point, occupancy and foreground mask.
## The mask redraws only the chair's front edge above an occupant so the
## existing concept background gains honest depth without modifying the PNG.

const DEFAULT_PROMPT := "Sit down"
const OCCUPIED_PROMPT := ""
const STAND_PROMPT := "Stand up"

var seat_cell := Vector2i(-1, -1)
var sit_facing: StringName = &"down"
var exit_facing: StringName = &"down"
var sit_offset := Vector2.ZERO
var exit_offset := Vector2(0, 18)
var sit_prompt := DEFAULT_PROMPT
var front_texture: Texture2D
var front_region := Rect2()

var _room: Room
var _occupant: Player

@onready var _front: Sprite2D = $Front

func setup(
		room: Room,
		cell: Vector2i,
		facing: StringName,
		stand_offset: Vector2,
		texture: Texture2D,
		region: Rect2) -> void:
	_room = room
	seat_cell = cell
	sit_facing = facing
	exit_facing = _facing_toward(stand_offset)
	exit_offset = stand_offset
	front_texture = texture
	front_region = region
	position = room.world_of(cell)
	if is_node_ready():
		_configure_front()

func _ready() -> void:
	_configure_front()

func get_prompt() -> String:
	if is_instance_valid(_occupant):
		return STAND_PROMPT
	if _room != null and _room.is_seat_taken(seat_cell):
		return OCCUPIED_PROMPT
	return sit_prompt

## Kept for the common interactable contract and test/tool callers.
func interact() -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player != null:
		interact_with(player)

func interact_with(player: Player) -> void:
	if _occupant == player:
		_stand_occupant()
		return
	if is_instance_valid(_occupant) or player.is_seated():
		return
	if _room != null and _room.is_seat_taken(seat_cell):
		return

	_occupant = player
	if _room != null:
		_room.claim_seat(seat_cell)
	player.sit_on(self, global_position + sit_offset, sit_facing)

func release_occupant(player: Player) -> void:
	if _occupant != player:
		return
	_occupant = null
	if _room != null:
		_room.release_seat(seat_cell)

func is_occupied() -> bool:
	return is_instance_valid(_occupant)

func _stand_occupant() -> void:
	var player := _occupant
	_occupant = null
	if _room != null:
		_room.release_seat(seat_cell)
	player.stand_from_seat(global_position + exit_offset, exit_facing)

func _configure_front() -> void:
	_front.visible = front_texture != null and front_region.size != Vector2.ZERO
	if not _front.visible:
		return
	_front.texture = front_texture
	_front.region_rect = front_region
	# `Front` is local to the seat, while the sampled pixels use room-space
	# coordinates. The subtraction places the copied patch exactly over the
	# source background, avoiding seams at nearest-neighbour scale.
	_front.position = front_region.position - position

func _facing_toward(offset: Vector2) -> StringName:
	if absf(offset.x) > absf(offset.y):
		return &"right" if offset.x > 0.0 else &"left"
	return &"down" if offset.y >= 0.0 else &"up"

func _exit_tree() -> void:
	if is_instance_valid(_occupant):
		_occupant.cancel_seat(self)
	_occupant = null
