@tool
extends PanelContainer
## Small tag that clearly marks stand-in art or screens as not final
## (design brief: "clearly label placeholder artwork").

@export var text: String = "PLACEHOLDER":
	set(value):
		text = value
		if is_node_ready():
			%Label.text = value

func _ready() -> void:
	%Label.text = text
