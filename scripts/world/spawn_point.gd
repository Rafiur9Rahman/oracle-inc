@tool
class_name SpawnPoint
extends Marker2D
## A named entry position + the direction the player should face on arrival.

@export_enum("down", "up", "left", "right") var facing: String = "down"
