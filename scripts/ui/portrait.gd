@tool
extends PanelContainer
## Placeholder character portrait: initials on a colour derived from the name.
## Replaced by painted portraits later; the PLACEHOLDER framing stays obvious.

@export var person_name: String = "":
	set(value):
		person_name = value
		if is_node_ready():
			_apply()

func _ready() -> void:
	_apply()

func set_person(name: String) -> void:
	person_name = name

func _apply() -> void:
	%Initials.text = _initials(person_name)
	var h := absi(hash(person_name))
	var hue := float(h % 360) / 360.0
	var box := StyleBoxFlat.new()
	box.bg_color = Color.from_hsv(hue, 0.30, 0.42)
	box.set_corner_radius_all(3)
	box.set_border_width_all(2)
	box.border_color = Color(0.6118, 0.5373, 0.3961)
	add_theme_stylebox_override("panel", box)

func _initials(name: String) -> String:
	var parts := name.strip_edges().split(" ", false)
	if parts.is_empty():
		return "?"
	if parts.size() == 1:
		return parts[0].substr(0, 2).to_upper()
	return (parts[0].substr(0, 1) + parts[parts.size() - 1].substr(0, 1)).to_upper()
